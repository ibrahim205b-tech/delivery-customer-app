-- =====================================================================
-- WASEL | واصل — محفظة المندوب (حد النقد المحصّل)
--
-- المبدأ: المندوب يستلم المبلغ نقداً من الزبون. أجرة التوصيل حقّه هو،
-- أما سعر الطلب نفسه (بدون التوصيل) فمال الشركة، ويتجمّع بمحفظة المندوب.
-- - رصيد المحفظة = مجموع أسعار الطلبات (subtotal، بدون أجرة التوصيل) اللي سلّمها − مجموع التصفيات.
-- - إذا وصل الرصيد للحد (الافتراضي 200,000 د.ع) ما يكدر يقبل أي طلب أو رحلة جديدة.
-- - يراجع الشركة ويسلّم المبلغ بالكامل؛ الإدارة تسجّل «تصفير» بنفس الرصيد،
--   فترجع المحفظة صفر ويرجع يشتغل طبيعي.
-- - التصفير لازم يساوي الرصيد بالضبط (لا جزئي ولا أكثر)، وكل تصفير صف مستقل لا يُعدّل ولا يُحذف.
-- - عند التطبيق: رصيد افتتاحي يصفّر الطلبات القديمة، حتى ما ينقفل أحد بسبب طلبات قبل المحفظة.
-- =====================================================================

insert into app_settings (key, value)
values ('driver_wallet', '{"enabled": true, "limit": 200000}')
on conflict (key) do nothing;

create table if not exists driver_wallet_settlements (
  id          bigint generated always as identity primary key,
  driver_id   uuid not null references drivers (id) on delete cascade,
  amount      int not null check (amount >= 0),
  kind        text not null default 'settlement' check (kind in ('settlement', 'opening')),
  note        text not null default '',
  request_id  uuid unique,                 -- يمنع تكرار نفس التصفير عند إعادة الضغط
  created_by  uuid references users (id) on delete set null,
  created_at  timestamptz not null default now()
);
create index if not exists driver_wallet_settlements_driver_idx on driver_wallet_settlements (driver_id, created_at desc);

alter table driver_wallet_settlements enable row level security;
drop policy if exists driver_wallet_settlements_read on driver_wallet_settlements;
create policy driver_wallet_settlements_read on driver_wallet_settlements for select to authenticated
  using (is_admin() or driver_id = auth.uid());
revoke all on driver_wallet_settlements from authenticated, anon;
grant select on driver_wallet_settlements to authenticated;
grant all on driver_wallet_settlements to service_role;

-- الإعداد الحالي (مفعّل + الحد)
create or replace function _driver_wallet_setting()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select value from app_settings where key = 'driver_wallet'), '{"enabled": true, "limit": 200000}'::jsonb);
$$;

-- مجموع سعر الطلبات المسلَّمة بدون أجرة التوصيل (الأجرة للمندوب)
create or replace function _driver_wallet_collected(p_driver uuid)
returns bigint language sql stable security definer set search_path = public as $$
  select coalesce(sum(o.subtotal), 0)::bigint
    from orders o
   where o.driver_id = p_driver and o.status = 'delivered';
$$;

create or replace function _driver_wallet_json(p_driver uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  with s as (select _driver_wallet_setting() as v),
  st as (
    select coalesce(sum(amount), 0)::bigint as settled, max(created_at) filter (where kind = 'settlement') as last_at,
           max(created_at) as cut_at
      from driver_wallet_settlements where driver_id = p_driver
  ),
  b as (select greatest(_driver_wallet_collected(p_driver) - st.settled, 0) as balance from st)
  select jsonb_build_object(
    'enabled', coalesce((s.v->>'enabled')::boolean, true),
    'limit', coalesce((s.v->>'limit')::int, 200000),
    'balance', b.balance,
    'locked', coalesce((s.v->>'enabled')::boolean, true) and b.balance >= coalesce((s.v->>'limit')::int, 200000),
    'last_settled_at', st.last_at,
    -- طلبات المحفظة الحالية (بعد آخر تصفير)
    'orders', (
      select coalesce(jsonb_agg(jsonb_build_object('code', o.code, 'total', o.subtotal, 'at', o.updated_at,
                                                   'merchant', coalesce(m.name, '')) order by o.updated_at desc), '[]'::jsonb)
        from (select * from orders
               where driver_id = p_driver and status = 'delivered'
                 and (st.cut_at is null or updated_at > st.cut_at)
               order by updated_at desc limit 100) o
        left join merchants m on m.id = o.merchant_id
    )
  ) from s, st, b;
$$;

create or replace function _driver_wallet_locked(p_driver uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_driver_wallet_json(p_driver) ->> 'locked')::boolean, false);
$$;

-- رصيد افتتاحي: الطلبات المسلّمة قبل تفعيل المحفظة ما تُحسب على أحد
insert into driver_wallet_settlements (driver_id, amount, kind, note)
select d.id, _driver_wallet_collected(d.id), 'opening', 'رصيد افتتاحي عند تفعيل المحفظة'
  from drivers d
 where not exists (select 1 from driver_wallet_settlements w where w.driver_id = d.id);

-- ---------------------------------------------------------------------
-- المندوب: محفظتي
-- ---------------------------------------------------------------------
create or replace function driver_wallet()
returns jsonb language plpgsql security definer set search_path = public as $$
declare d drivers := current_driver();
begin
  return _driver_wallet_json(d.id);
end $$;

-- ---------------------------------------------------------------------
-- القبول: يُرفض إذا المحفظة وصلت الحد (بالإضافة لكل الشروط السابقة)
-- ---------------------------------------------------------------------
create or replace function driver_accept_task(p_task_id uuid)
returns delivery_tasks language plpgsql security definer set search_path = public as $$
declare d drivers := current_driver(); u users; t delivery_tasks;
begin
  if d.vehicle_type not in ('courier', 'tuktuk') then raise exception 'vehicle_not_allowed'; end if;
  if _driver_wallet_locked(d.id) then raise exception 'wallet_limit_reached'; end if;
  if driver_has_active_job(d.id) then raise exception 'already_on_job'; end if;
  if not exists (select 1 from delivery_tasks where id = p_task_id and area_id is not null and area_id = my_driver_area()) then
    raise exception 'outside_service_area';
  end if;
  select * into u from users where id = d.id;
  update delivery_tasks set driver_id = d.id, status = 'assigned', driver_name = u.full_name,
                            driver_phone = u.phone, driver_lat = d.last_lat, driver_lng = d.last_lng,
                            updated_at = now()
   where id = p_task_id and status = 'requested' and driver_id is null
     and (kind <> 'order' or d.vehicle_type = 'courier')
  returning * into t;
  if not found then raise exception 'task_taken'; end if;

  if t.kind = 'order' then
    update orders set driver_id = d.id, driver_name = u.full_name, driver_phone = u.phone,
                      driver_vehicle = vehicle_label(d.id), driver_lat = d.last_lat, driver_lng = d.last_lng
     where id = t.order_id;
  end if;
  perform notify_user(t.customer_id, 'تم تعيين مندوب', coalesce(u.full_name, '') || ' بالطريق',
                      jsonb_build_object('type', 'task', 'id', t.id));
  return t;
end $$;

create or replace function driver_accept_ride(p_ride_id uuid)
returns rides language plpgsql security definer set search_path = public as $$
declare d drivers := current_driver(); u users; r rides;
begin
  if (active_restriction(d.id, 'driver_dispatch')).id is not null then raise exception 'driver_restricted'; end if;
  if _driver_wallet_locked(d.id) then raise exception 'wallet_limit_reached'; end if;
  if driver_has_active_job(d.id) then raise exception 'already_on_job'; end if;
  if not exists (select 1 from rides where id = p_ride_id and area_id is not null and area_id = my_driver_area()) then
    raise exception 'outside_service_area';
  end if;
  select * into u from users where id = d.id;
  update rides set driver_id = d.id, status = 'accepted', accepted_at = now(), updated_at = now(),
                   driver_name = u.full_name, driver_phone = u.phone, driver_vehicle = vehicle_label(d.id),
                   driver_lat = d.last_lat, driver_lng = d.last_lng
   where id = p_ride_id and status = 'requested' and driver_id is null and vehicle = d.vehicle_type
  returning * into r;
  if not found then raise exception 'ride_taken'; end if;
  perform notify_user(r.customer_id, 'السائق قبل رحلتك', coalesce(u.full_name, '') || ' جاي إليك',
                      jsonb_build_object('type', 'ride', 'id', r.id));
  return r;
end $$;

-- ---------------------------------------------------------------------
-- الإدارة
-- ---------------------------------------------------------------------
create or replace function admin_driver_wallets()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return (
    select coalesce(jsonb_agg(x.j order by (x.j->>'balance')::bigint desc), '[]'::jsonb) from (
      select jsonb_build_object(
               'driver_id', d.id, 'name', coalesce(u.full_name, ''), 'phone', coalesce(u.phone, ''),
               'balance', (w->>'balance')::bigint, 'limit', (w->>'limit')::int,
               'locked', (w->>'locked')::boolean, 'last_settled_at', w->'last_settled_at',
               'orders_count', jsonb_array_length(w->'orders')) as j
        from drivers d
        left join users u on u.id = d.id
        cross join lateral (select _driver_wallet_json(d.id) as w) ww
    ) x
  );
end $$;

create or replace function admin_driver_wallet(p_driver_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if not exists (select 1 from drivers where id = p_driver_id) then raise exception 'driver_unavailable'; end if;
  return _driver_wallet_json(p_driver_id);
end $$;

-- تصفير المحفظة: الإدارة استلمت المبلغ كاملاً. p_amount لازم يساوي الرصيد الحالي بالضبط.
create or replace function admin_settle_driver_wallet(p_driver_id uuid, p_amount bigint, p_note text default '', p_request_id uuid default null)
returns driver_wallet_settlements language plpgsql security definer set search_path = public as $$
declare uid uuid := require_user(); bal bigint; r driver_wallet_settlements;
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if not exists (select 1 from drivers where id = p_driver_id) then raise exception 'driver_unavailable'; end if;
  if p_request_id is not null then
    select * into r from driver_wallet_settlements where request_id = p_request_id;
    if found then return r; end if;
  end if;
  -- قفل صف المندوب لمنع تصفيرين متزامنين
  perform 1 from drivers where id = p_driver_id for update;
  bal := (_driver_wallet_json(p_driver_id) ->> 'balance')::bigint;
  if bal <= 0 then raise exception 'wallet_empty'; end if;
  if p_amount is distinct from bal then raise exception 'wallet_amount_mismatch:%', bal; end if;
  insert into driver_wallet_settlements (driver_id, amount, kind, note, request_id, created_by)
  values (p_driver_id, bal, 'settlement', btrim(coalesce(p_note, '')), p_request_id, uid)
  returning * into r;
  perform notify_user(p_driver_id, 'تم تصفير محفظتك', 'استلمت الشركة ' || to_char(bal, 'FM999,999,999') || ' د.ع. تكدر ترجع تستقبل الطلبات.',
                      jsonb_build_object('type', 'wallet'));
  return r;
end $$;

-- الإدارة: تشغيل/إيقاف المحفظة وتغيير الحد
create or replace function admin_set_driver_wallet(p_enabled boolean, p_limit int)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_limit is null or p_limit < 10000 or p_limit > 10000000 then raise exception 'invalid_limit'; end if;
  insert into app_settings (key, value, updated_at)
  values ('driver_wallet', jsonb_build_object('enabled', coalesce(p_enabled, true), 'limit', p_limit), now())
  on conflict (key) do update set value = excluded.value, updated_at = now();
  return (select value from app_settings where key = 'driver_wallet');
end $$;

grant execute on function driver_wallet() to authenticated;
grant execute on function admin_driver_wallets() to authenticated;
grant execute on function admin_driver_wallet(uuid) to authenticated;
grant execute on function admin_settle_driver_wallet(uuid, bigint, text, uuid) to authenticated;
grant execute on function admin_set_driver_wallet(boolean, int) to authenticated;
revoke execute on function _driver_wallet_setting() from public, anon, authenticated;
revoke execute on function _driver_wallet_collected(uuid) from public, anon, authenticated;
revoke execute on function _driver_wallet_json(uuid) from public, anon, authenticated;
revoke execute on function _driver_wallet_locked(uuid) from public, anon, authenticated;

notify pgrst, 'reload schema';

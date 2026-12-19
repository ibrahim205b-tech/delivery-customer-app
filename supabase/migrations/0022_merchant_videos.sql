-- =====================================================================
-- WASEL | فيديوهات المطاعم (0022)
-- صاحب المطعم ينشر فيديوهات قصيرة لأكله، والزبون يقلّب بيها من التطبيق.
--   * الملف نفسه بحاوية media تحت merchants/<merchant_id>/videos/ (سياسات 0004 تكفي للرفع)
--   * هذا الجدول يحفظ المسار والوصف والمنتج المرتبط (اختياري)
--   * الكتابة فقط عبر الدوال أدناه؛ الزبون يقرأ فيديوهات المحلات المعتمدة غير المخفية
--   * الإدارة تكدر تخفي أي فيديو
-- التأثير: جدول ودوال جديدة فقط، لا يغيّر أي بيانات موجودة.
-- =====================================================================

create table if not exists merchant_videos (
  id           uuid primary key default gen_random_uuid(),
  merchant_id  uuid not null references merchants (id) on delete cascade,
  video_path   text not null check (length(video_path) between 10 and 300),
  caption      text not null default '' check (length(caption) <= 300),
  product_id   uuid references products (id) on delete set null,
  duration_sec int check (duration_sec is null or duration_sec between 1 and 90),
  is_hidden    boolean not null default false,
  view_count   int not null default 0,
  created_at   timestamptz not null default now()
);
create index if not exists merchant_videos_feed_idx on merchant_videos (created_at desc) where not is_hidden;
create index if not exists merchant_videos_merchant_idx on merchant_videos (merchant_id, created_at desc);

alter table merchant_videos enable row level security;
drop policy if exists merchant_videos_read on merchant_videos;
create policy merchant_videos_read on merchant_videos for select to authenticated
  using ((not is_hidden and exists (select 1 from merchants m where m.id = merchant_id and m.status = 'approved'))
         or owns_merchant(merchant_id) or is_admin());
revoke all on merchant_videos from anon, authenticated;
grant select on merchant_videos to authenticated;
grant all on merchant_videos to service_role;

-- ينشر فيديو بعد ما ينرفع الملف. المسار لازم يكون داخل مجلد فيديوهات نفس المحل.
create or replace function merchant_add_video(p_merchant_id uuid, p_path text, p_caption text default '',
                                              p_product_id uuid default null, p_duration_sec int default null)
returns merchant_videos language plpgsql security definer set search_path = public as $$
declare v merchant_videos; n int;
begin
  perform require_user();
  if not owns_merchant(p_merchant_id) and not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_path is null or p_path not like 'merchants/' || p_merchant_id::text || '/videos/%' or p_path like '%..%' then
    raise exception 'invalid_video_path' using errcode = '22023';
  end if;
  if p_product_id is not null and not exists (select 1 from products where id = p_product_id and merchant_id = p_merchant_id) then
    raise exception 'invalid_product' using errcode = '22023';
  end if;
  select count(*) into n from merchant_videos where merchant_id = p_merchant_id;
  if n >= 30 then raise exception 'too_many_videos' using errcode = '22023'; end if;
  insert into merchant_videos (merchant_id, video_path, caption, product_id, duration_sec)
  values (p_merchant_id, p_path, trim(coalesce(p_caption, '')), p_product_id, p_duration_sec)
  returning * into v;
  return v;
end $$;

-- تعديل الوصف والمنتج المرتبط فقط
create or replace function merchant_update_video(p_id uuid, p_caption text, p_product_id uuid default null)
returns merchant_videos language plpgsql security definer set search_path = public as $$
declare v merchant_videos;
begin
  perform require_user();
  select * into v from merchant_videos where id = p_id;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if not owns_merchant(v.merchant_id) and not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_product_id is not null and not exists (select 1 from products where id = p_product_id and merchant_id = v.merchant_id) then
    raise exception 'invalid_product' using errcode = '22023';
  end if;
  update merchant_videos set caption = trim(coalesce(p_caption, '')), product_id = p_product_id where id = p_id returning * into v;
  return v;
end $$;

-- يحذف السجل ويرجّع مسار الملف حتى التطبيق يمسحه من التخزين
create or replace function merchant_delete_video(p_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare v merchant_videos;
begin
  perform require_user();
  select * into v from merchant_videos where id = p_id;
  if not found then return null; end if;
  if not owns_merchant(v.merchant_id) and not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from merchant_videos where id = p_id;
  return v.video_path;
end $$;

-- الإدارة: إخفاء/إظهار فيديو
create or replace function admin_set_video_hidden(p_id uuid, p_hidden boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  update merchant_videos set is_hidden = p_hidden where id = p_id;
end $$;

-- عدّاد المشاهدات (يظهر لصاحب المطعم). فقط للفيديوهات الظاهرة للزبون.
create or replace function record_video_view(p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return; end if;
  update merchant_videos v set view_count = view_count + 1
   where v.id = p_id and not v.is_hidden
     and exists (select 1 from merchants m where m.id = v.merchant_id and m.status = 'approved');
end $$;

revoke all on function merchant_add_video(uuid, text, text, uuid, int) from public, anon;
revoke all on function merchant_update_video(uuid, text, uuid) from public, anon;
revoke all on function merchant_delete_video(uuid) from public, anon;
revoke all on function admin_set_video_hidden(uuid, boolean) from public, anon;
revoke all on function record_video_view(uuid) from public, anon;
grant execute on function merchant_add_video(uuid, text, text, uuid, int) to authenticated;
grant execute on function merchant_update_video(uuid, text, uuid) to authenticated;
grant execute on function merchant_delete_video(uuid) to authenticated;
grant execute on function admin_set_video_hidden(uuid, boolean) to authenticated;
grant execute on function record_video_view(uuid) to authenticated;

notify pgrst, 'reload schema';

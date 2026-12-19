-- =====================================================================
-- اختبار فيديوهات المطاعم (0022): مين ينشر، مين يشوف، المسار، الإخفاء، الحذف، المشاهدات
--   bash supabase/tests/run.sh
-- =====================================================================
\set ON_ERROR_STOP 1
\set QUIET 1

create schema if not exists t;
grant usage on schema t to authenticated;
create or replace function t.ok(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is distinct from true then raise exception 'FAIL: %', msg; end if;
  raise notice 'PASS: %', msg;
end $$;
create or replace function t.fails(cmd text, pattern text, msg text) returns void language plpgsql as $$
begin
  begin
    execute cmd;
  exception when others then
    if sqlerrm ilike '%' || pattern || '%' then raise notice 'PASS: % (%)', msg, sqlerrm; return; end if;
    raise exception 'FAIL: % — unexpected error: %', msg, sqlerrm;
  end;
  raise exception 'FAIL: % — command succeeded but should fail', msg;
end $$;
create or replace function t.login(uid uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claim.sub', coalesce(uid::text, ''), false); end $$;
grant execute on all functions in schema t to authenticated;
create table t.ids (k text primary key, v uuid);
grant select, insert, update on t.ids to authenticated;
create or replace function t.id(key text) returns uuid language sql stable as $$ select v from t.ids where k = key $$;

-- ---------- التهيئة (كمدير قاعدة البيانات) ----------
insert into auth.users (email, raw_user_meta_data) values
  ('9647710000001@phone.wasel.app', '{"full_name":"مدير","phone":"07710000001"}'),
  ('9647710000002@phone.wasel.app', '{"full_name":"صاحب مطعم أ","phone":"07710000002"}'),
  ('9647710000003@phone.wasel.app', '{"full_name":"صاحب مطعم ب","phone":"07710000003"}'),
  ('9647710000004@phone.wasel.app', '{"full_name":"زبون","phone":"07710000004"}');
insert into t.ids select 'admin', id from auth.users where email like '%0001@%';
insert into t.ids select 'ownA', id from auth.users where email like '%0002@%';
insert into t.ids select 'ownB', id from auth.users where email like '%0003@%';
insert into t.ids select 'cust', id from auth.users where email like '%0004@%';
insert into user_roles (user_id, role) values (t.id('admin'), 'admin');

with x as (insert into merchants (category_id, name, lat, lng, status, owner_id)
  values ('restaurants', 'مطعم أ', 33.30, 44.43, 'approved', t.id('ownA')) returning id) insert into t.ids select 'mA', id from x;
with x as (insert into merchants (category_id, name, lat, lng, status, owner_id)
  values ('restaurants', 'مطعم ب (بانتظار الاعتماد)', 33.30, 44.43, 'pending', t.id('ownB')) returning id) insert into t.ids select 'mB', id from x;
with x as (insert into products (merchant_id, name, price) values (t.id('mA'), 'تكة', 7000) returning id) insert into t.ids select 'pA', id from x;
with x as (insert into products (merchant_id, name, price) values (t.id('mB'), 'كص', 6000) returning id) insert into t.ids select 'pB', id from x;

set role authenticated;

-- 1) النشر
select t.login(t.id('ownA'));
with x as (select (merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/a1.mp4', '  تكة على الفحم  ', t.id('pA'), 20)).id)
  insert into t.ids select 'v1', id from x;
select t.ok((select caption from merchant_videos where id = t.id('v1')) = 'تكة على الفحم', 'صاحب المطعم ينشر فيديو ويرتبط بمنتجه');
select t.fails($$select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mB') || '/videos/x.mp4')$$, 'invalid_video_path', 'المسار لازم يكون بمجلد نفس المحل');
select t.fails($$select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/../../x.mp4')$$, 'invalid_video_path', 'ما يقبل مسار بيه ..');
select t.fails($$select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/b.mp4', '', t.id('pB'))$$, 'invalid_product', 'ما يربط منتج من محل ثاني');
select t.fails($$select merchant_add_video(t.id('mB'), 'merchants/' || t.id('mB') || '/videos/b.mp4')$$, 'forbidden', 'ما ينشر باسم محل غيره');
select t.fails($$insert into merchant_videos (merchant_id, video_path) values (t.id('mA'), 'merchants/x/videos/y.mp4')$$, 'permission denied', 'ما يكتب بالجدول مباشرة');

select t.login(t.id('ownB'));
with x as (select (merchant_add_video(t.id('mB'), 'merchants/' || t.id('mB') || '/videos/b1.mp4', 'كص')).id)
  insert into t.ids select 'v2', id from x;
select t.ok((select count(*) from merchant_videos where id = t.id('v2')) = 1, 'المحل غير المعتمد يشوف فيديوه');

-- 2) القراءة
select t.login(t.id('cust'));
select t.ok((select count(*) from merchant_videos) = 1, 'الزبون يشوف فيديوهات المحلات المعتمدة فقط');
select t.fails($$select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/c.mp4')$$, 'forbidden', 'الزبون ما ينشر');
select record_video_view(t.id('v1'));
select record_video_view(t.id('v1'));
select record_video_view(t.id('v2'));

select t.login(t.id('ownA'));
select t.ok((select view_count from merchant_videos where id = t.id('v1')) = 2, 'المشاهدات تنحسب');
select t.login(t.id('ownB'));
select t.ok((select view_count from merchant_videos where id = t.id('v2')) = 0, 'فيديو المحل غير المعتمد ما ياخذ مشاهدات');

-- 3) التعديل
select t.login(t.id('ownA'));
select merchant_update_video(t.id('v1'), 'تكة لحم طازة', null);
select t.ok((select caption = 'تكة لحم طازة' and product_id is null from merchant_videos where id = t.id('v1')), 'صاحب المطعم يعدل الوصف');
select t.login(t.id('ownB'));
select t.fails($$select merchant_update_video(t.id('v1'), 'تخريب')$$, 'forbidden', 'ما يعدل فيديو غيره');
select t.fails($$select merchant_delete_video(t.id('v1'))$$, 'forbidden', 'ما يحذف فيديو غيره');

-- 4) الإخفاء من الإدارة
select t.login(t.id('ownA'));
select t.fails($$select admin_set_video_hidden(t.id('v1'), true)$$, 'forbidden', 'صاحب المطعم ما يستعمل دوال الإدارة');
select t.login(t.id('admin'));
select admin_set_video_hidden(t.id('v1'), true);
select t.login(t.id('cust'));
select t.ok((select count(*) from merchant_videos) = 0, 'الفيديو المخفي ما يبين للزبون');
select t.login(t.id('ownA'));
select t.ok((select count(*) from merchant_videos where id = t.id('v1')) = 1, 'صاحب المطعم يبقى يشوف فيديوه المخفي');

-- 5) الحد الأعلى
select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/n' || g || '.mp4') from generate_series(2, 30) g;
select t.fails($$select merchant_add_video(t.id('mA'), 'merchants/' || t.id('mA') || '/videos/over.mp4')$$, 'too_many_videos', 'حد أعلى 30 فيديو للمحل');

-- 6) الحذف يرجّع المسار
select t.ok(merchant_delete_video(t.id('v1')) = 'merchants/' || t.id('mA') || '/videos/a1.mp4', 'الحذف يرجّع مسار الملف حتى ينمسح');
select t.ok((select count(*) from merchant_videos where id = t.id('v1')) = 0, 'الفيديو انحذف');

reset role;

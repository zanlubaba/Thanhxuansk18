-- =====================================================================
--  WEB LỚP SK18 — TẠO KHO DỮ LIỆU (dán toàn bộ file này vào Supabase → SQL Editor → Run)
-- =====================================================================

-- 1) Bảng chứa mọi nội dung của web (hồ sơ, bài đăng, lưu bút, nhạc...)
create table if not exists public.docs (
  collection text not null,
  id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (collection, id)
);

-- 2) Danh sách email được phép chỉnh sửa web
create table if not exists public.editors (email text primary key);

-- 3) Hàm kiểm tra "người đang đăng nhập có nằm trong danh sách editors không"
create or replace function public.is_editor() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.editors e
    where lower(e.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

alter table public.docs enable row level security;
alter table public.editors enable row level security;

-- 4) Quyền trên bảng docs: AI CŨNG XEM ĐƯỢC, chỉ editors mới thêm / sửa / xóa
drop policy if exists docs_read on public.docs;
create policy docs_read on public.docs for select using (true);
drop policy if exists docs_ins on public.docs;
create policy docs_ins on public.docs for insert with check (public.is_editor());
drop policy if exists docs_upd on public.docs;
create policy docs_upd on public.docs for update using (public.is_editor()) with check (public.is_editor());
drop policy if exists docs_del on public.docs;
create policy docs_del on public.docs for delete using (public.is_editor());

-- 5) Lưu bút: ai cũng GỬI được (chỉ thêm mới); chỉ editors mới xóa được.
--    Muốn khóa lưu bút (chỉ quản trị viết), bỏ dấu -- ở dòng dưới rồi Run:
-- drop policy if exists letters_ins on public.docs;
drop policy if exists letters_ins on public.docs;
create policy letters_ins on public.docs for insert with check (collection = 'letters');

-- 6) Mỗi người đăng nhập chỉ thấy dòng email của chính mình trong bảng editors
drop policy if exists editors_self on public.editors;
create policy editors_self on public.editors for select
  using (lower(email) = lower(coalesce(auth.jwt() ->> 'email', '')));

-- 7) Kho ảnh/video (bucket "media"): ai cũng xem được, chỉ editors được tải lên / sửa / xóa
insert into storage.buckets (id, name, public, file_size_limit)
values ('media', 'media', true, 52428800)
on conflict (id) do update set public = true, file_size_limit = 52428800;

drop policy if exists media_ins on storage.objects;
create policy media_ins on storage.objects for insert with check (bucket_id = 'media' and public.is_editor());
drop policy if exists media_upd on storage.objects;
create policy media_upd on storage.objects for update using (bucket_id = 'media' and public.is_editor());
drop policy if exists media_del on storage.objects;
create policy media_del on storage.objects for delete using (bucket_id = 'media' and public.is_editor());

-- 8) >>> ĐỔI EMAIL Ở ĐÂY thành email quản trị của bạn (đúng email bạn sẽ tạo tài khoản ở bước 3 trong README) <<<
insert into public.editors (email) values ('EMAIL_CUA_BAN@gmail.com') on conflict do nothing;
-- Muốn thêm người khác được quyền chỉnh sửa:
-- insert into public.editors (email) values ('nguoi.khac@gmail.com') on conflict do nothing;

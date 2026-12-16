-- 資安修正：後台寫入只限管理員
--
-- 問題：
--   1. reel_links、video_works、video_section_settings 的「Authenticated can …」policy
--      實際套用在 {public} 角色（含 anon），任何拿到前端公開 key 的人都能新增／修改／刪除。
--   2. 其他表的寫入 policy 是「authenticated using (true)」，只要能註冊帳號就能改整個作品集。
-- 修法：新增 admin_users 名單與 is_admin()，所有寫入（及後台的「讀全部」）都改成只限名單內的人。
-- 公開讀取的 policy 一律不動。

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admin_users enable row level security;
revoke all on public.admin_users from anon, authenticated;

insert into public.admin_users (user_id)
select id from auth.users where id = 'a6cf52aa-4497-4fc6-9b99-13d71f0d9738'
on conflict do nothing;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()));
$$;
revoke all on function public.is_admin() from public;
revoke execute on function public.is_admin() from anon;
grant execute on function public.is_admin() to authenticated;

-- 移除舊的寫入 / 後台讀取 policy（公開讀取的保留）
drop policy if exists "about_content admin write" on public.about_content;
drop policy if exists "about_stats admin write" on public.about_stats;
drop policy if exists "about_tools admin write" on public.about_tools;
drop policy if exists "about_traits admin write" on public.about_traits;
drop policy if exists "Authenticated users can delete content_versions" on public.content_versions;
drop policy if exists "Authenticated users can insert content_versions" on public.content_versions;
drop policy if exists "Authenticated users can read content_versions" on public.content_versions;
drop policy if exists "Authenticated can delete page_layouts" on public.page_layouts;
drop policy if exists "Authenticated can insert page_layouts" on public.page_layouts;
drop policy if exists "Authenticated can update page_layouts" on public.page_layouts;
drop policy if exists "Authenticated can delete sections" on public.project_sections;
drop policy if exists "Authenticated can insert sections" on public.project_sections;
drop policy if exists "Authenticated can read all sections" on public.project_sections;
drop policy if exists "Authenticated can update sections" on public.project_sections;
drop policy if exists "Authenticated can delete projects" on public.projects;
drop policy if exists "Authenticated can insert projects" on public.projects;
drop policy if exists "Authenticated can read all projects" on public.projects;
drop policy if exists "Authenticated can update projects" on public.projects;
drop policy if exists "Authenticated can delete reel links" on public.reel_links;
drop policy if exists "Authenticated can insert reel links" on public.reel_links;
drop policy if exists "Authenticated can read all reel links" on public.reel_links;
drop policy if exists "Authenticated can update reel links" on public.reel_links;
drop policy if exists "Authenticated can insert site content" on public.site_content;
drop policy if exists "Authenticated can update site content" on public.site_content;
drop policy if exists "video_categories admin all" on public.video_categories;
drop policy if exists "Authenticated can insert video section settings" on public.video_section_settings;
drop policy if exists "Authenticated can update video section settings" on public.video_section_settings;
drop policy if exists "Authenticated can delete video works" on public.video_works;
drop policy if exists "Authenticated can insert video works" on public.video_works;
drop policy if exists "Authenticated can read all video works" on public.video_works;
drop policy if exists "Authenticated can update video works" on public.video_works;
drop policy if exists "videos admin all" on public.videos;

-- 管理員：全部可讀寫
do $$
declare t text;
begin
  foreach t in array array[
    'about_content', 'about_stats', 'about_tools', 'about_traits', 'content_versions',
    'page_layouts', 'project_sections', 'projects', 'reel_links', 'site_content',
    'video_categories', 'video_section_settings', 'video_works', 'videos'
  ] loop
    execute format(
      'create policy "%1$s admin all" on public.%1$I for all to authenticated using (public.is_admin()) with check (public.is_admin())',
      t
    );
  end loop;
end $$;

-- Storage：project-media 上傳／修改／刪除只限管理員（公開讀取不動）
drop policy if exists "Authenticated users can delete project-media" on storage.objects;
drop policy if exists "Authenticated users can update project-media" on storage.objects;
drop policy if exists "Authenticated users can upload to project-media" on storage.objects;
create policy "project-media admin insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'project-media' and public.is_admin());
create policy "project-media admin update" on storage.objects for update to authenticated
  using (bucket_id = 'project-media' and public.is_admin())
  with check (bucket_id = 'project-media' and public.is_admin());
create policy "project-media admin delete" on storage.objects for delete to authenticated
  using (bucket_id = 'project-media' and public.is_admin());

-- Advisor：set_updated_at 的 search_path
alter function public.set_updated_at() set search_path = '';

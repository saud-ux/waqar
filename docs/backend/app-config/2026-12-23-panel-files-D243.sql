-- D243 (applied 2026-12-23 as migration d243_panel_files): pictures and language files the panel publishes.
-- Public read (the apps fetch FILE + path); writes only for the owner, like app_config.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('panel-files', 'panel-files', true, 5242880, array['image/jpeg','image/png','image/webp','application/json'])
on conflict (id) do nothing;

create policy "panel-files owner insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'panel-files' and public.is_waqar_owner());
create policy "panel-files owner update" on storage.objects for update to authenticated
  using (bucket_id = 'panel-files' and public.is_waqar_owner());
create policy "panel-files owner delete" on storage.objects for delete to authenticated
  using (bucket_id = 'panel-files' and public.is_waqar_owner());
create policy "panel-files owner select" on storage.objects for select to authenticated
  using (bucket_id = 'panel-files' and public.is_waqar_owner());
-- Paths: img/<sha1 16>.<jpg|png|webp> and lang/<code>-<time36>.json.

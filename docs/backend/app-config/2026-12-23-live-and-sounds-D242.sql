-- D242 (2026-12-23): the control panel, phase 2. APPLIED 2026-12-23 (migrations d242_live_and_adhan_sounds, d242_live_photos) in «waqar». Two things, both additions; nothing that exists changes.
--
-- 1. Live changes. app_config joins Supabase Realtime, so an app that is open hears a change the moment the owner
--    presses «انشر» and reads the table again (the apps still read it on every opening, as in D240). The app
--    listens with the public key only; Realtime keeps the same row rules (everyone may read app_config).
--
-- 2. Muezzins from the panel. A new public bucket «adhan-sounds» holds the recordings; the list itself is one more
--    app_config key, «adhan_sounds», so it is live like the rest. Only the owner's confirmed account may add,
--    change or delete files (the same rule as the home photos, D223). The app only downloads.
--
-- The key (value is jsonb):
--
-- adhan_sounds — the adhan sounds the person can choose, in this order.
--   [{"id": "m-k3x9", "name": "أذان الحرم", "seconds": 27.4, "file": "m-k3x9-5f2c1a.wav"},
--    {"id": "first"}, {"id": "second", "hidden": true}, {"id": "system"}]
--   id: "first", "second", "system" are the app's own sounds (its own names unless "name" is given); any other id
--       (1–40 of a–z 0–9 -) is a new sound and needs "file" and "seconds".
--   name: up to 40 characters. seconds: more than 0 and at most 30 (iOS plays 30 seconds at most).
--   file: the path inside the bucket adhan-sounds, 1–80 of A–Z a–z 0–9 . _ -, ending in .wav. A new recording gets
--       a new file name, so phones download it again. The public address is
--       https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/adhan-sounds/<file>
--   hidden: true leaves it out of the list. The app's own sounds not listed follow in the app's order.
--   At most 12 sounds. A sound the person chose that is hidden, removed, or not downloaded yet plays as the
--   app's first sound until it is ready.
--   The file: WAV, 16-bit PCM, one channel, 22050 Hz, at most 30 seconds (about 1.3 MB). The panel makes it from
--   whatever the owner uploads.

-- 1. Realtime
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'app_config') then
    alter publication supabase_realtime add table public.app_config;
  end if;
end $$;

-- 2. The recordings
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('adhan-sounds', 'adhan-sounds', true, 3145728, array['audio/wav', 'audio/x-wav', 'audio/wave'])
on conflict (id) do nothing;

drop policy if exists "owner uploads adhan sounds" on storage.objects;
create policy "owner uploads adhan sounds" on storage.objects for insert to authenticated
  with check (bucket_id = 'adhan-sounds' and public.is_waqar_owner());
drop policy if exists "owner changes adhan sounds" on storage.objects;
create policy "owner changes adhan sounds" on storage.objects for update to authenticated
  using (bucket_id = 'adhan-sounds' and public.is_waqar_owner());
drop policy if exists "owner deletes adhan sounds" on storage.objects;
create policy "owner deletes adhan sounds" on storage.objects for delete to authenticated
  using (bucket_id = 'adhan-sounds' and public.is_waqar_owner());
drop policy if exists "owner lists adhan sounds" on storage.objects;
create policy "owner lists adhan sounds" on storage.objects for select to authenticated
  using (bucket_id = 'adhan-sounds' and public.is_waqar_owner());

-- 3. (applied as migration d242_live_photos) The home photos (D223) and share backgrounds (D186) are live too.
do $$
declare t text;
begin
  foreach t in array array['home_backgrounds','share_backgrounds'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

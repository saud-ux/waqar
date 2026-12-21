-- D223 (owner, 2026-12-21): the Home photo, one for the light look and one for the dark look, chosen on the
-- feedback page (waqar-feedback.vercel.app) and reaching the app without an update or a TestFlight build.
-- With none shown for a look, the app keeps its own photo.
--
-- Run once in the Supabase project «waqar» (oirphxkoynjmqwaloexa): SQL Editor → New query → paste → Run.
-- It changes nothing that exists: it adds one table and one storage bucket. It needs D186 run before it,
-- for the function public.is_waqar_owner().
--
-- Who can do what (the same as the share backgrounds, D186):
--   * The app (anon key) reads only the photos marked shown. It cannot add, change or delete any.
--   * Only the owner's confirmed account can upload photos and add, change or delete them.
--   * The photos are public (anyone with a photo's link can open it); they are wallpapers, nothing private.
--
-- The page uploads the scene ready-made: the photo already placed and zoomed the way the owner set it, with
-- its own sky carried on above it, 1170 px wide. Its bottom edge is where the photo ends on Home (just under
-- the top of the prayer times card). The app only scales it to the screen width; the veil, the tint and the
-- fade into the page are the app's, as for its own photo.

create table if not exists public.home_backgrounds (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  name text not null check (char_length(name) between 1 and 60),
  -- The photo's path inside the bucket «home-backgrounds».
  path text not null unique check (path ~ '^[a-z0-9-]+\.(jpg|png|webp)$'),
  -- The look it belongs to: the light look («النهاري») or the dark look («الداكن»).
  look text not null check (look in ('light', 'dark')),
  -- The colour along the photo's top edge, for the space above it when the page is pulled down.
  sky text not null default '#e9d4cc' check (sky ~ '^#[0-9a-f]{6}$'),
  active boolean not null default true,
  -- D96/D118: App Store builds show only photos whose rights the owner has confirmed.
  rights_confirmed boolean not null default false
);

-- One shown photo per look. The page hides the old one first; if two ever race, the second fails.
create unique index if not exists home_backgrounds_one_shown on public.home_backgrounds (look) where active;

alter table public.home_backgrounds enable row level security;

drop policy if exists "app reads shown home photos" on public.home_backgrounds;
create policy "app reads shown home photos" on public.home_backgrounds
  for select to anon, authenticated using (active or public.is_waqar_owner());

drop policy if exists "owner manages home photos" on public.home_backgrounds;
create policy "owner manages home photos" on public.home_backgrounds
  for all to authenticated using (public.is_waqar_owner()) with check (public.is_waqar_owner());

revoke all on public.home_backgrounds from anon, authenticated;
grant select on public.home_backgrounds to anon, authenticated;
grant insert, update, delete on public.home_backgrounds to authenticated;

-- The photos. Public read by link; at most 5 MB; photos only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('home-backgrounds', 'home-backgrounds', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "owner uploads home photos" on storage.objects;
create policy "owner uploads home photos" on storage.objects
  for insert to authenticated with check (bucket_id = 'home-backgrounds' and public.is_waqar_owner());

drop policy if exists "owner changes home photos" on storage.objects;
create policy "owner changes home photos" on storage.objects
  for update to authenticated using (bucket_id = 'home-backgrounds' and public.is_waqar_owner());

drop policy if exists "owner deletes home photos" on storage.objects;
create policy "owner deletes home photos" on storage.objects
  for delete to authenticated using (bucket_id = 'home-backgrounds' and public.is_waqar_owner());

drop policy if exists "owner lists home photos" on storage.objects;
create policy "owner lists home photos" on storage.objects
  for select to authenticated using (bucket_id = 'home-backgrounds' and public.is_waqar_owner());

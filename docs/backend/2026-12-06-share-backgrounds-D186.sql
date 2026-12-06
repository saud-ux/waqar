-- D186 (owner, 2026-12-06): share-card backgrounds the owner adds from the feedback page
-- (waqar-feedback.vercel.app) reach the app without an update or a TestFlight build.
--
-- Run once in the Supabase project «waqar» (oirphxkoynjmqwaloexa): SQL Editor → New query → paste → Run.
-- It changes nothing that exists: it adds one table and one storage bucket.
--
-- Who can do what:
--   * The app (anon key) reads only the backgrounds marked active. It cannot add, change or delete any.
--   * Only the owner's confirmed account can upload photos and add, change or delete backgrounds.
--   * The photos are public (anyone with a photo's link can open it); they are wallpapers, nothing private.

-- The owner, by account id, so a stranger who signs up on the page with another email gets nothing.
create or replace function public.is_waqar_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from auth.users u
    where u.id = auth.uid()
      and lower(u.email) = 'saud.alhmad123@gmail.com'
      and u.email_confirmed_at is not null
  );
$$;
revoke all on function public.is_waqar_owner() from public;
grant execute on function public.is_waqar_owner() to anon, authenticated;

create table if not exists public.share_backgrounds (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  name text not null check (char_length(name) between 1 and 60),
  -- The photo's path inside the bucket «share-backgrounds».
  path text not null unique check (path ~ '^[a-z0-9-]+\.(jpg|png|webp)$'),
  -- Where the text sits on the photo, and whether it is light text on a dark veil or dark on light.
  layout text not null default 'middle' check (layout in ('top', 'middle', 'bottom')),
  ink text not null default 'light' check (ink in ('light', 'dark')),
  position int not null default 0,
  active boolean not null default true,
  -- D96/D118: App Store builds show only photos whose rights the owner has confirmed.
  rights_confirmed boolean not null default false
);

alter table public.share_backgrounds enable row level security;

drop policy if exists "app reads active backgrounds" on public.share_backgrounds;
create policy "app reads active backgrounds" on public.share_backgrounds
  for select to anon, authenticated using (active or public.is_waqar_owner());

drop policy if exists "owner manages backgrounds" on public.share_backgrounds;
create policy "owner manages backgrounds" on public.share_backgrounds
  for all to authenticated using (public.is_waqar_owner()) with check (public.is_waqar_owner());

revoke all on public.share_backgrounds from anon, authenticated;
grant select on public.share_backgrounds to anon, authenticated;
grant insert, update, delete on public.share_backgrounds to authenticated;

-- The photos. Public read by link; at most 5 MB; photos only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('share-backgrounds', 'share-backgrounds', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "owner uploads backgrounds" on storage.objects;
create policy "owner uploads backgrounds" on storage.objects
  for insert to authenticated with check (bucket_id = 'share-backgrounds' and public.is_waqar_owner());

drop policy if exists "owner changes backgrounds" on storage.objects;
create policy "owner changes backgrounds" on storage.objects
  for update to authenticated using (bucket_id = 'share-backgrounds' and public.is_waqar_owner());

drop policy if exists "owner deletes backgrounds" on storage.objects;
create policy "owner deletes backgrounds" on storage.objects
  for delete to authenticated using (bucket_id = 'share-backgrounds' and public.is_waqar_owner());

-- The owner's page lists the bucket's files when it deletes one.
drop policy if exists "owner lists backgrounds" on storage.objects;
create policy "owner lists backgrounds" on storage.objects
  for select to authenticated using (bucket_id = 'share-backgrounds' and public.is_waqar_owner());

-- Added the same day: the owner picks the section of «شارك» a photo shows in.
-- 'waqar' = «ثيم وقار», 'photos' = «صور عامة».
alter table public.share_backgrounds add column if not exists kind text not null default 'photos'
  check (kind in ('waqar', 'photos'));

-- D240 (2026-12-22): the control panel, phase 1. A few settings the owner changes from the panel reach both
-- apps (iPhone and Android) without an update or a TestFlight build.
--
-- APPLIED 2026-12-22 (migration d240_app_config) in the Supabase project «waqar» (oirphxkoynjmqwaloexa): SQL Editor → New query →
-- paste → Run. It changes nothing that exists: it adds one table. It needs D186 run before it, for the function
-- public.is_waqar_owner().
--
-- Who can do what (the same as the share backgrounds, D186, and the Home photos, D223):
--   * The app (anon key) reads the rows. It cannot add, change or delete any.
--   * Only the owner's confirmed account (the panel) can add, change or delete them.
--   * Nothing about the user is sent or stored; the app only reads.
--
-- How the apps read it: on opening, in the background, `GET /rest/v1/app_config?select=key,value`. The last good
-- answer is kept on the phone. With the table empty, missing, unreachable, offline, or a value that is not the
-- shape below, the app behaves exactly as without the panel. Each key stands alone: a bad value in one key
-- leaves the others working. Unknown keys and unknown fields are ignored, so new keys can be added later
-- without breaking the apps already installed.
--
-- Nothing here can change the Quran text, prayer-time calculation, the qibla, or the Umrah places.
--
-- ─────────────────────────────────────────────────────────────────────────────────────────────────────────────
-- The keys (value is jsonb):
--
-- home_sections — the order of the cards under «يومك» on Home, and which are hidden.
--   [{"id": "verse"}, {"id": "reading"}, {"id": "progress", "hidden": true}]
--   ids: "friday"   the Friday card (shows on Fridays only, as now)
--        "reading"  «وقفت هنا» / «ابدأ قراءة القرآن» (continue reading)
--        "progress" the morning/evening adhkar and khatma pair
--        "verse"    «آية اليوم»
--   The listed ids come first, in the listed order; the ones not listed follow in the app's own order
--   (friday, reading, progress, verse). Unknown ids and repeats are ignored. With every card hidden and no
--   announcement, the «يومك» heading hides too.
--
-- announcement — a small card at the top of «يومك», which the person can close (×). Closed once per id, kept
--   on the phone; a new id shows again.
--   {"id": "eid-2027", "active": true, "title": "عيدكم مبارك", "body": "تقبّل الله منا ومنكم", "link": "https://waqarapp.com"}
--   id: 1–64 of A–Z a–z 0–9 . _ - (no spaces). active: false hides it. title up to 80 and body up to 400 characters, at least one of
--   them. link is optional and must start with https:// (anything else is ignored); it shows «افتح الرابط».
--   The text shows as written, in every language.
--
-- features — switches for things the app already has. Missing = on (as now). Only false turns one off.
--   {"ramadan_home_card": false, "verse_share": false, "more_share_cards": false}
--   "ramadan_home_card"  the Ramadan card on Home during Ramadan (the Ramadan page in «المزيد» stays)
--   "verse_share"        the «مشاركة» button on «آية اليوم» («اقرأ في المصحف» stays)
--   "more_share_cards"   the «بطاقات للمشاركة» row in «المزيد» (the share page still opens from the Friday
--                        card, «آية اليوم» and the Friday reminder)
--
-- strings — other words for the app's own words. The key is the Arabic word exactly as in the app's code
--   (the Arabic is the key of tr() in both apps), the value is the new word in that language.
--   {"ar": {"يومك": "يومك اليوم"}, "en": {"يومك": "Your day"}}
--   Languages: "ar", "en". Ignored: empty keys or values, values over 300 characters, keys starting with
--   "surah." (surah names), and a value whose number of {} slots differs from the key's (so «الصفحة {} من 604»
--   must keep one {}). At most 500 words per language. A word applies the next time its page is drawn; all of
--   them from the next opening. Not in the iPhone widgets (they read their own words).
-- ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

create table if not exists public.app_config (
  key text primary key check (key ~ '^[a-z][a-z0-9_]{0,63}$'),
  value jsonb not null,
  updated_at timestamptz not null default now()
);

comment on table public.app_config is
  'D240: settings the control panel changes in both apps without an update. Keys: home_sections, announcement, features, strings (see docs/backend/app-config/app_config.sql).';

-- updated_at follows every change.
create or replace function public.app_config_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists app_config_touch on public.app_config;
create trigger app_config_touch before insert or update on public.app_config
  for each row execute function public.app_config_touch();

alter table public.app_config enable row level security;

drop policy if exists "app reads config" on public.app_config;
create policy "app reads config" on public.app_config
  for select to anon, authenticated using (true);

drop policy if exists "owner manages config" on public.app_config;
create policy "owner manages config" on public.app_config
  for all to authenticated using (public.is_waqar_owner()) with check (public.is_waqar_owner());

revoke all on public.app_config from anon, authenticated;
grant select on public.app_config to anon, authenticated;
grant insert, update, delete on public.app_config to authenticated;

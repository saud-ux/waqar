-- D278 (owner, 2026-12-29: «لو احد ارسل ملاحظه يجيني تنبيه من اللوحه»): a notification on the owner's phone for every new note.
-- APPLIED 2026-12-29 (migration d278_feedback_notify). It needs D184 (public.feedback) and D186 (public.is_waqar_owner). Running it twice is safe.
-- The sender is the Edge Function in docs/backend/functions/feedback-notify; deploy it first.
--
-- 1. owner_push: the owner's own devices that asked for notifications. Only the owner writes, sees and removes them.
-- 2. push_keys: the panel's signing keys, made once by the function. Nobody reads them through the API.
-- 3. feedback.notified_at and feedback_take(): each note is announced once, only while it is new, at most 30 an hour.
-- 4. A trigger that calls the function with the note's number, after the note is saved. A failure there never stops a note.

create extension if not exists pg_net;

create table if not exists public.owner_push (
  endpoint text primary key check (endpoint ~ '^https://[^/\s]+/\S+$' and char_length(endpoint) <= 1000),
  p256dh text not null check (p256dh ~ '^[A-Za-z0-9_-]{80,100}$'),
  auth text not null check (auth ~ '^[A-Za-z0-9_-]{16,40}$'),
  created_at timestamptz not null default now()
);
alter table public.owner_push enable row level security;
revoke all on public.owner_push from anon, authenticated;
grant select, insert, update, delete on public.owner_push to authenticated;
grant select, delete on public.owner_push to service_role;
drop policy if exists "owner keeps own devices" on public.owner_push;
create policy "owner keeps own devices" on public.owner_push
  for all to authenticated using (public.is_waqar_owner()) with check (public.is_waqar_owner());

create table if not exists public.push_keys (
  id int primary key default 1 check (id = 1),
  public_key text not null,
  private_key jsonb not null
);
alter table public.push_keys enable row level security;
revoke all on public.push_keys from anon, authenticated;
grant select, insert, update on public.push_keys to service_role;

alter table public.feedback add column if not exists notified_at timestamptz;

create or replace function public.feedback_take(note bigint)
returns table (kind text, message text, device text)
language sql security definer set search_path = '' as $$
  update public.feedback f set notified_at = now()
   where f.id = note and f.notified_at is null and f.created_at > now() - interval '10 minutes'
     and (select count(*) from public.feedback x where x.notified_at > now() - interval '1 hour') < 30
  returning f.kind, f.message, f.device;
$$;
revoke all on function public.feedback_take(bigint) from public, anon, authenticated;
grant execute on function public.feedback_take(bigint) to service_role;

create or replace function public.feedback_announce() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform net.http_post(
    url := 'https://oirphxkoynjmqwaloexa.supabase.co/functions/v1/feedback-notify',
    body := jsonb_build_object('id', new.id),
    headers := '{"Content-Type": "application/json"}'::jsonb);
  return null;
exception when others then
  raise warning 'feedback_announce: %', sqlerrm;
  return null;
end $$;
revoke all on function public.feedback_announce() from public, anon, authenticated;

drop trigger if exists feedback_announce on public.feedback;
create trigger feedback_announce after insert on public.feedback
  for each row execute function public.feedback_announce();

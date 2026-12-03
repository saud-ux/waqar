-- Applied to Supabase project oirphxkoynjmqwaloexa on 2026-12-03 as migration
-- feedback_reply_and_push_d184 (D184). Kept here as the record of what runs on the server.
-- The notification sender is the Edge Function in docs/backend/functions/feedback-reply-push.

-- D184: the owner's reply to a note, shown in «ملاحظاتي» and sent as a notification.
alter table public.feedback
  add column reply text check (reply is null or char_length(reply) between 1 and 2000),
  add column replied_at timestamptz,
  add column reply_seen_at timestamptz;

grant select (reply, replied_at, reply_seen_at) on public.feedback to authenticated;
grant update (reply) on public.feedback to authenticated;

-- A changed reply is stamped and counts as unread again; an emptied reply is removed.
create function public.feedback_reply_stamp() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.reply := nullif(btrim(new.reply), '');
  if new.reply is distinct from old.reply then
    new.replied_at := case when new.reply is null then null else now() end;
    new.reply_seen_at := null;
  end if;
  return new;
end $$;
create trigger feedback_reply_stamp before update of reply on public.feedback
  for each row execute function public.feedback_reply_stamp();

-- The phone's notification address for its own notes. Nobody reads it through the API;
-- only the reply notification function (service role) does.
create table public.feedback_push (
  client_ref uuid primary key,
  token text not null check (token ~ '^[0-9a-f]{64,200}$'),
  updated_at timestamptz not null default now()
);
alter table public.feedback_push enable row level security;
revoke all on public.feedback_push from anon, authenticated;

create function public.feedback_push_forget() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.feedback_push p where p.client_ref = old.client_ref;
  return old;
end $$;
create trigger feedback_push_forget after delete on public.feedback
  for each row when (old.client_ref is not null) execute function public.feedback_push_forget();

-- The app registers its token for the notes it sent (references it holds); unknown references are ignored.
create function public.feedback_register_push(refs uuid[], token text) returns void
language sql security definer set search_path = '' as $$
  insert into public.feedback_push (client_ref, token, updated_at)
  select distinct f.client_ref, lower(token), now()
  from public.feedback f
  where refs is not null and cardinality(refs) <= 100 and f.client_ref = any (refs)
    and token ~ '^[0-9a-fA-F]{64,200}$'
  on conflict (client_ref) do update set token = excluded.token, updated_at = now();
$$;

-- The status lookup now also returns the reply.
drop function public.feedback_status(uuid[]);
create function public.feedback_status(refs uuid[])
returns table (client_ref uuid, status text, reply text, replied_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select f.client_ref, f.status, f.reply, f.replied_at
  from public.feedback f
  where refs is not null and cardinality(refs) <= 100 and f.client_ref = any (refs);
$$;

-- The app says which replies were opened, for «فتحه المرسل» on the owner's board.
create function public.feedback_reply_seen(refs uuid[]) returns void
language sql security definer set search_path = '' as $$
  update public.feedback f set reply_seen_at = now()
  where refs is not null and cardinality(refs) <= 100 and f.client_ref = any (refs)
    and f.reply is not null and f.reply_seen_at is null;
$$;

revoke all on function public.feedback_status(uuid[]) from public;
revoke all on function public.feedback_register_push(uuid[], text) from public;
revoke all on function public.feedback_reply_seen(uuid[]) from public;
revoke all on function public.feedback_reply_stamp() from public, anon, authenticated;
revoke all on function public.feedback_push_forget() from public, anon, authenticated;
grant execute on function public.feedback_status(uuid[]) to anon, authenticated;
grant execute on function public.feedback_register_push(uuid[], text) to anon;
grant execute on function public.feedback_reply_seen(uuid[]) to anon;

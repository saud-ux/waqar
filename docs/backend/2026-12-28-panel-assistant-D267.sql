-- D267 (2026-12-28): two small tables for the panel. APPLIED 2026-12-28 (migration d267_panel_assistant).
-- Supabase project «waqar»: SQL Editor → New query → paste → Run. It changes nothing that exists, and running it twice
-- is safe. It needs D186 (public.is_waqar_owner) and D240 (public.app_config) run before it.
--
-- 1. app_config_history: every setting as it was before each change, from the panel, the names page or the
--    assistant, so an older value can be brought back. The pages do not read it yet: their «رجّع اللي قبل» is the last
--    publishing only. Only the owner reads it; nobody writes it by hand.
-- 2. assistant_days: how many turns the panel's assistant took each day and how many tokens they used. Only the edge
--    function reads and writes it (service role). No words of any conversation are kept.

create table if not exists public.app_config_history (
  id bigint generated always as identity primary key,
  key text not null,
  -- Null when the row did not exist before the change.
  value jsonb,
  replaced_at timestamptz not null default now()
);
create index if not exists app_config_history_key on public.app_config_history (key, id desc);

create or replace function public.app_config_remember()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.app_config_history (key, value) values (new.key, null);
  elsif tg_op = 'DELETE' then
    insert into public.app_config_history (key, value) values (old.key, old.value);
  elsif new.value is distinct from old.value then
    insert into public.app_config_history (key, value) values (old.key, old.value);
  else
    return null;
  end if;
  -- The last 40 of each key are enough to go back, and the table stays small.
  delete from public.app_config_history h
   where h.key = coalesce(new.key, old.key)
     and h.id <= coalesce((select x.id from public.app_config_history x
                            where x.key = coalesce(new.key, old.key) order by x.id desc offset 40 limit 1), 0);
  return null;
end;
$$;
revoke all on function public.app_config_remember() from public, anon, authenticated;

drop trigger if exists app_config_remember on public.app_config;
create trigger app_config_remember after insert or update or delete on public.app_config
  for each row execute function public.app_config_remember();

alter table public.app_config_history enable row level security;
drop policy if exists "owner reads history" on public.app_config_history;
create policy "owner reads history" on public.app_config_history
  for select to authenticated using (public.is_waqar_owner());
revoke all on public.app_config_history from anon, authenticated;
grant select on public.app_config_history to authenticated;

create table if not exists public.assistant_days (
  day date primary key,
  turns int not null default 0,
  tokens_in bigint not null default 0,
  tokens_out bigint not null default 0
);
alter table public.assistant_days enable row level security;
revoke all on public.assistant_days from anon, authenticated;

-- Counts one turn; null when the day's turns are used up.
create or replace function public.assistant_turn(day_limit int)
returns int
language sql
security definer
set search_path = ''
as $$
  insert into public.assistant_days as d (day, turns)
  select (now() at time zone 'Asia/Riyadh')::date, 1 where day_limit > 0
  on conflict (day) do update set turns = d.turns + 1 where d.turns < day_limit
  returning d.turns;
$$;

create or replace function public.assistant_spent(tokens_in bigint, tokens_out bigint)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.assistant_days d
     set tokens_in = d.tokens_in + assistant_spent.tokens_in, tokens_out = d.tokens_out + assistant_spent.tokens_out
   where d.day = (now() at time zone 'Asia/Riyadh')::date;
$$;
revoke all on function public.assistant_turn(int) from public, anon, authenticated;
revoke all on function public.assistant_spent(bigint, bigint) from public, anon, authenticated;
grant execute on function public.assistant_turn(int) to service_role;
grant execute on function public.assistant_spent(bigint, bigint) to service_role;

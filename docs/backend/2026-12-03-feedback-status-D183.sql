-- Applied to the Supabase project «waqar» (oirphxkoynjmqwaloexa) on 2026-12-03 as migration
-- `feedback_status_for_sender` (D183). Kept here as the record of what the app relies on.
--
-- The sender of a note can see its status (only its status) in «ملاحظاتي». Each note carries a random
-- reference the app keeps on the phone; the app asks for the status of its own references only.
-- The message text is never returned.
alter table public.feedback add column if not exists client_ref uuid;
create unique index if not exists feedback_client_ref_key on public.feedback (client_ref) where client_ref is not null;
grant insert (client_ref) on public.feedback to anon;

create or replace function public.feedback_status(refs uuid[])
returns table (client_ref uuid, status text)
language sql
stable
security definer
set search_path = ''
as $$
  select f.client_ref, f.status
  from public.feedback f
  where refs is not null
    and cardinality(refs) <= 100
    and f.client_ref = any (refs);
$$;

revoke all on function public.feedback_status(uuid[]) from public;
grant execute on function public.feedback_status(uuid[]) to anon, authenticated;

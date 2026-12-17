-- Síň slávy (1.7): the badges next to names in the chat follow the last
-- closed month, not the last chat announcement. A month closed without a
-- card (hof_close_month(…, false), e.g. November 2026, closed by hand before
-- the release) gave nobody a badge.
--
-- Run after 037_hall_of_fame. Safe to re-run.

create or replace function hof_current_badges()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  with last_month as (
    select max(period) as period from hof_awards where kind in ('listener_month', 'chat_month')
  ), last_year as (
    select max(period) as period from hof_awards where kind in ('listener_year', 'chat_year')
  )
  select coalesce(jsonb_agg(jsonb_build_object('user_id', a.user_id, 'kind', a.kind, 'period', a.period, 'value', a.value)), '[]'::jsonb)
  from hof_awards a
  join profiles p on p.id = a.user_id
  where a.place = 1 and not p.hall_of_fame_hidden
    and ((a.kind in ('listener_month', 'chat_month') and a.period = (select period from last_month))
      or (a.kind in ('listener_year', 'chat_year') and a.period = (select period from last_year)));
$$;

revoke all on function hof_current_badges() from public;
grant execute on function hof_current_badges() to anon, authenticated;

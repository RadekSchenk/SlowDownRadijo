-- Data for the station's web dashboard (backend/web/dashboard/): one call
-- returns everything the page shows, as JSON. Counts and sums only — no
-- listener ids, no nicknames, no message texts.
--
-- Callable only with the service role. The page doesn't call it directly:
-- it goes through the `dashboard` Edge Function, which checks the
-- DASHBOARD_TOKEN secret and then calls this with the service-role key.
--
-- Definitions (the same as reports.*, 013):
-- * Active listener on a day: at least 60 s of listening that day, on the
--   listener's own calendar day.
-- * Platform: from the listener's latest app version (…android, …mac, else
--   iOS). A listener who moved from iPhone to Mac counts as Mac.
-- * New listener: their first active day falls in the period.
-- * Periods end yesterday (Prague): today is still being uploaded.
--   Day = yesterday vs. the same weekday a week earlier; week = last 7 days
--   vs. the 7 before; month = last 30 vs. the 30 before; year = last 365.
-- * Chat: messages by listeners (not DJs or admins), deleted ones included
--   (they were written); older than 90 days from the anonymised archive.
--
-- Run after 035. Safe to re-run.

create or replace function public.dashboard_data()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
with
d as (select ((now() at time zone 'Europe/Prague')::date - 1) as yday),
plat as (
  select id,
         case when app_version ilike '%android%' then 'android'
              when app_version ilike '%mac' then 'mac'
              else 'ios' end as platform
  from listeners
),
act as (
  select ld.listener_id, ld.day, sum(ld.seconds)::bigint as seconds
  from listening_daily ld
  group by 1, 2
  having sum(ld.seconds) >= 60
),
firsts as (select listener_id, min(day) as first_day from act group by 1),
msgs as (
  select (created_at at time zone 'Europe/Prague')::date as day, user_id
  from chat_messages where author_role = 'listener'
  union all
  select (created_at at time zone 'Europe/Prague')::date, null
  from chat_archive where author_role = 'listener'
),
regs as (
  select (registered_at at time zone 'Europe/Prague')::date as day
  from profiles where registered_at is not null
),
win as (
  select k, ord, len, shift, yday - len + 1 as cur_from, yday as cur_to,
         yday - len + 1 - shift as prev_from, yday - shift as prev_to
  from d, (values ('day', 1, 1, 7), ('week', 2, 7, 7), ('month', 3, 30, 30), ('year', 4, 365, 365))
       as v(k, ord, len, shift)
),
periods as (
  select w.k, w.ord, w.cur_from, w.cur_to, w.prev_from, w.prev_to,
    (select jsonb_build_object(
       'listeners', count(distinct a.listener_id),
       'hours', round(coalesce(sum(a.seconds), 0) / 3600.0, 1),
       'ios', count(distinct a.listener_id) filter (where p.platform = 'ios'),
       'android', count(distinct a.listener_id) filter (where p.platform = 'android'),
       'mac', count(distinct a.listener_id) filter (where p.platform = 'mac'))
     from act a join plat p on p.id = a.listener_id
     where a.day between w.cur_from and w.cur_to) as cur_listen,
    (select jsonb_build_object(
       'listeners', count(distinct a.listener_id),
       'hours', round(coalesce(sum(a.seconds), 0) / 3600.0, 1),
       'ios', count(distinct a.listener_id) filter (where p.platform = 'ios'),
       'android', count(distinct a.listener_id) filter (where p.platform = 'android'),
       'mac', count(distinct a.listener_id) filter (where p.platform = 'mac'))
     from act a join plat p on p.id = a.listener_id
     where a.day between w.prev_from and w.prev_to) as prev_listen,
    (select count(*) from firsts f where f.first_day between w.cur_from and w.cur_to) as cur_new,
    (select count(*) from firsts f where f.first_day between w.prev_from and w.prev_to) as prev_new,
    (select count(*) from msgs m where m.day between w.cur_from and w.cur_to) as cur_msgs,
    (select count(*) from msgs m where m.day between w.prev_from and w.prev_to) as prev_msgs,
    (select count(distinct m.user_id) from msgs m where m.day between w.cur_from and w.cur_to) as cur_writers,
    (select count(distinct m.user_id) from msgs m where m.day between w.prev_from and w.prev_to) as prev_writers,
    (select count(*) from regs r where r.day between w.cur_from and w.cur_to) as cur_regs,
    (select count(*) from regs r where r.day between w.prev_from and w.prev_to) as prev_regs,
    -- Of the previous period's listeners, how many came back in this one.
    (select round(100.0 * count(*) filter (where exists (
              select 1 from act b where b.listener_id = x.listener_id
                and b.day between w.cur_from and w.cur_to))
            / nullif(count(*), 0), 1)
     from (select distinct listener_id from act
           where day between w.prev_from and w.prev_to) x) as returning_pct
  from win w
),
daily as (
  select g.day::date as day,
    (select count(*) from act a where a.day = g.day) as listeners,
    (select round(coalesce(sum(a.seconds), 0) / 3600.0, 1) from act a where a.day = g.day) as hours,
    (select count(*) from firsts f where f.first_day = g.day) as new_listeners,
    (select count(*) from msgs m where m.day = g.day) as chat_messages,
    (select count(*) from regs r where r.day = g.day) as registrations,
    (select listeners_max from playcz_daily pd where pd.day = g.day) as station_peak
  from d, generate_series((select min(day) from act), d.yday, interval '1 day') g(day)
),
weekly as (
  -- Whole weeks (Monday–Sunday) plus the running one, marked partial.
  select date_trunc('week', a.day)::date as week,
         count(distinct a.listener_id) as listeners,
         round(sum(a.seconds) / 3600.0, 1) as hours,
         count(distinct a.listener_id) filter (where p.platform = 'ios') as ios,
         count(distinct a.listener_id) filter (where p.platform = 'android') as android,
         count(distinct a.listener_id) filter (where p.platform = 'mac') as mac,
         date_trunc('week', a.day)::date + 6 > (select yday from d) as partial
  from act a join plat p on p.id = a.listener_id, d
  where a.day <= d.yday
  group by 1
),
totals as (
  select jsonb_build_object(
    'listeners', (select count(*) from firsts),
    'hours', (select round(coalesce(sum(seconds), 0) / 3600.0) from act),
    'hours_with_archive', (select round((coalesce(sum(total_seconds), 0)
                                         + coalesce((select sum(seconds) from community_archive), 0)) / 3600.0)
                           from listeners),
    'ios', (select count(*) from firsts f join plat p on p.id = f.listener_id where p.platform = 'ios'),
    'android', (select count(*) from firsts f join plat p on p.id = f.listener_id where p.platform = 'android'),
    'mac', (select count(*) from firsts f join plat p on p.id = f.listener_id where p.platform = 'mac'),
    'registered', (select count(*) from regs),
    'chat_messages', (select count(*) from msgs),
    'chat_writers', (select count(distinct user_id) from chat_messages where author_role = 'listener')
  ) as j
)
select jsonb_build_object(
  'generated_at', now(),
  'yesterday', (select yday from d),
  'data_since', (select min(day) from act),
  'totals', (select j from totals),
  'periods', (select jsonb_agg(jsonb_build_object(
      'key', k, 'from', cur_from, 'to', cur_to, 'prev_from', prev_from, 'prev_to', prev_to,
      'cur', cur_listen || jsonb_build_object('new_listeners', cur_new, 'chat_messages', cur_msgs,
                                              'chat_writers', cur_writers, 'registrations', cur_regs),
      'prev', prev_listen || jsonb_build_object('new_listeners', prev_new, 'chat_messages', prev_msgs,
                                                'chat_writers', prev_writers, 'registrations', prev_regs),
      'returning_pct', returning_pct) order by ord) from periods),
  'daily', (select jsonb_agg(to_jsonb(daily) order by day) from daily),
  'weekly', (select jsonb_agg(to_jsonb(weekly) order by week) from weekly)
);
$$;

revoke all on function public.dashboard_data() from public, anon, authenticated;
grant execute on function public.dashboard_data() to service_role;

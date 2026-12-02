-- 033: the longest run of days in a row, ever (Statistiky 1.5).
--
-- A badge once earned stays: "7 dní v řadě" comes from the best run, not
-- the one going on now. get_my_stats as in 032, plus 'best_streak'.
-- Older apps ignore the new key.
--
-- Run after 032_my_stats_first_day. Safe to re-run.

create or replace function get_my_stats(p_since date default (current_date - 13))
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  cfg stats_config;
  mine bigint;
  is_available boolean;
  my_rank bigint;
  all_ranked bigint;
  today date := (now() at time zone 'Europe/Prague')::date;
  week_start date := date_trunc('week', (now() at time zone 'Europe/Prague'))::date;
  month_start date := date_trunc('month', (now() at time zone 'Europe/Prague'))::date;
  last_week jsonb;
  streak integer := 0;
  streak_end date;
  d date;
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  select * into cfg from stats_config limit 1;
  select l.total_seconds into mine from listeners l where l.id = uid;
  mine := coalesce(mine, 0);
  is_available := stats_available();
  all_ranked := (select count(*) from listeners l where l.total_seconds >= cfg.min_listener_seconds);
  my_rank := case
    when is_available and mine >= cfg.min_listener_seconds
      then 1 + (select count(*) from listeners l where l.total_seconds > mine)
    else null
  end;

  -- Days in a row: from today, or from yesterday when today has nothing yet.
  select max(x.day) into streak_end
  from listening_daily x
  where x.listener_id = uid and x.seconds > 0 and x.day in (today, today - 1);
  if streak_end is not null then
    d := streak_end;
    while exists (select 1 from listening_daily x where x.listener_id = uid and x.day = d and x.seconds > 0) loop
      streak := streak + 1;
      d := d - 1;
    end loop;
  end if;

  last_week := period_rank(uid, week_start - 7, week_start - 1);

  return jsonb_build_object(
    'available', is_available,
    'total_seconds', mine,
    'community_seconds', case when is_available then
      (select coalesce(sum(l.total_seconds), 0) from listeners l)
      + coalesce((select a.seconds from community_archive a limit 1), 0)
      else 0 end,
    'ranked_listeners', case when is_available then all_ranked else 0 end,
    'rank', my_rank,
    'ahead_seconds', case when my_rank > 1 then
      (select min(l.total_seconds) from listeners l where l.total_seconds > mine) end,
    'behind_seconds', case when my_rank is not null then
      (select max(l.total_seconds) from listeners l
       where l.total_seconds < mine and l.total_seconds >= cfg.min_listener_seconds) end,
    'listening_days',
      (select count(distinct x.day) from listening_daily x where x.listener_id = uid and x.seconds > 0),
    'daily', coalesce(
      (select jsonb_agg(jsonb_build_object('day', x.day, 'show_id', x.show_id, 'seconds', x.seconds) order by x.day, x.show_id)
       from listening_daily x
       where x.listener_id = uid and x.day >= p_since),
      '[]'::jsonb
    ),
    'shows', coalesce(
      (select jsonb_agg(jsonb_build_object('show_id', s.show_id, 'seconds', s.seconds) order by s.seconds desc)
       from (
         select x.show_id, sum(x.seconds) as seconds
         from listening_daily x
         where x.listener_id = uid
         group by x.show_id
       ) s),
      '[]'::jsonb
    ),
    'periods', jsonb_build_object(
      'week', period_rank(uid, week_start, today, week_start - 7),
      'month', period_rank(uid, month_start, today, (month_start - interval '1 month')::date),
      'all', jsonb_build_object(
        'seconds', mine,
        'rank', case when all_ranked >= cfg.min_period_listeners then my_rank end,
        'open', is_available and all_ranked >= cfg.min_period_listeners,
        'ranked', case when all_ranked >= cfg.min_period_listeners and my_rank is not null then all_ranked end,
        'ahead_seconds', case when all_ranked >= cfg.min_period_listeners and my_rank > 1 then
          (select min(l.total_seconds) from listeners l where l.total_seconds > mine) end,
        'behind_seconds', case when all_ranked >= cfg.min_period_listeners and my_rank is not null then
          (select max(l.total_seconds) from listeners l
           where l.total_seconds < mine and l.total_seconds >= cfg.min_listener_seconds) end
      )
    ),
    'last_week', jsonb_build_object('seconds', last_week -> 'seconds', 'rank', last_week -> 'rank'),
    'streak_days', streak,
    'streak_through', streak_end,
    'first_day',
      (select min(x.day) from listening_daily x where x.listener_id = uid and x.seconds > 0),
    'best_streak', coalesce(
      (select max(r.len) from (
         select count(*) as len
         from (
           select g.day - (row_number() over (order by g.day))::int as run
           from (select distinct x.day from listening_daily x where x.listener_id = uid and x.seconds > 0) g
         ) n
         group by n.run
       ) r),
      0)
  );
end;
$$;

revoke all on function get_my_stats(date) from public, anon, authenticated;
grant execute on function get_my_stats(date) to authenticated;

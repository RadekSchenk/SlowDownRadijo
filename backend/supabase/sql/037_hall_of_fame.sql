-- Síň slávy (app 1.7, iOS, Mac and Android): Posluchač a Diskutující měsíce
-- a roku, odznaky v Profilu a u jména v chatu, oznámení v chatu, Rok
-- v žebříčku Statistik.
--
-- Who can win
--   * A Slowrider with an account (registered, not anonymous) and a chat
--     nickname, who has not switched off "Ukázat mě v Síni slávy"
--     (profiles.hall_of_fame_hidden). Others still count in the anonymous
--     leaderboard in Statistiky; they just can't be named.
--   * Posluchač: the most listening in the month/year (listening_daily, the
--     same seconds as the leaderboard), at least stats_config's
--     min_listener_seconds.
--   * Diskutující: the most chat messages in the month/year. Counted are
--     messages not deleted, by listeners and supporters (DJs and admins
--     don't compete), without emoji-only ones, at most 50 a day (Prague
--     day) per person. Someone muted or blocked when the month closes
--     can't win it.
--   * Ties: the one registered earlier wins (stable, nobody can game it).
--   * Top 3 of each are kept (Síň slávy shows the runners-up); badges are
--     for 1st place only.
--
-- When
--   * hof_run() runs from pg_cron every hour on the 1st and 2nd of the
--     month and closes the previous month once it is 7:00 in Prague
--     (Morning Coffee), weekends included. On 1 January it closes December
--     and the year in one announcement. Missed hours catch up.
--   * Batches of listening arrive late (background, network): 7 hours after
--     midnight is the grace period.
--
-- Chat counts are kept per month (hof_chat_monthly) when a month closes,
-- because chat messages are deleted after 90 days and the archive is not
-- linked to anyone. A year's Diskutující is the sum of its months, so it is
-- only announced for a year whose 12 months were all closed here (2026 has
-- not: it gets Posluchač roku only). hof_chat_monthly goes after 25 months.
--
-- Old apps (1.6 and older) see none of this: the announcement is not a chat
-- message but a row in hof_announcements, which only 1.7 reads.
--
-- Deleting the account deletes its awards (cascade). Hiding later keeps
-- the awards, but everyone else sees them without a name.
--
-- Run after 036_chat_edits. Safe to re-run.

alter table profiles
  add column if not exists hall_of_fame_hidden boolean not null default false;

create table if not exists hof_chat_monthly (
  month date not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  messages integer not null check (messages > 0),
  primary key (month, user_id)
);

create table if not exists hof_awards (
  kind text not null check (kind in ('listener_month', 'chat_month', 'listener_year', 'chat_year')),
  -- First day of the month, or 1 January for a year.
  period date not null,
  place smallint not null check (place between 1 and 3),
  user_id uuid not null references auth.users (id) on delete cascade,
  -- Seconds of listening, or messages.
  value bigint not null,
  primary key (kind, period, place)
);
create index if not exists hof_awards_user_idx on hof_awards (user_id);

-- One per closed month: the chat card. with_year on 1 January.
create table if not exists hof_announcements (
  period date primary key,
  with_year boolean not null default false,
  announced_at timestamptz not null default now()
);

alter table hof_chat_monthly enable row level security;
alter table hof_awards enable row level security;
alter table hof_announcements enable row level security;
revoke all on hof_chat_monthly, hof_awards, hof_announcements from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Helpers

create or replace function hof_eligible(p profiles)
returns boolean
language sql
immutable
as $$
  select p.registered_at is not null and p.nickname is not null and not p.hall_of_fame_hidden;
$$;

-- Capped chat counts per person for [p_from, p_to) in Prague days.
create or replace function hof_chat_counts(p_from timestamptz, p_to timestamptz)
returns table (user_id uuid, messages bigint)
language sql
stable
security definer
set search_path = public
as $$
  select d.user_id, sum(least(d.n, 50))::bigint
  from (
    select m.user_id, (m.created_at at time zone 'Europe/Prague')::date as day, count(*) as n
    from chat_messages m
    where m.created_at >= p_from and m.created_at < p_to
      and m.deleted_at is null
      and m.user_id is not null
      and m.author_role in ('listener', 'supporter')
      and not chat_is_emoji(m.body)
    group by 1, 2
  ) d
  group by d.user_id;
$$;

create or replace function hof_muted(uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from chat_mutes x where x.user_id = uid and (x.until is null or x.until > now()));
$$;

-- ---------------------------------------------------------------------------
-- Closing a month (and on January, the year)

create or replace function hof_close_month(p_month date, p_announce boolean default true)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  m date := date_trunc('month', p_month)::date;
  m_end date := (date_trunc('month', p_month) + interval '1 month')::date;
  from_ts timestamptz := (m::timestamp at time zone 'Europe/Prague');
  to_ts timestamptz := (m_end::timestamp at time zone 'Europe/Prague');
  min_secs integer := (select c.min_listener_seconds from stats_config c limit 1);
  closes_year boolean := extract(month from m) = 12;
  y date := date_trunc('year', p_month)::date;
begin
  if exists (select 1 from hof_announcements a where a.period = m) then
    return;
  end if;

  delete from hof_chat_monthly where month = m;
  insert into hof_chat_monthly (month, user_id, messages)
  select m, c.user_id, c.messages from hof_chat_counts(from_ts, to_ts) c where c.messages > 0;

  delete from hof_awards where period = m and kind in ('listener_month', 'chat_month');

  insert into hof_awards (kind, period, place, user_id, value)
  select 'listener_month', m, row_number() over (order by t.seconds desc, p.registered_at, p.id), t.listener_id, t.seconds
  from (
    select d.listener_id, sum(d.seconds) as seconds
    from listening_daily d
    where d.day >= m and d.day < m_end
    group by d.listener_id
  ) t
  join profiles p on p.id = t.listener_id
  where hof_eligible(p) and t.seconds >= coalesce(min_secs, 60)
  order by t.seconds desc, p.registered_at, p.id
  limit 3;

  insert into hof_awards (kind, period, place, user_id, value)
  select 'chat_month', m, row_number() over (order by c.messages desc, p.registered_at, p.id), c.user_id, c.messages
  from hof_chat_monthly c
  join profiles p on p.id = c.user_id
  where c.month = m and hof_eligible(p) and not hof_muted(c.user_id)
  order by c.messages desc, p.registered_at, p.id
  limit 3;

  if closes_year then
    delete from hof_awards where period = y and kind in ('listener_year', 'chat_year');

    insert into hof_awards (kind, period, place, user_id, value)
    select 'listener_year', y, row_number() over (order by t.seconds desc, p.registered_at, p.id), t.listener_id, t.seconds
    from (
      select d.listener_id, sum(d.seconds) as seconds
      from listening_daily d
      where d.day >= y and d.day < m_end
      group by d.listener_id
    ) t
    join profiles p on p.id = t.listener_id
    where hof_eligible(p) and t.seconds >= coalesce(min_secs, 60)
    order by t.seconds desc, p.registered_at, p.id
    limit 3;

    -- Only with all 12 months counted here.
    if (select count(distinct c.month) from hof_chat_monthly c where c.month >= y and c.month < m_end) = 12 then
      insert into hof_awards (kind, period, place, user_id, value)
      select 'chat_year', y, row_number() over (order by s.messages desc, p.registered_at, p.id), s.user_id, s.messages
      from (
        select c.user_id, sum(c.messages) as messages
        from hof_chat_monthly c
        where c.month >= y and c.month < m_end
        group by c.user_id
      ) s
      join profiles p on p.id = s.user_id
      where hof_eligible(p) and not hof_muted(s.user_id)
      order by s.messages desc, p.registered_at, p.id
      limit 3;
    end if;
  end if;

  if p_announce then
    insert into hof_announcements (period, with_year) values (m, closes_year)
    on conflict (period) do nothing;
  end if;
end;
$$;

-- pg_cron, hourly on the 1st and 2nd: closes last month from 7:00 Prague.
create or replace function hof_run()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  local timestamp := now() at time zone 'Europe/Prague';
  last_month date := (date_trunc('month', local) - interval '1 month')::date;
begin
  if extract(day from local) = 1 and extract(hour from local) < 7 then
    return;
  end if;
  perform hof_close_month(last_month);
  delete from hof_chat_monthly where month < (date_trunc('month', local) - interval '25 months')::date;
end;
$$;

revoke all on function hof_eligible(profiles) from public, anon, authenticated;
revoke all on function hof_chat_counts(timestamptz, timestamptz) from public, anon, authenticated;
revoke all on function hof_muted(uuid) from public, anon, authenticated;
revoke all on function hof_close_month(date, boolean) from public, anon, authenticated;
revoke all on function hof_run() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Reading (apps)

-- A name for others: null when the winner hid themselves since.
create or replace function hof_award_json(a hof_awards)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'kind', a.kind,
    'period', a.period,
    'place', a.place,
    'user_id', case when p.hall_of_fame_hidden then null else a.user_id end,
    'name', case when p.hall_of_fame_hidden then null else p.nickname end,
    'value', a.value
  )
  from profiles p where p.id = a.user_id;
$$;
revoke all on function hof_award_json(hof_awards) from public, anon, authenticated;

-- Síň slávy: every award, newest first. The apps group them by period.
create or replace function get_hall_of_fame()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'awards', coalesce(
      (select jsonb_agg(hof_award_json(a) order by a.period desc, a.kind, a.place) from hof_awards a),
      '[]'::jsonb),
    'announced', coalesce(
      (select jsonb_agg(jsonb_build_object('period', n.period, 'with_year', n.with_year, 'announced_at', n.announced_at)
                        order by n.period desc)
       from hof_announcements n),
      '[]'::jsonb)
  );
$$;

-- The chat cards: announcements of the last 45 days with their winners.
create or replace function hof_recent_announcements()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'period', n.period,
      'with_year', n.with_year,
      'announced_at', n.announced_at,
      'winners', coalesce((
        select jsonb_agg(hof_award_json(a) order by a.kind)
        from hof_awards a
        where a.place = 1
          and ((a.period = n.period and a.kind in ('listener_month', 'chat_month'))
            or (n.with_year and a.period = date_trunc('year', n.period)::date and a.kind in ('listener_year', 'chat_year')))
      ), '[]'::jsonb)
    ) order by n.announced_at), '[]'::jsonb)
  from hof_announcements n
  where n.announced_at > now() - interval '45 days';
$$;

-- Badges next to names in the chat: the titles held now (the last closed
-- month, the last closed year), without hidden winners.
create or replace function hof_current_badges()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  with last_month as (
    select max(period) as period from hof_announcements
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

-- Tapping a badge in the chat: that Slowrider's wins (1st places), or null
-- when they hide themselves.
create or replace function hof_user_card(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select case when p.id is null or p.hall_of_fame_hidden then null else jsonb_build_object(
    'user_id', p.id,
    'name', p.nickname,
    'wins', coalesce((
      select jsonb_agg(jsonb_build_object('kind', a.kind, 'period', a.period, 'value', a.value) order by a.period desc, a.kind)
      from hof_awards a where a.user_id = p.id and a.place = 1
    ), '[]'::jsonb)
  ) end
  from (select 1) one
  left join profiles p on p.id = p_user;
$$;

-- One race as JSON: { value, rank, leader, ahead } for `uid`, from rows
-- (user_id, value) of those who can win plus the caller. The caller's rank
-- counts only the others; null when the caller has nothing yet.
create or replace function hof_race_json(uid uuid, p_rows jsonb)
returns jsonb
language sql
immutable
as $$
  with r as (
    select (e ->> 'user_id')::uuid as user_id, (e ->> 'value')::bigint as value
    from jsonb_array_elements(p_rows) e
  ), mine as (
    select value from r where user_id = uid
  )
  select case when (select value from mine) is null then null else jsonb_build_object(
    'value', (select value from mine),
    'rank', 1 + (select count(*) from r where r.user_id <> uid and r.value > (select value from mine)),
    'leader', (select max(r.value) from r where r.user_id <> uid),
    'ahead', (select min(r.value) from r where r.user_id <> uid and r.value > (select value from mine))
  ) end;
$$;

create or replace function hof_listening_race(uid uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select hof_race_json(uid, coalesce(jsonb_agg(jsonb_build_object('user_id', t.listener_id, 'value', t.seconds)), '[]'::jsonb))
  from (
    select d.listener_id, sum(d.seconds) as seconds
    from listening_daily d
    join profiles q on q.id = d.listener_id
    where d.day >= p_from and d.day <= p_to
      and (hof_eligible(q) or q.id = uid)
    group by d.listener_id
  ) t
  where t.listener_id = uid
     or t.seconds >= coalesce((select c.min_listener_seconds from stats_config c limit 1), 60);
$$;

-- This month live; with p_year also the closed months of this year.
create or replace function hof_chat_race(uid uuid, p_month date, p_year boolean)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select hof_race_json(uid, coalesce(jsonb_agg(jsonb_build_object('user_id', t.user_id, 'value', t.messages)), '[]'::jsonb))
  from (
    select s.user_id, sum(s.messages) as messages
    from (
      select c.user_id, c.messages
      from hof_chat_counts((p_month::timestamp at time zone 'Europe/Prague'), now()) c
      union all
      select c.user_id, c.messages::bigint
      from hof_chat_monthly c
      where p_year and c.month >= date_trunc('year', p_month)::date and c.month < p_month
    ) s
    join profiles q on q.id = s.user_id
    where (hof_eligible(q) and not hof_muted(q.id)) or q.id = uid
    group by s.user_id
  ) t;
$$;

-- The caller: their awards (also places 2–3), whether they can win, and the
-- race for this month's and this year's titles among those who can.
create or replace function get_my_hall_of_fame()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  p profiles;
  local timestamp := now() at time zone 'Europe/Prague';
  m date := date_trunc('month', local)::date;
  y date := date_trunc('year', local)::date;
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  select * into p from profiles where id = uid;
  return jsonb_build_object(
    'hidden', coalesce(p.hall_of_fame_hidden, false),
    'eligible', p.id is not null and hof_eligible(p),
    'awards', coalesce((
      select jsonb_agg(jsonb_build_object('kind', a.kind, 'period', a.period, 'place', a.place, 'value', a.value)
                       order by a.period desc, a.kind)
      from hof_awards a where a.user_id = uid), '[]'::jsonb),
    'race', jsonb_build_object(
      'month', m,
      'year', y,
      'listening_month', hof_listening_race(uid, m, local::date),
      'listening_year', hof_listening_race(uid, y, local::date),
      'chat_month', hof_chat_race(uid, m, false),
      'chat_year', hof_chat_race(uid, m, true)
    )
  );
end;
$$;

create or replace function set_hall_of_fame_hidden(p_hidden boolean)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  insert into profiles (id, hall_of_fame_hidden) values (uid, p_hidden)
  on conflict (id) do update set hall_of_fame_hidden = excluded.hall_of_fame_hidden;
  return jsonb_build_object('hidden', p_hidden);
end;
$$;

revoke all on function get_hall_of_fame() from public;
revoke all on function hof_recent_announcements() from public;
revoke all on function hof_current_badges() from public;
revoke all on function hof_user_card(uuid) from public;
revoke all on function get_my_hall_of_fame() from public, anon;
revoke all on function hof_race_json(uuid, jsonb) from public, anon, authenticated;
revoke all on function hof_listening_race(uuid, date, date) from public, anon, authenticated;
revoke all on function hof_chat_race(uuid, date, boolean) from public, anon, authenticated;
revoke all on function set_hall_of_fame_hidden(boolean) from public, anon;
grant execute on function get_hall_of_fame() to anon, authenticated;
grant execute on function hof_recent_announcements() to anon, authenticated;
grant execute on function hof_current_badges() to anon, authenticated;
grant execute on function hof_user_card(uuid) to anon, authenticated;
grant execute on function get_my_hall_of_fame() to authenticated;
grant execute on function set_hall_of_fame_hidden(boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- Statistiky: "Rok" in the leaderboard. get_my_stats as in 033, with
-- periods.year (this calendar year, previous = last year). Older apps
-- ignore it.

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
  year_start date := date_trunc('year', (now() at time zone 'Europe/Prague'))::date;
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
      'year', period_rank(uid, year_start, today, (year_start - interval '1 year')::date),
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

-- ---------------------------------------------------------------------------
-- Schedule (cron.schedule with an existing name replaces that job). UTC:
-- hourly on the 1st and 2nd; hof_run waits for 7:00 Prague itself.
do $$
begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.schedule('hall-of-fame', '0 * 1,2 * *', 'select public.hof_run()');
  end if;
end;
$$;

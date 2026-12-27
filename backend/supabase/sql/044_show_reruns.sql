-- Reruns (1.8): which of the week's slots repeat which, so that a change needs
-- no new version of the apps. They ask show_rerun_rules() with the programme
-- (at most every 15 minutes), keep the answer, and without one use the
-- reruns.json they were shipped with.
--
-- To change it: Supabase, Table Editor, show_reruns. One row is one rerun:
-- "the episode first on at premiere_day premiere_time is repeated at
-- rerun_day rerun_time". A show without a row has no label. Keep
-- SlowDownRadijo/Resources/reruns.json the same for the next version.
--
-- Run once in the SQL Editor. Safe to run again: it doesn't touch the rows
-- once there are any.

create table if not exists show_reruns (
  -- The show as the app knows it (schedule.json).
  show_id text not null check (show_id ~ '^[a-z0-9-]{1,120}$'),
  -- The station's own (Prague) time.
  premiere_day text not null check (premiere_day in ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun')),
  premiere_time text not null check (premiere_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  rerun_day text not null check (rerun_day in ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun')),
  rerun_time text not null check (rerun_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  -- A slot repeats one episode.
  primary key (show_id, rerun_day, rerun_time),
  check ((premiere_day, premiere_time) <> (rerun_day, rerun_time))
);

alter table show_reruns enable row level security;
revoke all on show_reruns from anon, authenticated;
grant select on show_reruns to anon, authenticated;
drop policy if exists "Allow public read" on show_reruns;
create policy "Allow public read" on show_reruns for select using (true);

-- The rows in the shape of reruns.json (weekday: Sunday-first 1...7).
create or replace function show_rerun_rules()
returns jsonb
language sql stable set search_path = public, pg_temp
as $$
  with days as (select array['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'] as d),
  rules as (
    select show_id, array_position(d, premiere_day) as day, premiere_time,
      jsonb_agg(jsonb_build_object('weekday', array_position(d, rerun_day), 'start', rerun_time)
        order by array_position(d, rerun_day), rerun_time) as reruns
    from show_reruns, days
    group by show_id, d, premiere_day, premiere_time
  )
  select jsonb_build_object('rules', coalesce(jsonb_agg(jsonb_build_object(
    'show', show_id, 'premiere', jsonb_build_object('weekday', day, 'start', premiere_time), 'reruns', reruns
  ) order by show_id, day, premiere_time), '[]'::jsonb))
  from rules
$$;
revoke all on function show_rerun_rules() from public;
grant execute on function show_rerun_rules() to anon, authenticated;

-- What reruns.json has in 1.8.
insert into show_reruns (show_id, premiere_day, premiere_time, rerun_day, rerun_time)
select * from (values
  ('africa-incorporated-s-chuck-diesal', 'mon', '15:00', 'tue', '06:00'),
  ('africa-incorporated-s-chuck-diesal', 'mon', '15:00', 'sat', '10:00'),
  ('africa-incorporated-s-chuck-diesal', 'thu', '15:00', 'fri', '06:00'),
  ('africa-incorporated-s-chuck-diesal', 'thu', '15:00', 'sun', '10:00'),
  ('bass-time', 'tue', '14:00', 'sat', '11:00'),
  ('bonus-beats-s-dj-larose', 'mon', '17:00', 'thu', '05:00'),
  ('britsky-state-of-mind', 'tue', '12:00', 'wed', '06:00'),
  ('britsky-state-of-mind', 'tue', '12:00', 'sat', '08:00'),
  ('groove-lab-s-don-hoblinon', 'thu', '17:00', 'sun', '08:00'),
  ('like-it-slow-s-dj-aphect', 'thu', '20:00', 'sat', '20:00'),
  ('mixtape-medley-s-dj-poem', 'wed', '14:00', 'thu', '06:00'),
  ('mixtape-medley-s-dj-poem', 'wed', '14:00', 'sat', '09:00'),
  ('show-podle-majkla', 'mon', '13:00', 'mon', '16:00'),
  ('show-podle-majkla', 'tue', '13:00', 'tue', '16:00'),
  ('show-podle-majkla', 'wed', '13:00', 'wed', '16:00'),
  ('show-podle-majkla', 'thu', '13:00', 'thu', '16:00'),
  ('show-podle-majkla', 'fri', '13:00', 'fri', '16:00'),
  ('weekend-aftertaste-s-cube-positive', 'sun', '20:00', 'mon', '22:00')
) as seed
where not exists (select 1 from show_reruns);

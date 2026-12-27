-- How many people listen in the apps right now (app 1.8). Only admins and
-- the superadmin may ask: the card at the top of Statistiky and the number
-- on the home page.
--
-- Since 1.8 an app that plays says so when it starts, every minute, and when
-- it stops (`listening_ping`). Only "plays now" is kept, one row per
-- listener: it goes away when they stop, and rows nobody renews (no signal,
-- the app killed) stop counting after 2.5 minutes and are deleted after an
-- hour. With "Statistiky poslechu" off the app sends nothing.
--
-- Versions before 1.8 only upload listening time, every 5 minutes: they count
-- for 6 minutes after an upload, so someone who stopped stays in for a while.
--
-- Run after 039. Safe to re-run.

create table if not exists live_listening (
  listener_id uuid primary key references listeners (id) on delete cascade,
  -- One launch of the app: when another device of the same account takes
  -- over, the first one's "stopped" must not remove the second one's row.
  session uuid not null,
  platform text not null check (platform in ('ios', 'android', 'mac')),
  at timestamptz not null default now()
);
alter table live_listening enable row level security;
revoke all on live_listening from public, anon, authenticated;

create or replace function listening_ping(p_session uuid, p_playing boolean, p_platform text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  if p_session is null or p_playing is null or coalesce(p_platform, '') not in ('ios', 'android', 'mac') then
    raise exception 'bad request' using errcode = '22023';
  end if;

  if p_playing then
    -- A listener exists from the first upload (a minute of listening).
    insert into live_listening as l (listener_id, session, platform)
    select id, p_session, p_platform from listeners where id = uid
    on conflict (listener_id) do update
      set session = excluded.session, platform = excluded.platform, at = now();
  else
    delete from live_listening where listener_id = uid and session = p_session;
  end if;

  delete from live_listening where at < now() - interval '1 hour';
end;
$$;
revoke all on function listening_ping(uuid, boolean, text) from public, anon;
grant execute on function listening_ping(uuid, boolean, text) to authenticated;

create or replace function live_listeners()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp
as $$
begin
  if not exists (select 1 from profiles where id = auth.uid() and (is_admin or is_superadmin)) then
    raise exception 'not_admin' using errcode = '42501';
  end if;

  return (
    with now_playing as (
      select listener_id, platform from live_listening where at > now() - interval '150 seconds'
      union all
      select l.id,
             case when l.app_version ilike '%android%' then 'android'
                  when l.app_version ilike '%mac' then 'mac'
                  else 'ios' end
      from listeners l
      where l.last_seen_at > now() - interval '6 minutes'
        and coalesce((regexp_match(l.app_version, '^(\d+)\.(\d+)'))::int[] < array[1, 8], true)
        and not exists (
          select 1 from live_listening p
          where p.listener_id = l.id and p.at > now() - interval '150 seconds')
    ),
    -- The whole station, web and other players too (016), read every 5 minutes.
    station as (
      select at, sum(listeners)::int as listeners from playcz_streams
      where at = (select max(at) from playcz_streams) and at > now() - interval '1 hour'
      group by at
    )
    select jsonb_build_object(
      'total', count(*),
      'ios', count(*) filter (where platform = 'ios'),
      'android', count(*) filter (where platform = 'android'),
      'mac', count(*) filter (where platform = 'mac'),
      'station', (select listeners from station),
      'station_at', (select at from station))
    from now_playing
  );
end;
$$;
revoke all on function live_listeners() from public, anon;
grant execute on function live_listeners() to authenticated;

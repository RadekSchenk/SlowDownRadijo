-- Everyone listening in the apps now, stats on or off (app 1.8). The app
-- sends only "plays" / "stopped" with a random number made at each launch:
-- no account, no listener id, no IP kept. A row lives while the app renews
-- it every minute and is deleted 10 minutes after the last one. Counted by
-- live_listeners() for admins only.
--
-- Replaces listening_ping (040) in the apps; 040 stays for the 1.8 test
-- builds that still call it (116-119, TestFlight up to 2612212303) and can
-- go once nobody runs them.
--
-- Run after 040. Safe to re-run.

create table if not exists live_sessions (
  session uuid primary key,
  platform text not null check (platform in ('ios', 'android', 'mac')),
  at timestamptz not null default now()
);
alter table live_sessions enable row level security;
revoke all on live_sessions from public, anon, authenticated;

create or replace function live_ping(p_session uuid, p_playing boolean, p_platform text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if p_session is null or p_playing is null or coalesce(p_platform, '') not in ('ios', 'android', 'mac') then
    raise exception 'bad request' using errcode = '22023';
  end if;
  delete from live_sessions where at < now() - interval '10 minutes';
  if p_playing then
    -- Anyone may call it: a flood can't grow the table without bound.
    if (select count(*) from live_sessions) >= 20000
       and not exists (select 1 from live_sessions where session = p_session) then
      return;
    end if;
    insert into live_sessions (session, platform) values (p_session, p_platform)
    on conflict (session) do update set platform = excluded.platform, at = now();
  else
    delete from live_sessions where session = p_session;
  end if;
end;
$$;
revoke all on function live_ping(uuid, boolean, text) from public;
grant execute on function live_ping(uuid, boolean, text) to anon, authenticated;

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
      -- 1.8 and later: every app that plays.
      select platform from live_sessions where at > now() - interval '150 seconds'
      union all
      -- The 1.8 test builds before live_ping.
      select platform from live_listening where at > now() - interval '150 seconds'
      union all
      -- Before 1.8: only with stats on, for 6 minutes after an upload.
      select case when l.app_version ilike '%android%' then 'android'
                  when l.app_version ilike '%mac' then 'mac'
                  else 'ios' end
      from listeners l
      where l.last_seen_at > now() - interval '6 minutes'
        and coalesce((regexp_match(l.app_version, '^(\d+)\.(\d+)'))::int[] < array[1, 8], true)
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

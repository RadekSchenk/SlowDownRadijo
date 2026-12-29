-- The whole station's listeners while the broadcast moves from play.cz to
-- the station's own Icecast (stream.slowdownradijo.cz): both servers are
-- counted and added up, because versions of the apps up to 1.8 stay on
-- play.cz. Replaces collect_playcz() from 016; the tables keep their names
-- and shape, so live_listeners(), the web dashboard and PostHog's graphs
-- need no change:
--   playcz_streams    one row per stream; the own server's are "own-slowdown.mp3" / ".aac"
--   playcz_listeners  every 5 minutes, both servers together
--   playcz_daily      from the first day of the own server on, the highest and
--                     lowest of those points (play.cz's own daily numbers are
--                     exactly that for its server)
--
-- The own server has no history to ask for: its /status-json.xsl says only
-- how many listen now. A point it missed takes its last count from the 15
-- minutes before. When play.cz is switched off, the own server's points go on
-- alone, 45 minutes late (play.cz's points come up to 20 minutes late, and
-- PostHog reads each point only once, so it must be whole when it appears).
--
-- Totals only, nothing about any listener. Run after 016. Safe to re-run.

create table if not exists own_stream_listeners (
  at timestamptz primary key,
  listeners integer not null
);
alter table own_stream_listeners enable row level security;
revoke all on own_stream_listeners from public, anon, authenticated;

-- Which server a request went to.
alter table playcz_requests add column if not exists source text not null default 'playcz';

create or replace function collect_playcz()
returns void
language plpgsql
security definer
set search_path = public, net
as $$
declare
  pending record;
  body jsonb;
  own_since date;
  today date := (now() at time zone 'Europe/Prague')::date;
begin
  for pending in
    select r.id, r.requested_at, r.source, resp.content
    from playcz_requests r
    join net._http_response resp on resp.id = r.id
    where resp.status_code = 200
    -- The own server first: play.cz's points add its count.
    order by r.source = 'playcz', r.requested_at
  loop
    begin
      if pending.source = 'own' then
        body := pending.content::jsonb -> 'icestats';
        if body is null then raise exception 'not a status page'; end if;
        body := body -> 'source';
        -- One stream is an object, several are a list, none is missing.
        body := case jsonb_typeof(body) when 'array' then body when 'object' then jsonb_build_array(body) else '[]'::jsonb end;

        insert into playcz_streams (at, stream, listeners)
        select date_trunc('minute', pending.requested_at),
               'own-' || regexp_replace(s ->> 'listenurl', '^.*/', ''),
               sum((s ->> 'listeners')::int)
        from jsonb_array_elements(body) s
        where s ->> 'listenurl' ~ '/slowdown[^/]*\.(mp3|aac)$'
        group by 1, 2
        on conflict (at, stream) do update set listeners = excluded.listeners;

        insert into own_stream_listeners (at, listeners)
        select date_bin('5 minutes', pending.requested_at, 'epoch'), coalesce(sum((s ->> 'listeners')::int), 0)
        from jsonb_array_elements(body) s
        where s ->> 'listenurl' ~ '/slowdown[^/]*\.(mp3|aac)$'
        on conflict (at) do update set listeners = excluded.listeners;
      else
        body := pending.content::jsonb -> 'data';

        insert into playcz_listeners (at, listeners)
        select p.at, p.listeners + coalesce((
            select o.listeners from own_stream_listeners o
            where o.at <= p.at and o.at > p.at - interval '15 minutes'
            order by o.at desc limit 1), 0)
        from (
          select (e ->> 'date_time')::timestamp at time zone 'Europe/Prague' as at, (e ->> 'listeners')::int as listeners
          from jsonb_array_elements(coalesce(nullif(body -> 'd24h', 'null'::jsonb), '[]')) e
        ) p
        on conflict (at) do update set listeners = excluded.listeners;

        insert into playcz_streams (at, stream, listeners)
        select date_trunc('minute', pending.requested_at),
               -- "http://icecast5.play.cz/slowdown.aac" -> "slowdown.aac"
               regexp_replace(s ->> 'pubpoint', '^.*/', ''),
               (s ->> 'listeners')::int
        from jsonb_array_elements(coalesce(nullif(body -> 'now', 'null'::jsonb), '[]')) s
        on conflict (at, stream) do update set listeners = excluded.listeners;

        -- Only the days before the own server; the later ones are below.
        insert into playcz_daily (day, listeners_max, listeners_min)
        select d.day, d.listeners_max, d.listeners_min
        from (
          select (e ->> 'date')::date as day, (e ->> 'listeners_max')::int as listeners_max, (e ->> 'listeners_min')::int as listeners_min
          from jsonb_array_elements(coalesce(nullif(body -> 'daily', 'null'::jsonb), '[]')) e
        ) d
        where d.day < coalesce((select (min(o.at) at time zone 'Europe/Prague')::date from own_stream_listeners o), 'infinity')
        on conflict (day) do update
          set listeners_max = excluded.listeners_max,
              listeners_min = excluded.listeners_min;
      end if;
    exception when others then
      -- A malformed answer is skipped; the next one covers the same 24 h.
      null;
    end;
    delete from playcz_requests where id = pending.id;
  end loop;

  -- play.cz silent or switched off: the own server's points alone. If it
  -- comes back, its answer covers 24 hours and corrects them.
  insert into playcz_listeners (at, listeners)
  select o.at, o.listeners from own_stream_listeners o
  where o.at between now() - interval '1 day' and now() - interval '45 minutes'
  on conflict (at) do nothing;

  -- Finished days since the own server, the last three again: their points
  -- come late.
  select (min(at) at time zone 'Europe/Prague')::date into own_since from own_stream_listeners;
  insert into playcz_daily (day, listeners_max, listeners_min)
  select (l.at at time zone 'Europe/Prague')::date, max(l.listeners), min(l.listeners)
  from playcz_listeners l
  where l.at >= greatest(own_since, today - 3)::timestamp at time zone 'Europe/Prague'
    and l.at < today::timestamp at time zone 'Europe/Prague'
    and own_since is not null
  group by 1
  on conflict (day) do update
    set listeners_max = excluded.listeners_max,
        listeners_min = excluded.listeners_min;

  -- Answers that never came (pg_net keeps responses for a few hours).
  delete from playcz_requests where requested_at < now() - interval '1 hour';

  insert into playcz_requests (id, source) values
    (net.http_get('https://api.play.cz/json/getListeners/radio-slowdown'), 'playcz'),
    (net.http_get('https://stream.slowdownradijo.cz/status-json.xsl'), 'own');
end;
$$;

revoke all on function collect_playcz() from public, anon, authenticated;

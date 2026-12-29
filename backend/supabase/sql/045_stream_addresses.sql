-- Where the live streams are (app 1.8.1), so that moving the broadcast needs
-- no new version of the apps. They ask stream_addresses() at most every 15
-- minutes, keep the answer, and without one use the addresses they were
-- shipped with (StreamAddresses.swift / .kt).
--
-- To change it: Supabase, Table Editor, stream_addresses. Try the new address
-- in a browser first. A radio that is playing keeps its address until the
-- next start. Versions up to 1.8 don't ask: they stay on play.cz.
--
-- Run once in the SQL Editor. Safe to run again: it doesn't touch the rows
-- that are there.

create table if not exists stream_addresses (
  format text primary key check (format in ('mp3', 'aac')),
  url text not null check (url ~ '^https://[a-z0-9.-]+(:[0-9]+)?/[^[:space:]]+$')
);

alter table stream_addresses enable row level security;
revoke all on stream_addresses from anon, authenticated;
grant select on stream_addresses to anon, authenticated;
drop policy if exists "Allow public read" on stream_addresses;
create policy "Allow public read" on stream_addresses for select using (true);

-- {"mp3": "https://...", "aac": "https://..."}
create or replace function stream_addresses()
returns jsonb
language sql stable set search_path = public, pg_temp
as $$
  select coalesce(jsonb_object_agg(s.format, s.url), '{}'::jsonb) from stream_addresses s
$$;
revoke all on function stream_addresses() from public;
grant execute on function stream_addresses() to anon, authenticated;

insert into stream_addresses (format, url) values
  ('mp3', 'https://stream.slowdownradijo.cz/slowdown.mp3'),
  ('aac', 'https://stream.slowdownradijo.cz/slowdown.aac')
on conflict (format) do nothing;

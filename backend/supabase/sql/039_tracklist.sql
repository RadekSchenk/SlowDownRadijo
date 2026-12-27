-- Tracklists (1.8): the songs recognised from the broadcast's own sound by
-- the Mac listener (tools/tracklist), kept with the show and the broadcast
-- they were played in. Separate from played_tracks, which holds what the
-- station's stream metadata says.
--
-- Run once in the SQL Editor. Safe to run again.

create table if not exists recognized_tracks (
  id uuid primary key default gen_random_uuid(),
  -- The show as the app knows it (schedule.json, or a special's web slug).
  show_id text not null check (show_id ~ '^[a-z0-9-]{1,120}$'),
  show_name text not null check (char_length(show_name) between 1 and 200),
  -- The broadcast: when that show started and ended that day.
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  artist text not null check (char_length(artist) between 1 and 300),
  title text not null check (char_length(title) between 1 and 300),
  isrc text,
  artwork_url text check (artwork_url like 'https://%'),
  -- Apple asks for this link wherever a song from ShazamKit is shown.
  apple_music_url text check (apple_music_url like 'https://%'),
  -- First and last time it was heard in this play.
  played_at timestamptz not null,
  last_heard_at timestamptz not null,
  matches int not null check (matches >= 2),
  unique (played_at, artist, title)
);

create index if not exists recognized_tracks_show_idx on recognized_tracks (show_id, starts_at desc, played_at);
create index if not exists recognized_tracks_starts_idx on recognized_tracks (starts_at, played_at);

alter table recognized_tracks enable row level security;
revoke all on recognized_tracks from anon, authenticated;
grant select on recognized_tracks to anon, authenticated;
drop policy if exists "Allow public read" on recognized_tracks;
create policy "Allow public read" on recognized_tracks for select using (true);

-- A show's broadcasts with how many songs each has, for the date picker.
create or replace view tracklist_broadcasts with (security_invoker = true) as
  select show_id, starts_at, max(ends_at) as ends_at, count(*)::int as songs
  from recognized_tracks
  group by show_id, starts_at;
revoke all on tracklist_broadcasts from anon, authenticated;
grant select on tracklist_broadcasts to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Writing: only a listener with a key. The key itself is only on the Mac;
-- here is its SHA-256. No row, no writing.

create table if not exists tracklist_writers (
  key_hash text primary key check (key_hash ~ '^[0-9a-f]{64}$'),
  name text not null,
  created_at timestamptz not null default now()
);
alter table tracklist_writers enable row level security;
revoke all on tracklist_writers from anon, authenticated;

-- Saves plays; the same play again (it is still on air) moves its last_heard_at.
create or replace function record_recognized_tracks(p_key text, p_tracks jsonb)
returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
declare saved int;
begin
  if not exists (
    select 1 from tracklist_writers where key_hash = encode(sha256(convert_to(coalesce(p_key, ''), 'UTF8')), 'hex')
  ) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if jsonb_typeof(p_tracks) <> 'array' or jsonb_array_length(p_tracks) > 100 then
    raise exception 'bad request' using errcode = '22023';
  end if;
  insert into recognized_tracks as t
    (show_id, show_name, starts_at, ends_at, artist, title, isrc, artwork_url, apple_music_url, played_at, last_heard_at, matches)
  select show_id, show_name, starts_at, ends_at, artist, title, isrc, artwork_url, apple_music_url, played_at, last_heard_at, matches
  from jsonb_to_recordset(p_tracks) as r(
    show_id text, show_name text, starts_at timestamptz, ends_at timestamptz, artist text, title text, isrc text,
    artwork_url text, apple_music_url text, played_at timestamptz, last_heard_at timestamptz, matches int)
  on conflict (played_at, artist, title) do update set
    last_heard_at = greatest(t.last_heard_at, excluded.last_heard_at),
    matches = greatest(t.matches, excluded.matches),
    artwork_url = coalesce(excluded.artwork_url, t.artwork_url),
    apple_music_url = coalesce(excluded.apple_music_url, t.apple_music_url);
  get diagnostics saved = row_count;
  return saved;
end;
$$;
revoke all on function record_recognized_tracks(text, jsonb) from public, authenticated;
grant execute on function record_recognized_tracks(text, jsonb) to anon;

-- Saved songs (1.8): the songs a registered listener saved with the heart,
-- so they are on every device of the account. Without an account they stay
-- on the phone only and never come here.
--
-- One call does everything: the app sends what changed since the last time
-- and gets the whole list back. The later change of a song wins. Deleting
-- the account deletes the list.
--
-- Run once in the SQL Editor. Safe to run again.

create table if not exists saved_songs (
  user_id uuid not null references auth.users (id) on delete cascade,
  -- "artist|title" in lower case: the same song played twice is one song.
  song_key text not null check (char_length(song_key) between 3 and 601),
  artist text not null check (char_length(artist) between 1 and 300),
  title text not null check (char_length(title) between 1 and 300),
  artwork_url text check (artwork_url like 'https://%' and char_length(artwork_url) <= 1000),
  apple_music_url text check (apple_music_url like 'https://%' and char_length(apple_music_url) <= 1000),
  -- Where it was heard: "Beat Brunch · 25. 12."
  show_id text check (char_length(show_id) <= 120),
  show_name text check (char_length(show_name) <= 200),
  played_at timestamptz,
  saved_at timestamptz not null,
  primary key (user_id, song_key)
);

alter table saved_songs enable row level security;
-- Only through sync_saved_songs().
revoke all on saved_songs from public, anon, authenticated;

-- p_changes: [{"artist", "title", "saved": true|false, "at", "artwork_url",
-- "apple_music_url", "show_id", "show_name", "played_at"}], at most 500.
-- A change that makes no sense is left out rather than failing the call: the
-- app would send it again forever.
create or replace function sync_saved_songs(p_changes jsonb default '[]')
returns jsonb
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_change jsonb;
  v_artist text;
  v_title text;
  v_key text;
  v_at timestamptz;
  v_played timestamptz;
  v_count int;
begin
  if v_user is null or not exists (select 1 from auth.users where id = v_user and not coalesce(is_anonymous, false)) then
    raise exception 'not_registered' using errcode = '42501';
  end if;
  if jsonb_typeof(p_changes) is distinct from 'array' or jsonb_array_length(p_changes) > 500 then
    raise exception 'bad request' using errcode = '22023';
  end if;

  -- One device of the account at a time.
  perform pg_advisory_xact_lock(hashtextextended('saved_songs:' || v_user::text, 0));
  select count(*) into v_count from saved_songs where user_id = v_user;

  for v_change in select value from jsonb_array_elements(p_changes) loop
    v_artist := left(btrim(coalesce(v_change ->> 'artist', '')), 300);
    v_title := left(btrim(coalesce(v_change ->> 'title', '')), 300);
    continue when v_artist = '' or v_title = '';
    v_key := lower(v_artist || '|' || v_title);
    begin
      -- A phone with its clock ahead must not win forever.
      v_at := least(coalesce((v_change ->> 'at')::timestamptz, now()), now());
      v_played := (v_change ->> 'played_at')::timestamptz;
    exception when others then
      continue;
    end;

    if v_change -> 'saved' = 'false'::jsonb then
      delete from saved_songs where user_id = v_user and song_key = v_key and saved_at <= v_at;
      if found then v_count := v_count - 1; end if;
    elsif exists (select 1 from saved_songs where user_id = v_user and song_key = v_key) then
      -- Already there, from another device: keep where it was heard first.
      null;
    elsif v_count < 5000 then
      insert into saved_songs (user_id, song_key, artist, title, artwork_url, apple_music_url, show_id, show_name, played_at, saved_at)
      values (
        v_user, v_key, v_artist, v_title,
        case when v_change ->> 'artwork_url' like 'https://%' and char_length(v_change ->> 'artwork_url') <= 1000 then v_change ->> 'artwork_url' end,
        case when v_change ->> 'apple_music_url' like 'https://%' and char_length(v_change ->> 'apple_music_url') <= 1000 then v_change ->> 'apple_music_url' end,
        left(v_change ->> 'show_id', 120), left(v_change ->> 'show_name', 200), v_played, v_at
      );
      v_count := v_count + 1;
    end if;
  end loop;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'artist', artist, 'title', title, 'artwork_url', artwork_url, 'apple_music_url', apple_music_url,
      'show_id', show_id, 'show_name', show_name, 'played_at', played_at, 'saved_at', saved_at
    ) order by saved_at desc, song_key)
    from saved_songs where user_id = v_user
  ), '[]'::jsonb);
end;
$$;
revoke all on function sync_saved_songs(jsonb) from public, anon;
grant execute on function sync_saved_songs(jsonb) to authenticated;

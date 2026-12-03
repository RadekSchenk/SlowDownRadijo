-- Chat reactions (app 1.5): a quick emoji under a message, without writing
-- a reply.
--
-- One reaction per listener per message, from a fixed set of six (like a
-- tapback): picking the same emoji again takes it back, picking another
-- swaps it. The apps show the counts under the message ("🔥 3  ❤️ 1"), the
-- listener's own one highlighted; holding a chip lists who reacted.
--
-- Read by everyone (as messages are), written only through
-- toggle_chat_reaction: signed in with a chat name, not muted or blocked,
-- the message not deleted. Realtime sends inserts, updates and deletes
-- (replica identity full, so a delete carries the message and the emoji).
-- Reactions go with their message (90-day clean-up, deletion) and with
-- the account that made them.
--
-- Nothing changes for 1.4 and older: they don't read the table.
--
-- Run after 030_chat_replies. Safe to re-run.

create table if not exists chat_reactions (
  message_id bigint not null references chat_messages (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  emoji text not null check (emoji in ('❤️', '🔥', '😂', '👏', '😮', '🙏')),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id)
);

create index if not exists chat_reactions_user_idx on chat_reactions (user_id);

alter table chat_reactions replica identity full;
alter table chat_reactions enable row level security;

drop policy if exists chat_reactions_read on chat_reactions;
create policy chat_reactions_read on chat_reactions for select to anon, authenticated using (true);
revoke insert, update, delete, truncate on chat_reactions from anon, authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'chat_reactions') then
    alter publication supabase_realtime add table chat_reactions;
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Reacting

-- Returns the listener's reaction to the message afterwards: the emoji, or
-- null when it was taken back.
create or replace function toggle_chat_reaction(p_message_id bigint, p_emoji text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := chat_require_user();
  a record;
  m chat_mutes;
  target chat_messages;
  current_emoji text;
begin
  if p_emoji is null or p_emoji not in ('❤️', '🔥', '😂', '👏', '😮', '🙏') then
    perform chat_error('reaction_invalid');
  end if;

  select * into m from chat_mutes where user_id = uid and (until is null or until > now());
  if found then
    if m.until is null then
      perform chat_error('blocked');
    end if;
    perform chat_error('muted', m.until::text);
  end if;

  select * into a from chat_author(uid);
  if a.name is null then
    perform chat_error('nickname_required');
  end if;

  select * into target from chat_messages where id = p_message_id;
  if not found or target.deleted_at is not null or target.body is null then
    perform chat_error('reply_unavailable');
  end if;

  -- Generous, but stops a script flipping reactions in a loop.
  if (select count(*) from chat_reactions where user_id = uid and created_at > now() - interval '1 minute') >= 30 then
    perform chat_error('rate_limited');
  end if;

  select emoji into current_emoji from chat_reactions where message_id = p_message_id and user_id = uid;
  if current_emoji = p_emoji then
    delete from chat_reactions where message_id = p_message_id and user_id = uid;
    return null;
  end if;

  insert into chat_reactions (message_id, user_id, emoji)
  values (p_message_id, uid, p_emoji)
  on conflict (message_id, user_id) do update set emoji = excluded.emoji, created_at = now();
  return p_emoji;
end;
$$;

-- Who reacted to a message, for holding a chip: current chat names, newest
-- first. Hidden listeners are left out by the apps.
create or replace function chat_reaction_names(p_message_id bigint)
returns table (user_id uuid, name text, emoji text)
language sql
stable
security definer
set search_path = public
as $$
  select r.user_id, (select a.name from chat_author(r.user_id) a), r.emoji
  from chat_reactions r
  where r.message_id = p_message_id
  order by r.created_at desc
  limit 100
$$;

-- ---------------------------------------------------------------------------
-- Grants

do $$
begin
  revoke all on function toggle_chat_reaction(bigint, text) from public, anon, authenticated;
  grant execute on function toggle_chat_reaction(bigint, text) to authenticated;
  revoke all on function chat_reaction_names(bigint) from public, anon, authenticated;
  grant execute on function chat_reaction_names(bigint) to anon, authenticated;
end $$;

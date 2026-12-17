-- Editing a sent chat message (app 1.7, iOS, Mac and Android).
--
-- The author can change the text of their own message for 15 minutes
-- after sending it: a typo, a wrong song title. Later the conversation has
-- moved on (replies quote it, people reacted), so it stays as it was.
-- The apps then show "upraveno" next to the time.
--
--   * Only the author, signed in with a chat name, not muted or blocked,
--     the message not deleted by a moderator. Moderators edit nothing of
--     anyone else's: they delete.
--   * The same rules as sending: 1–500 characters, no links without an
--     account (023_chat_spam.sql), and a limit on how often.
--   * Replies' quotes follow the new text by themselves
--     (chat_sync_reply_quotes in 030 runs on any change of body).
--   * The previous text goes to chat_message_edits, readable by nobody
--     through the API: so a reported message can't be cleaned up after the
--     fact without the chat admins seeing what it said. It goes away with
--     the message row, i.e. after 90 days. Deleting the account leaves it,
--     as it leaves the message itself (without the name).
--
-- Errors: message_invalid, edit_unavailable (not yours, deleted, gone),
-- edit_expired (older than 15 minutes), links_need_account, muted, blocked,
-- nickname_required, rate_limited.
--
-- Nothing changes for 1.6 and older: they ignore edited_at and show the
-- new text when it arrives (Realtime sends the update as for a rename).
--
-- Run after 035_listening_devices. Safe to re-run.

alter table chat_messages
  add column if not exists edited_at timestamptz;

create table if not exists chat_message_edits (
  id bigint generated always as identity primary key,
  message_id bigint not null references chat_messages (id) on delete cascade,
  -- The text before this edit.
  body text not null,
  edited_at timestamptz not null default now()
);

create index if not exists chat_message_edits_message_idx on chat_message_edits (message_id);

alter table chat_message_edits enable row level security;
revoke all on chat_message_edits from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Editing

create or replace function edit_chat_message(p_message_id bigint, p_body text)
returns chat_messages
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := chat_require_user();
  new_body text := btrim(coalesce(p_body, ''));
  a record;
  m chat_mutes;
  target chat_messages;
  msg chat_messages;
begin
  if char_length(new_body) < 1 or char_length(new_body) > 500 then
    perform chat_error('message_invalid');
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

  select * into target from chat_messages where id = p_message_id for update;
  if not found or target.user_id is distinct from uid or target.deleted_at is not null or target.body is null then
    perform chat_error('edit_unavailable');
  end if;

  if target.created_at < now() - interval '15 minutes' then
    perform chat_error('edit_expired');
  end if;

  -- The same text: nothing to do, and no "upraveno".
  if target.body = new_body then
    return target;
  end if;

  if chat_is_anonymous()
     and new_body ~* '(https?://|www\.|\m[a-z0-9-]+\.(cz|sk|com|net|org|eu|io|me|ly|gg|tv|app|info|shop|store|xyz|ru|top|link|site|online|club)\M)' then
    perform chat_error('links_need_account');
  end if;

  if (select count(*) from chat_message_edits e join chat_messages c on c.id = e.message_id
      where c.user_id = uid and e.edited_at > now() - interval '1 minute') >= 10 then
    perform chat_error('rate_limited');
  end if;

  insert into chat_message_edits (message_id, body) values (target.id, target.body);

  update chat_messages
  set body = new_body, edited_at = now()
  where id = target.id
  returning * into msg;
  return msg;
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants

do $$
begin
  revoke all on function edit_chat_message(bigint, text) from public, anon, authenticated;
  grant execute on function edit_chat_message(bigint, text) to authenticated;
end $$;

-- More chat reactions (app 1.8): 👍 and everything behind the menu's "+",
-- the same 40 emoji as in the apps' picker (`ChatStyle.pickerEmoji`,
-- `CHAT_PICKER_EMOJI`). Still one reaction per listener per message, and
-- still a fixed set, so nobody can write text through a reaction.
--
-- 1.5 to 1.7 keep working: they send their six, which are all in the set,
-- and leave out the ones they don't know.
--
-- Run after 031_chat_reactions, before 1.8 goes out. Safe to re-run.

create or replace function chat_reaction_allowed(p_emoji text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(p_emoji in (
    '😀', '😂', '🥲', '😍', '😎', '🤩', '🥳', '😴',
    '🤔', '😮', '😢', '😡', '🙏', '👏', '🙌', '👋',
    '👍', '👎', '💪', '🤘', '✌️', '🫶', '❤️', '💜',
    '🔥', '✨', '🎵', '🎶', '🎧', '🎙️', '📻', '💿',
    '☕️', '🍺', '🍷', '🌙', '☀️', '🌧️', '🌊', '🌿'
  ), false)
$$;

alter table chat_reactions drop constraint if exists chat_reactions_emoji_check;
alter table chat_reactions add constraint chat_reactions_emoji_check check (chat_reaction_allowed(emoji));

-- As in 031, only the set is longer.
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
  if not chat_reaction_allowed(p_emoji) then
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

do $$
begin
  revoke all on function chat_reaction_allowed(text) from public, anon, authenticated;
  revoke all on function toggle_chat_reaction(bigint, text) from public, anon, authenticated;
  grant execute on function toggle_chat_reaction(bigint, text) to authenticated;
end $$;

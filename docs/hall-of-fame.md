# Síň slávy (1.7)

Posluchač a Diskutující měsíce a roku: badges in Profil and next to the name
in the chat, an announcement card in the chat, a "Rok" tab in the
Statistiky leaderboard and a story (video) the winner can save. Design:
the Claude canvas "Síň slávy a odznaky (1.7)". Backend:
`backend/supabase/sql/037_hall_of_fame.sql`.

## Rules (decided)

- **Who can win:** a Slowrider with an account (registered) and a chat
  nickname who has not switched off **Ukázat mě v Síni slávy** (Profil →
  Chat). Without a nickname you still count in the anonymous leaderboard,
  you just can't be named; Statistiky invites you to set one.
- **Posluchač:** most listening in the month / year (the leaderboard's
  seconds), at least `min_listener_seconds`.
- **Diskutující:** most chat messages: not deleted, not emoji-only, at most
  50 a day; DJs and admins don't compete; someone muted or blocked when the
  period closes can't win. A year's Diskutující needs all 12 months counted
  by the backend (so 2026 has Posluchač roku only).
- **Ties:** the one registered earlier.
- **When:** the 1st of the month at 7:00 Prague (Morning Coffee), weekends
  too. On 1 January the same card has the year and December.
- **The card in the chat is not pinned** and not a chat message (old apps
  don't see it): the apps merge it into the timeline by `announced_at`.
- **Leaderboard gap:** "Na 1. místo ti chybí …" only when you're within
  10 % of the leader's value, otherwise the gap to the next place up.
- **Badge next to the name in the chat:** while the title is held (month:
  until the next month is announced; year: until the next year). One badge:
  a year's beats a month's, listening (gold) beats chat (red). Tap: the
  badge sheet (everyone); for the winner themself with "Uložit story do
  Fotek".
- **Hidden later:** the awards stay, everyone else sees them without a name
  ("Skrytý Slowrider"); no badge in the chat. Deleting the account deletes
  the awards.
- **Story:** a short vertical video (1080 × 1920, ~6 s), saved to Photos /
  the gallery; no Instagram/Facebook integration. Offered from the
  congratulation sheet (first open after winning), the badge detail in
  Profil, the chat card and the chat badge sheet (winner only).

## Functions

All return JSON. Periods are dates: the first day of the month, or 1 January
for a year. `kind` is `listener_month`, `chat_month`, `listener_year`,
`chat_year`. Listening `value` is seconds, chat `value` is messages.

| Function | Who | Returns |
|---|---|---|
| `get_hall_of_fame()` | anyone | `{awards: [{kind, period, place 1–3, user_id?, name?, value}], announced: [{period, with_year, announced_at}]}`, newest first. `name`/`user_id` null = hidden. |
| `hof_recent_announcements()` | anyone | Chat cards of the last 45 days: `[{period, with_year, announced_at, winners: [award, place 1]}]`. |
| `hof_current_badges()` | anyone | Titles held now (the last closed month and year, with or without a chat card): `[{user_id, kind, period, value}]`. |
| `hof_user_card(p_user)` | anyone | The badge sheet: `{user_id, name, wins: [{kind, period, value}]}` (1st places), or null when hidden. |
| `get_my_hall_of_fame()` | signed in | `{hidden, eligible, awards: [{kind, period, place, value}], race: {month, year, listening_month, listening_year, chat_month, chat_year}}`; each race `{value, rank, leader, ahead}` or null (nothing yet). Rank counts only those who can win. |
| `set_hall_of_fame_hidden(p_hidden)` | signed in | `{hidden}` |
| `get_my_stats()` | signed in | as before, plus `periods.year` (same shape as `week`/`month`). |

The congratulation sheet appears once per award: the app remembers the
awards it has shown (by `kind` + `period`), locally.

## Analytics (both apps, same names)

- `hall_of_fame_opened` `{source: stats | profile | chat}`
- `hall_of_fame_badge_opened` `{source: profile | chat, own: bool}`
- `hall_of_fame_story_saved` `{kind, source: congrats | profile | chat}`
- `hall_of_fame_hidden_changed` `{hidden: bool}`

## Privacy

New personal data: monthly chat message counts per account
(`hof_chat_monthly`, deleted after 25 months or with the account) and the
awards (public under the nickname unless hidden). The privacy policy needs a
paragraph on Síň slávy before release.

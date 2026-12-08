-- "Hraje na tvém Macu · Pustit tady" (1.6): a listener's devices (iPhone,
-- iPad, Mac, Android) with the same account see each other over Realtime.
-- Each device joins the private channel `listening:<user id>`, shows itself
-- with Presence (what it is, whether it plays) and, when it starts the radio,
-- broadcasts `take_over` so the device that was playing goes quiet: one
-- account plays on one device at a time.
--
-- Nothing is stored: Presence and Broadcast live only in Realtime. These
-- policies (Realtime Authorization) let a signed-in user, anonymous ones
-- included, read and send only on their own channel.
--
-- Run after 034. Safe to re-run.

drop policy if exists "listening devices: read own channel" on realtime.messages;
create policy "listening devices: read own channel"
  on realtime.messages for select
  to authenticated
  using (
    realtime.topic() = 'listening:' || (select auth.uid())::text
    and realtime.messages.extension in ('broadcast', 'presence')
  );

drop policy if exists "listening devices: write own channel" on realtime.messages;
create policy "listening devices: write own channel"
  on realtime.messages for insert
  to authenticated
  with check (
    realtime.topic() = 'listening:' || (select auth.uid())::text
    and realtime.messages.extension in ('broadcast', 'presence')
  );

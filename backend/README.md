# Slow Down Rádijo — backend

Four things live in this Supabase project (the fourth, anonymous listener
stats, has its own section further down):

1. `send-voice-message` — receives a recorded voice message from the app and
   relays it as an email attachment via [Resend](https://resend.com).
   From 1.8 with a contact, as `send-feedback`: an optional `email` form field
   or a registered listener's session, as the Reply-To
   (`functions/_shared/contact.ts`, shared by both).
2. `send-feedback` — receives an in-app feedback message (Menu ▸ Zpětná
   vazba) and relays it as a plain email via Resend, same pattern as
   `send-voice-message` above, sharing the same `RESEND_API_KEY` secret.
   From 1.5 with a contact: a typed e-mail or a registered listener's
   account e-mail, as the Reply-To.
3. Radio-wide stats (`played_tracks` table + `collect-now-playing` +
   `get-stats`) — a scheduled function polls the live stream's ICY metadata
   independently of whether the app is open, logs every track change (plus
   which show was airing — slowdownradijo.cz's `current-show`, so special
   broadcasts on the web count, else a bundled copy of the schedule) to
   Postgres, and `get-stats` exposes diversity/repetition/first-play
   aggregates for the app's "Statistiky" tab.

   **`collect-now-playing/schedule.json` is a duplicate** (the fallback) of
   `SlowDownRadijo/Resources/schedule.json` — Edge Functions can only bundle
   files inside their own directory, so it can't be shared directly. If the
   app's schedule changes, re-copy the file and redeploy:
   ```
   cp ../SlowDownRadijo/Resources/schedule.json supabase/functions/collect-now-playing/schedule.json
   supabase functions deploy collect-now-playing --no-verify-jwt
   ```

## One-time setup

### 1. Supabase project

1. Create a free account at [supabase.com](https://supabase.com) and a new
   project (any name/region).
2. Install the CLI: `brew install supabase/tap/supabase`
3. From `backend/`, log in and link the project:
   ```
   supabase login
   supabase link --project-ref <your-project-ref>
   ```
   (`<your-project-ref>` is in the project's dashboard URL and in
   Settings → General.)

### 2. Resend account

1. Create a free account at [resend.com](https://resend.com) (3,000
   emails/month free — far more than this needs).
2. Create an API key (Dashboard → API Keys) — this is the secret, never put
   it in the iOS app or commit it anywhere.
3. **Domain verification**: the function sends `from`
   `vzkaz@radekschenk.cz`. For that to work, verify `radekschenk.cz` in
   Resend (Dashboard → Domains → Add Domain, then add the shown DNS
   records). Until that's done, sending will fail for any `from` address on
   an unverified domain — swap the `from` in
   `supabase/functions/send-voice-message/index.ts` to
   `onboarding@resend.dev` for quick testing (Resend only allows that
   sender to deliver to the email address your Resend account itself is
   registered with).

### 3. Set the secret and deploy

```
cd backend
supabase secrets set RESEND_API_KEY=re_xxxxxxxxxxxx
supabase functions deploy send-voice-message --no-verify-jwt
supabase functions deploy send-feedback --no-verify-jwt
```

`--no-verify-jwt` makes the endpoint public (no Supabase auth token
required) — deliberate, since the app has no login system and any listener
should be able to send a message.

Because the endpoints are public, both are rate-limited (10 messages per
sender per hour, 300 per relay per day) by `relay_allow()` from
`supabase/sql/012_relay_rate_limit.sql` — run it once in the SQL Editor
before (re)deploying. The sender is identified only by a SHA-256 hash of
their IP, kept for a day. Without that file the functions log an error and
send unlimited (fail open). The voice relay also accepts only MPEG-4 audio
and always names the attachment `vzkaz.m4a`.

Deploying prints the function's URL, something like:
```
https://<project-ref>.supabase.co/functions/v1/send-voice-message
```

Paste that into `VoiceMessageUploadService.endpoint` in the iOS project
(`SlowDownRadijo/Services/VoiceMessageUploadService.swift`).

## Testing it standalone

```
curl -F "audio=@/path/to/test.m4a" \
  https://<project-ref>.supabase.co/functions/v1/send-voice-message
```
Should respond `{"success":true}` and land an email at info@slowdownradijo.cz
within a few seconds.

## Stats: one-time setup

### 1. Create the table + SQL functions

Open the SQL Editor (Dashboard → SQL Editor → New query), paste the entire
contents of `supabase/sql/001_played_tracks.sql`, and run it. This creates
`played_tracks`, its read-only RLS policy, and the three stats functions
(`diversity_weekly`, `repetition_rate`, `first_plays`).

Then run `002_first_plays_weekly.sql`, `003_total_unique_tracks.sql`, and
`004_filter_promo_plays.sql` in the same way, in that order — each one
replaces/extends functions from the previous file. `004` adds a
`played_tracks_clean` view that filters out station jingles/sponsor
mentions and untagged-show placeholder rows, and re-points every stats
function at it — run it any time to pick up the new filter, even on an
already-populated table.

### 2. Deploy the two functions

```
cd backend
supabase functions deploy collect-now-playing --no-verify-jwt
supabase functions deploy get-stats --no-verify-jwt
```

The app doesn't currently have a UI that consumes `get-stats` — the
"Statistiky" tab was removed pending a redesign (see project notes), but
this collector and endpoint are deliberately left running so data keeps
accumulating for when that tab comes back.

### 3. Schedule the collector

Back in the SQL Editor, run (once):

```sql
create extension if not exists pg_cron;
create extension if not exists pg_net;

select vault.create_secret('https://<project-ref>.supabase.co', 'project_url');
select vault.create_secret('<anon-public-key>', 'publishable_key');

select
  cron.schedule(
    'collect-now-playing-every-minute',
    '* * * * *',
    $$
    select
      net.http_post(
          url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/collect-now-playing',
          headers := jsonb_build_object(
            'Content-type', 'application/json',
            'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'publishable_key')
          ),
          body := '{}'::jsonb
      ) as request_id;
    $$
  );
```

Replace `<project-ref>` and `<anon-public-key>` (Settings → API — the
"anon" `public` key, safe to use here, it's meant to be public). This runs
`collect-now-playing` every minute, forever, independent of the app or
anyone's phone being on.

To check it's actually running: `select * from played_tracks order by
played_at desc limit 5;` a few minutes after scheduling — should show
real tracks appearing on their own.

To stop/change it later: `select cron.unschedule('collect-now-playing-every-minute');`

## Listener stats ("Statistiky"): one-time setup

Per-listener listening time, the community total and the leaderboard. The
app creates an **anonymous Supabase auth user** the first time someone has
listened for a while (no name, no e-mail) and uploads small batches of
"seconds listened per day and per show". Later, registration upgrades that
same user to a permanent account, so history carries over.

1. **Enable anonymous sign-ins:** Dashboard → Authentication → Sign In /
   Providers → *Allow anonymous sign-ins*. (Supabase's default rate limit is
   30 anonymous sign-ins per hour per IP; the app simply retries later.)
2. **Run `supabase/sql/005_listener_stats.sql`** in the SQL Editor. It is
   safe to re-run. Nothing needs deploying — the app talks to the SQL
   functions through Supabase's built-in REST layer.
3. **Run `supabase/sql/006_community_archive.sql`** next. It adds the
   anonymous `community_archive` counter and schedules the retention jobs
   promised in the privacy policy (needs `pg_cron`, already enabled for the
   collector above): listeners unused for 24 months are deleted and their
   seconds are added to the archive, so "Celkem všichni Slow Down Riders"
   never shrinks; they do leave the leaderboard. A listener who deletes their
   own stats in the app (*Smazat moje statistiky*) is **not** archived — their
   seconds disappear from the total too. Old batch ids are pruned as well.
   The `delete` statements make the Supabase MCP connector ask for
   confirmation; running the file in the SQL Editor works without it.
4. **Run `supabase/sql/007_public_stats.sql`.** It adds `public_stats()`, the
   session-less call the app uses to learn whether the community features are unlocked
   and to show the community total to people who haven't listened yet (zeros
   until the threshold is reached).
5. **Run `supabase/sql/008_listening_hardening.sql`.** Basic protection of
   the leaderboard and community total: a listener's total can never exceed
   the real time since their account was created plus a 12 h allowance for
   honest backlog (e.g. an outage), at most 120 uploads per hour (HTTP 429
   beyond that — the app just retries), only schedule-like show ids, at most
   24 shows per day, on top of the earlier 24 h/day cap. It can't tell a
   radio left on around the clock from a person, and it doesn't stop mass
   creation of anonymous accounts — CAPTCHA or App Attest would be the next
   step.
6. **Run `supabase/sql/009_get_my_stats_privacy.sql`.** `get_my_stats` then
   returns the community total, the ranked-listener count and the rank only
   once the community features are unlocked (zeros / null before), exactly
   like `public_stats()` — otherwise anyone with an anonymous session could
   read a handful of early listeners' totals.
7. **Run `supabase/sql/010_new_account_limits.sql`.** Closes two gaps in
   008: a brand-new account starts with a 15-minute allowance (growing with
   the account's age up to the 12 h backlog), not the full 12 h at once,
   and a listener counts towards the community threshold only once their
   record is at least a day old, so a burst of scripted sign-ups can't
   unlock the community features.
8. **Run `supabase/sql/011_delete_auth_user.sql`.** *Smazat moje
   statistiky* then deletes the anonymous auth user too (the app forgets its
   session and starts over under a new id), and the 24-month cleanup removes
   the anonymous auth users of the listeners it deletes. Registered accounts
   are never touched. If Supabase ever refuses the `auth.users` delete, the
   stats are still removed and Postgres logs "auth user not deleted".
9. **The community switch.** A listener's own stats are always visible in the
   app (zeros at first). `stats_config` has one row, `min_listeners`
   (default 20) and `min_listener_seconds` (600 since 019: ten minutes, so
   Xcode runs, simulators and App Review devices don't count); the
   **leaderboard and the "Celkem všichni Slow Down Riders" total** unlock for
   everyone once that many listeners, each at least a day old, have listened
   at least that long. For testing before then:
   ```sql
   update stats_config set force_enabled = true;   -- unlock them now
   update stats_config set force_enabled = false;  -- back to the threshold
   ```
10. **Quick check** after the first minute of listening in the app:
   ```sql
   select * from listeners;                 -- one row, total_seconds ≈ 60+
   select * from listening_daily order by day desc;
   ```

### Release checklist (privacy / App Review)

- [ ] **`stats_config.force_enabled` must be `false`** before a release —
      it is only a testing switch that unlocks the leaderboard and community
      total for everyone regardless of the listener threshold:
      `update stats_config set force_enabled = false;`

- [ ] `PRIVACY_POLICY.md` is published at the URL the app opens (Menu ▸
      Nastavení ▸ Zásady ochrany osobních údajů) and at the privacy URL in
      App Store Connect — fill in the `[DOPLNIT …]` placeholders first
      (date, Supabase region).
- [ ] App Store Connect → App Privacy: add **Identifiers → User ID** and
      **Usage Data → Product Interaction**; both *linked to the user's
      identity (pseudonymous id)*, purposes *App Functionality* (+
      *Analytics* for Product Interaction), *not used for tracking*. Keep the
      existing entries (Other User Content, Audio Data, Diagnostics). This
      mirrors `SlowDownRadijo/PrivacyInfo.xcprivacy`.
- [ ] No ATT prompt is needed: nothing is shared with other companies or
      combined with their data for tracking or advertising.
- [ ] Review notes: "Listening stats are measured under an anonymous
      Supabase user (no sign-in). The Statistiky tab is always visible; the
      leaderboard and the community total are hidden by a server-side switch
      until 20 listeners exist, so the reviewer will see a placeholder there.
      The on/off toggle and *Smazat moje statistiky* are always in
      Menu ▸ Nastavení."
- [ ] When registration is added: accounts need **in-app account deletion**
      (guideline 5.1.1(v)), and offering Google/social sign-in requires also
      offering **Sign in with Apple** (guideline 4.8).

## Chat and accounts (app 1.3): one-time setup

Listeners read the chat without an account; writing needs a permanent
account (Apple, Google or e-mail with a 6-digit code). Signing in upgrades the
listener's anonymous stats user, so their stats stay. Design and rules:
`docs/chat-concept.md`, plan: `docs/chat-implementation.md`.

1. **Run `supabase/sql/020_chat.sql`** in the SQL Editor (after 019; safe to
   re-run). It creates `profiles`, `chat_hosts`, `chat_host_invites`,
   `chat_messages` (added to the `supabase_realtime` publication),
   `chat_deleted_bodies`, `chat_mutes`, `chat_reports`, `chat_hidden_users`,
   the functions the apps call and a nightly `prune-chat` cron job (messages
   are kept 90 days). Messages are readable by everyone; every write goes
   through a function. The app sends the show a message was written in
   (`show_id`, `show_title`), as it does for the listening stats.
2. **Authentication → Sign In / Providers:**
   - *Email*: on, with "Confirm email"; in *Email Templates → Magic Link* put
     the code in the e-mail (`{{ .Token }}`) next to the link. OTP length 6,
     expiry 600 s. Do the same in *Confirm signup* and *Change Email
     Address*: a listener who already writes in the chat registers by adding
     an e-mail to their anonymous user, and that sends the *Change Email
     Address* e-mail.
   - *Apple*: on. Client IDs: the iOS bundle id (native sign-in) and the
     Services ID (Android, web flow), with the `.p8` key, Key ID and Team ID.
   - *Google*: on. Client IDs: the Web client (with its secret), plus the iOS
     and Android client ids in "Authorized Client IDs". Turn on **Skip nonce
     check**: GoogleSignIn-iOS 8 can't pass our own nonce (Android does).
     The apps take the client ids from `GOOGLE_IOS_CLIENT_ID` /
     `GOOGLE_IOS_URL_SCHEME` in `project.yml` (iOS) and the Gradle property
     `googleWebClientId` (Android, the *Web* client id).
   - *Allow manual linking*: on (an anonymous stats user becomes permanent).
3. **Authentication → SMTP:** custom SMTP via Resend (`smtp.resend.com`, port
   465, user `resend`, password = `RESEND_API_KEY`), sender
   `prihlaseni@slowdownradijo.cz` — the built-in sender is rate-limited to a
   few e-mails per hour.
4. **Authentication → URL Configuration:** add `slowdownradijo://auth` to the
   redirect URLs (the e-mail link and Apple's web flow return there).
5. **DJs:** add each DJ who should write in the chat once in the Table Editor:
   ```sql
   insert into chat_hosts (host_id, display_name) values ('dj-pufaz', 'DJ Pufaz');
   insert into chat_host_invites (host_id) values ('dj-pufaz') returning code;
   ```
   Send the DJ `https://slowdownradijo.cz/dj/<code>` (valid 7 days, once).
   Their name is then reserved and they get the DJ badge and moderation.
   Unlink: `update chat_hosts set user_id = null where host_id = 'dj-pufaz';`
6. **Admins** (moderate under their own nickname, can lift a block):
   `update profiles set is_admin = true where id = '<auth user id>';`
7. **Reports** land in `chat_reports`; check them in the Table Editor.
8. **Run `supabase/sql/021_chat_invite_info.sql`** (after 020). It adds
   `host_invite_info(code)`, which the invite screen calls before the DJ signs
   in ("Propoj účet jako DJ Pufaz", "platí do 24. 11."). Without it the apps
   show a generic title and the claim still works.
10. **Run `supabase/sql/022_chat_v3.sql`** (after 021): writing without an
    account (the anonymous user sets a nickname with its first message;
    changing it needs registration), `registered_at`, dashboard counters,
    superadmin functions (`admin_*`), the anonymised archive `chat_archive`
    and daily statistics (`chat_daily_stats`, `chat_show_daily`, views
    `chat_stats_*`, cron `chat-daily-stats` at 03:10). The statistics are
    readable only with the service role (SQL Editor).
11. **Superadmin:** once Radek has registered in the app,
    `update profiles set is_superadmin = true, is_admin = true, admin_since = now() where nickname = '<his nickname>';`
    (by nickname: with Sign in with Apple the account's e-mail may be a
    hidden `…@privaterelay.appleid.com` address). Done on 18. 11. 2026.
    From then on moderators and admins are managed in the app
    (Profil ▸ Správa chatu); the SQL in step 5 is the fallback.
12. **Run `supabase/sql/023_chat_spam.sql`** (after 022): the same text from
    the same person within a minute is refused (a single emoji is exempt),
    and links need an account. On top of 5 messages per 30 s and 60 per hour. On production
    since 18. 11. 2026.
13. **Run `supabase/sql/024_account_stats.sql`** (after 023), on production
    since 18. 11. 2026: view `account_stats_daily`, registrations per day ×
    platform × sign-in method, counts only (SQL Editor).
14. **Run `supabase/sql/025_posthog_registrations.sql`** (after 024): the
    same numbers as `posthog_export.account_registrations` for PostHog's
    existing data warehouse source "radio" (step 7 / 015). Then turn on that
    table in PostHog (Data warehouse ▸ radio ▸ Schemas).
15. **Run `supabase/sql/026_my_stats_neighbours.sql`** (after 025):
    `get_my_stats` also returns the listening time of the places right above
    and below the caller (shown as neighbours, not a race) and the days with
    listening, for the new Statistiky (1.3). On production since 19. 11. 2026.
16. **Run `supabase/sql/027_stream_quality_and_chat_export.sql`** (after
    026): listening rows carry the stream (mp3 / aac) and the quality setting,
    summed in `listening_streams_daily` with no listener in it, and
    `listeners.stream_quality` keeps the latest setting. PostHog gets
    `posthog_export.listening_quality_daily`, `listening_quality_users`,
    `chat_daily`, `chat_shows_30d` and `chat_retention` (turned on in the
    "radio" source, every 6 hours). On production since 21. 11. 2026.
17. **Run `supabase/sql/029_admin_find_hosts.sql`** (after 028): "Přidat
    správce" also finds moderators linked by an invite. They have no
    nickname (they write under the programme's name, e.g. "DJ Pufaz"), so
    the search now matches that name too, from the start of any word, and
    the list of admins shows it. Backend only; both apps as they are.
    On production since 24. 11. 2026.
18. **Run `supabase/sql/029_period_ranking.sql`** (after 028) **before 1.4
    goes out**: `get_my_stats` adds the leaderboard for this week and this
    month (`periods`), last week and the run of days (Statistiky 1.4), and
    `stats_config.min_period_listeners` (30): with fewer listeners in a
    period, no places are shown. Older apps ignore the new keys. Without it,
    1.4 shows only the listener's own time in the leaderboard and no place
    on the home screen. On production (checked 27. 11. 2026).
19. **Run `supabase/sql/030_chat_replies.sql`** (after 029) **before 1.4
    goes out**: chat replies. `chat_messages` gets `reply_to_id` and the quote of the
    original (`reply_to_user_id`, `reply_to_author`, `reply_to_role`,
    `reply_to_body`, first 140 characters), kept live by a trigger (rename,
    account deletion, a moderator's deletion and undo, the 90-day
    clean-up). `send_chat_message` takes `p_reply_to` (default null, so the
    1.3 apps keep working); a deleted original is refused with
    `reply_unavailable`. On production since 27. 11. 2026.
20. **Run `supabase/sql/031_chat_reactions.sql`** (after 030) **before 1.5
    goes out**: chat reactions. `chat_reactions` (one of ❤️ 🔥 😂 👏 😮 🙏
    per listener per message, readable by everyone, in Realtime with replica
    identity full), `toggle_chat_reaction(p_message_id, p_emoji)` (signed in
    with a chat name, not muted, the message not deleted; returns the
    listener's reaction afterwards or null) and `chat_reaction_names` (who
    reacted, for holding a chip). Nothing changes for 1.4 and older.
21. **Deploy `send-feedback` again before 1.5 goes out**
    (`supabase functions deploy send-feedback --no-verify-jwt`): it takes an
    optional `email` from the form and, with a registered listener's
    session in `Authorization`, the account's e-mail from Supabase Auth
    (`SUPABASE_URL` and `SUPABASE_ANON_KEY` are set for Edge Functions by
    default). Either becomes the e-mail's Reply-To. Older apps send neither
    and get the same e-mail as before.
22. **`supabase/sql/032_my_stats_first_day.sql`** (after 031; on production,
    not used by the apps yet: the new Statistiky were put off after 1.5, see
    commit fa562e1 for them): `get_my_stats` adds `first_day`, the listener's first
    day with any listening, for the badge "U toho od začátku" on
    Statistiky. Everything else as in 029; older apps ignore the key.
    (Applied to production on 2 Dec 2026.)
23. **`supabase/sql/033_my_stats_best_streak.sql`** (after 032; on
    production, not used by the apps yet, as 032): `get_my_stats` adds `best_streak`, the longest run of
    days in a row ever, so the "N dní v řadě" badge stays once earned.
    Older apps ignore the key. (Applied to production on 2 Dec 2026.)
24. **`supabase/sql/037_hall_of_fame.sql`** (after 036; app 1.7): Síň slávy.
    Winners of the month and year (listening and chat), chosen on the 1st at
    7:00 Prague by the `hall-of-fame` pg_cron job (`hof_run()`, hourly on
    the 1st and 2nd), `Rok` in the leaderboard (`get_my_stats` →
    `periods.year`) and the switch "Ukázat mě v Síni slávy". The rules and
    the functions the apps call are in `docs/hall-of-fame.md`. Older apps
    see nothing new. If the migration goes in after the 1st of a month, the
    month before is not closed automatically: close it by hand once
    (`select hof_close_month('2026-12-01');`, `false` as a second argument to
    skip the chat card). Tested locally on Postgres 16 with the stubs below.
25. **`supabase/sql/038_hof_badges.sql`** (after 037; app 1.7): the chat
    badges follow the last closed month, also one closed without a chat card.
    On production since 17 December 2026 (November 2026 was closed without a
    card).
9. **Invite links on slowdownradijo.cz.** Until these two files are on the
   web, the `https://slowdownradijo.cz/dj/<code>` link opens the website, not
   the app; `slowdownradijo://dj/<code>` works right away in both apps.
   Both files, filled in, are in `backend/web/.well-known/`: upload them as
   they are.
   - `/.well-known/apple-app-site-association` (no extension, served as
     `application/json`, no redirect), plus *Associated Domains* switched on
     for the App ID `cz.slowdownradijo.app`:
     ```json
     {"applinks": {"details": [{"appIDs": ["9W8BX34TJH.cz.slowdownradijo.app"], "components": [{"/": "/dj/*"}]}]}}
     ```
   - `/.well-known/assetlinks.json`, with the SHA-256 fingerprints of the
     upload key and of Google Play's app signing key (Play Console → Test and
     release → App integrity):
     ```json
     [{"relation": ["delegate_permission/common.handle_all_urls"],
       "target": {"namespace": "android_app", "package_name": "cz.slowdownradijo.app",
                  "sha256_cert_fingerprints": ["<upload key SHA-256>", "<app signing key SHA-256>"]}}]
     ```
   - The web page at `/dj/<code>` itself can just say "Otevři odkaz v
     telefonu s aplikací Slow Down Rádijo" for anyone without the app.

Tested locally on Postgres 16 with stubs for `auth.uid()` / `auth.jwt()`:
nickname rules, 24 h limit, anonymous users rejected, mute / block / unmute
rights, delete and undo, one pin, rate limit (5 per 30 s, 60 per hour),
hide / report, account deletion leaving messages as "Smazaný účet".

### Tracklists (app 1.8)

`supabase/sql/039_tracklist.sql` (after 038; on production since 21 Dec 2026):
`recognized_tracks` and the view `tracklist_broadcasts`, public to read. Only
`record_recognized_tracks(p_key, p_tracks)` writes, with a key whose SHA-256
is in `tracklist_writers`; without a row there nobody can write. The Mac
listener that fills it: `tools/tracklist/README.md`.

### Právě poslouchá (app 1.8)

`supabase/sql/040_live_listeners.sql` (after 039; on production since 21 Dec 2026):
`live_listening`, one row per listener while they play, readable by nobody.
`listening_ping(p_session, p_playing, p_platform)` (signed-in listeners who
already have a `listeners` row) writes it at the start, every minute and at the
end; a stop counts only from the launch that started it. `live_listeners()`
answers admins and the superadmin only: playing in the last 150 s, plus apps
before 1.8 seen in the last 6 minutes, by platform, and the whole station's
latest play.cz count. Rows older than an hour are deleted on the next ping.

`supabase/sql/041_live_sessions.sql` (after 040; on production since 22 Dec 2026):
the apps now call `live_ping(p_session, p_playing, p_platform)` instead, open to
`anon`: no account, no listener id, only a random number made at each launch,
whatever the listener's stats setting. `live_sessions` keeps the present only
(rows deleted 10 minutes after the last ping, at most 20 000 rows).
`live_listeners()` counts those, the 1.8 test builds' `live_listening` rows and
apps before 1.8 with stats on. `listening_ping` can go once no 1.8 test build
before 041 is in use.

### Uložené skladby (app 1.8)

`supabase/sql/042_saved_songs.sql` (after 041; on production since 2026-12-27):
`saved_songs`, one row per song a registered listener saved, readable by
nobody directly. `sync_saved_songs(p_changes)` takes what changed on the device
(saved / removed, at most 500) and returns the account's whole list; anonymous
users are refused (`not_registered`), their songs stay on the phone. Deleted
with the account. Without an answer the apps keep the songs on the
device and try again. Tested on Postgres 18 with stubs for `auth`: repeated
saves, an old removal after a newer save, a clock ahead, broken input, another
user, an anonymous one, account deletion.

### Víc reakcí (app 1.8)

`supabase/sql/043_more_reactions.sql` (after 031; on production since 2026-12-27):
`toggle_chat_reaction` takes the 40 emoji of the apps' picker (👍 among them)
instead of six. Without it the new ones are refused with `reaction_invalid`.
1.5 to 1.7 keep sending their six and leave out the ones they don't know.

### Premiéra / Repríza (app 1.8)

`supabase/sql/044_show_reruns.sql` (after 043; on production since 2026-12-27): `show_reruns`, which of the
week's slots repeat which, public to read. `show_rerun_rules()` returns it in the
shape of the apps' `reruns.json`. **To change it, edit the rows in Supabase
(Table Editor ▸ `show_reruns`)**; the apps have it within about 15 minutes, no new
version needed. One row is one rerun (`premiere_day` `mon` … `sun`, Prague time). A show
without a row has no label. Without an answer, or with an empty one, the apps keep the
last rules they had, at first those they were shipped with. Tested on Postgres 16:
run twice, the same answer as `reruns.json`, no writing for `anon`, a wrong time refused.

### Adresy streamu (app 1.8.1)

`supabase/sql/045_stream_addresses.sql` (after 044; on production since 2026-12-29): `stream_addresses`,
where the MP3 and the AAC stream are, public to read. **To move the broadcast, edit the
rows in Supabase (Table Editor ▸ `stream_addresses`)**; the apps have it within about 15
minutes and use it from the next start of the radio. Only HTTPS. Without an answer they
keep the last addresses, at first those they were shipped with, and when an address
doesn't play, reconnects also try the shipped ones. Versions up to 1.8 have play.cz
written in and don't ask.

### Posluchači z obou serverů (stěhování z play.cz)

`supabase/sql/046_own_stream_listeners.sql` (after 016; on production since 2026-12-29):
`collect_playcz()` also reads `https://stream.slowdownradijo.cz/status-json.xsl` every
5 minutes and adds it to play.cz's numbers, because versions up to 1.8 stay on play.cz.
The `playcz_*` tables keep their names and shape, so the apps' "Právě poslouchá", the web
dashboard and PostHog need no change; the own server's rows in `playcz_streams` start with
`own-`. When play.cz is switched off, the own server's numbers go on alone. How many people
are left on play.cz: `select * from playcz_streams where stream not like 'own-%' order by at desc limit 4`.
`collect-now-playing` (deployed 2026-12-29) and the Tracklist listener take the stream's
address from `stream_addresses()`; the listener on the Mac mini is still the build that
reads play.cz, to be installed with the 1.8.1 release (`tools/tracklist/install.sh`), because the
own stream runs about half a minute behind. Tested on a throwaway Postgres with stubs for `pg_net`: both servers
in one point, a missed count, broken answers, play.cz off, the daily numbers.

## Local development

```
supabase start
supabase functions serve send-voice-message --env-file ./.env.local
```
`.env.local` (gitignored) should contain `RESEND_API_KEY=re_xxxxxxxxxxxx` —
never commit real keys.

## Web dashboard (station overview)

A one-page overview for the station — North Star (hours listened), active,
new and returning listeners, iOS / Android / Mac, chat messages,
registrations and the whole station's daily peak on the stream's servers — for
yesterday, 7 days, 30 days and a year, each against the period before.
Page: `web/dashboard/index.html` (static, no build, host it anywhere).

1. **Run `supabase/sql/036_dashboard.sql`** (after 035): `dashboard_data()`,
   one JSON with every number the page shows. Counts and sums only;
   callable only with the service role. On production since 17. 12. 2026.
2. **Set the token and deploy the function:**
   ```
   supabase secrets set DASHBOARD_TOKEN=$(openssl rand -hex 24)
   supabase functions deploy dashboard --no-verify-jwt
   ```
   Without the CLI: `openssl rand -hex 24 | pbcopy`, then Dashboard ▸ Edge
   Functions ▸ Secrets ▸ `DASHBOARD_TOKEN`. The function is deployed
   (17. 12. 2026). The page asks for that token once and keeps it in the
   browser's localStorage. Without the secret the function refuses everyone.
3. **Hosting:** GitHub Pages, https://radekschenk.github.io/SlowDownRadijo/
   (`.github/workflows/dashboard-pages.yml` publishes `web/dashboard/`
   whenever it changes on main). It works from any static host too. `?sample` makes the page read
   `sample.json` next to it instead of the function (for trying it out; the
   file isn't in git).

Not in it yet: voice messages per day (the relay keeps no log, PostHog only
sees listeners who said yes to analytics) and store downloads (App Store
Connect / Play Console). "New listeners" — the first day someone listened in
the app — is the closest stand-in for downloads.

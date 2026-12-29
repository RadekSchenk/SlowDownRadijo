# Android app

Slow Down Rádijo for Android: the same app as on iOS, kept in step with
it. Decided 10 Nov 2026.

## Approach

- **Native Kotlin + Jetpack Compose** in `android/` in this repository.
  Compose mirrors SwiftUI closely enough to port screen by screen;
  Media3 (ExoPlayer + MediaSessionService) does the live stream, its ICY
  metadata, background playback, the notification and lock screen
  controls, headphones and Android Auto.
- **One backend:** the same Supabase functions and tables, the same
  PostHog project and event names (platform tells them apart), the same
  slowdownradijo.cz APIs for the programme and news.
- **One source for shared data:** `SlowDownRadijo/Resources/schedule.json`
  (the show catalogue), `hosts.json` (the show pages' and host profiles' texts, 1.5), the show and host photos, the Manrope fonts and
  the colours. Strings come from `SlowDownRadijo/Services/L10n.swift`,
  converted to `strings.xml` (cs, en) by a script rather than kept by hand.
- **Figma is the design source** for both apps.
- **Phones only** for 1.0, as on iOS.
- **Testing:** unit and screenshot tests (Robolectric / Roborazzi) and a
  screen recording from an emulator in CI. 1.2 (build 21) runs on a
  tester's phone from Google Play's internal test (12 Nov 2026): the live
  stream and the Spotify link work. Swiping the app away from recents keeps
  the radio playing (on purpose, `PlaybackService.onTaskRemoved`).

## Keeping the two apps the same

- A feature or design change is made in both apps in the same piece of
  work, and `docs/parity.md` (below) gets its row updated.
- CI builds and tests both apps on every push.
- Store screenshots come from the same `tools/appstore/frame.py` (the
  clouds background), with an Android phone frame.

## Plan

| Phase | What |
|---|---|
| 0. Groundwork | Gradle project, CI, theme (colours, Manrope, heading levels), strings from L10n, debug builds as artifacts |
| 1. Radio | Live stream with Media3, notification / lock screen, song metadata, programme from the web, the home header with clouds and equalizer, sleep timer, output picker (Bluetooth / Cast instead of AirPlay) |
| 2. The rest | Programme with photos and reminders, listening stats, voice message, menu, news, settings, feedback, analytics consent, language switch |
| 3. Polish | Home screen widget (Glance), accessibility, screen sizes, emulator recordings |
| 4. Google Play | Internal testing track, store listing, Data safety form, content rating, screenshots, review |

## Status

Phase 0 is done (10 Nov 2026):

- `android/`: Gradle 9.8, AGP 9.5 (built-in Kotlin 2.4), Compose BOM
  2026.09, Media3 1.11; minSdk 26, compile/targetSdk 37 (Android 17).
  Package `cz.slowdownradijo.app` (debug builds `.debug`).
- Shared data without copies: `buildSrc/SharedResources.kt` turns the
  iOS imagesets into drawables (`ShowArtBassTime` →
  `R.drawable.show_art_bass_time`, mapped by name in the generated
  `SharedImages`), the Manrope TTFs into `R.font.manrope_*`, and
  `schedule.json` into an asset.
- Strings: `tools/android/l10n_to_strings.py` writes `values/strings.xml`
  (cs) and `values-en/strings.xml` from `L10n.swift`, keeping the key
  names. The few entries with logic (plurals, durations, dates) are in
  `l10n/L10nLogic.kt`; `android/l10n-overrides.json` holds Android text
  where iOS is named. CI fails when strings.xml is stale.
- The language is the app's own (`l10n/AppLanguage.kt`), switched without
  a restart, as on iOS.
- Theme: `ui/theme/Theme.kt` mirrors `Theme.swift` (colours, Heading
  page/hero/section/item, Copy body/reading/label/link/button, tab bar).
  Since 1.7 both read `design/tokens.json` through the generated
  `DesignTokens` (`tools/design/generate_tokens.py`, `docs/design-system-report.md`):
  change a value there and regenerate, not in Theme. CI fails when the
  generated files are stale or a screen writes out a colour that has a token,
  a font outside `Theme.Typography` or a radius outside `Theme.Radius`
  (`.github/workflows/design-system.yml`, runs for both apps).
- Launcher icon from the iOS AppIcon: `tools/android/icons.py`.
- CI: `.github/workflows/android.yml` (string check, build, unit and
  screenshot tests, debug APK and screenshots as artifacts). Robolectric
  runs on API 36 until it supports 37.

Phase 1 (10 Nov 2026), in `android/app/src/main/kotlin/cz/slowdownradijo/app/`:

- `player/RadioEngine.kt` (as `RadioPlayerService.swift`): ExoPlayer, a
  fresh connection on every play, reconnect with 2…30 s back-off, a 20 s
  connect deadline, reconnect when the network returns, audio focus and
  unplugged headphones pause, the sleep timer. `PlaybackService.kt` is the
  MediaSessionService (notification, lock screen, Bluetooth, Android Auto);
  the notification shows what `NowPlayingModel` publishes, never the raw
  stream title.
- `player/IcyMetadataPoller.kt` (as `ICYMetadataService.swift`), every 20 s.
- `home/NowPlayingModel.kt` (as `NowPlayingViewModel.swift`) with
  `data/TrackTrust.kt` and the `played_tracks` check
  (`data/RemoteHistoryService.kt`).
- `data/WebScheduleService.kt` and the cached week in `ScheduleStore.kt`;
  tests run against the web's real responses (`src/test/resources/web`).
- `home/HomeScreen.kt`, `NowPlayingCover.kt` (cover + side equalizer),
  `HeaderClouds.kt`, `PlayerControls.kt`, `SleepTimer.kt` (sheet + moon).
- Left for later then (done since): the swipe through earlier songs on
  the song line, the output picker, analytics events.

Phase 2 (10 Nov 2026):

- Frame: bottom bar (Rádio, Statistiky, Vzkaz) with the iOS tab icons,
  converted from the shared SVGs to vector drawables at build time; the
  menu over everything; autoplay on launch.
- `home/HomeProgramSection.kt` (seven-day picker, past shows folded
  away, bell); `reminders/` ("Právě začíná" with "Poslouchat", one alarm
  for the next followed start, re-planned on programme, language and
  reboot; Android 13+ asks for notifications at the first bell).
- `stats/`: the anonymous Supabase account, `ListeningTracker` with the
  iOS timings and batch ids, the Statistiky page and the home block.
  The app version sent ends in "android".
- `message/`: MediaRecorder AAC in MPEG-4 (.m4a, which the server checks
  for), 18-segment waveform, preview, upload.
- `menu/` (language switch, WhatsApp, social links), Settings, show
  reminders list; `news/` (list, post, new-post notification at launch);
  `feedback/` (device: "Android <version>", manufacturer and model).
- `analytics/`: consent from the third launch, the iOS event names and
  properties, sent to PostHog's capture API directly. Every PostHog
  Android SDK release was under two weeks old on 10 Nov 2026, and the
  direct API sends only what the iOS app sends (no device details, no
  person profiles). Events carry `platform: android`.
- Left for phase 3 then (done since): the output picker, the system review
  prompt, swiping through earlier songs, the widget.

Phase 3 (10 Nov 2026):

- Widget: `widget/` (Glance), see the parity table.
- Accessibility: `AccessibilityTest` runs Google's Accessibility Test
  Framework over every screen (touch targets ≥ 48 dp, labels, duplicate
  descriptions) and fails on a finding. Fixed on the way: the recorded
  message's play button had no label (on iOS too: new L10n keys
  `playRecording` / `pauseRecording`, used by both apps), the switches
  now say what they switch, the reminder bell's touch target is 48 dp.
- **Contrast (design, both apps):** small red text uses `liveText`
  (#EE5C76, token `text/live`), at least 4.6:1 on every dark surface;
  `liveRed` (#DB304E, 3.3–4.1:1) stays for buttons, icons and big numbers.
  The ON-AIR red (#D91F1F) as text is 3.7:1, below WCAG's 4.5:1. Reported
  by the test, not failed.
- Text size: like iOS (Dynamic Type capped at xxxLarge, the tab bar at
  xLarge), the app follows the phone's font size up to 135 % and the
  bottom bar up to 112 %; fixed heights became minimum heights.
  `ScreenSizesScreenshotTest` covers a 360 × 640 dp phone and 200 % text.

After phase 3 (10 Nov 2026), while the Play account is set up:

- Release build: R8 and resource shrinking, an app bundle (.aab) and an
  APK, `versionCode` from the CI run number. Signed with the upload key
  when CI has it (secrets `ANDROID_UPLOAD_KEYSTORE` as base64,
  `ANDROID_UPLOAD_KEYSTORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS`,
  `ANDROID_UPLOAD_KEY_PASSWORD`), else with the debug key. The emulator
  walkthrough runs the release APK, so R8 is tested too.
- The system review prompt, the output picker and the swipe through
  earlier songs (see the parity table). The output picker opens the
  system's switcher; Cast to speakers that the phone does not offer there
  would need the Google Cast SDK in the app (not done).
- Emulator walkthrough (`android-emulator.yml`): unreliable on GitHub's
  runners now that the app really plays (stream, animations, screen
  recording). Of four runs after the launch-crash fix, one went through
  all 13 screens, the others lost the emulator after 0-2 screens; the
  home screen came up whenever the emulator lasted that long. It reports the crash buffer and whether
  the app still runs at the end; it is a look, not a gate. The gate is
  the unit and screenshot tests, `MainActivityTest` (the real activity)
  among them.

Version 1.2 (12 Nov 2026), with the iOS 1.2 branch merged in: Android
Auto (the live stream item, as CarPlay), and no "no programme" note
under the day's last show. The leaderboard's 10 minutes are the server's.

### Building

    python3 tools/android/l10n_to_strings.py     # after changing L10n.swift
    cd android
    ./gradlew :app:assembleDebug                 # app/build/outputs/apk/debug
    ./gradlew :app:testDebugUnitTest             # unit + screenshot tests
    ./gradlew :app:testDebugUnitTest -Proborazzi.test.record=true   # new screenshots

## Google Play account

Slow Down Radio s.r.o. opens an **organisation** developer account
(play.google.com/console/signup): 25 USD once, the company's D-U-N-S
number (the one Apple has), a verified website and contact. Verification
can take several days. Organisation accounts skip the 14-day / 12-tester
closed test that new personal accounts must run before production.

12 Nov 2026: the listing (cs, en), content rating (12+), data safety and
the other declarations are filled in (answers in `docs/google-play.md`).
Build 21 (1.2) is on internal testing and on closed testing (list
"Slowriders"), sent to Google for review. Managed publishing could not be
turned on before the first review; production has countries set but no
release yet.

23 Nov 2026: build 41 (1.3, chat, accounts, contests) replaced 21 (1.2) in
the production review, with the 1.3 listing, data safety (accounts, phone
number), the foreground service declaration (video), reviewer sign-in and a
new content rating; managed publishing is on, so 1.3 goes live only when
published from the Publishing overview. Play warned that the manifest's
portrait lock implies `android.hardware.screen.portrait` (ignored as "fix
planned"): fixed in 1.4 with `<uses-feature android:name="android.hardware.screen.portrait"
android:required="false" />`.

## Parity

| Feature | iOS | Android |
|---|---|---|
| Live stream, background, lock screen | 1.0 | 1 (Media3; reconnect, audio focus, headphones) |
| Sound quality (Automaticky / Vždy vysoká / Úsporná: MP3 160 kbps or AAC 96 kbps (32 up to 1.8), both HTTPS; auto = MP3 unless mobile data or a hotspot; a playing radio switches when the network or the setting changes; after two failed reconnects it alternates with the other stream; `stream` and `quality` on `playback_started`) | 1.3 | 1.3 (metered network = `NET_CAPABILITY_NOT_METERED` missing; iOS uses `NWPath.isExpensive`. Song-on-air metadata stays on the AAC stream) |
| Stream addresses: `stream.slowdownradijo.cz` instead of play.cz, and read from the server (045_stream_addresses.sql, at most every 15 minutes, kept for the next start), so moving the broadcast needs no new version; reconnects also try the shipped addresses | 1.8.1 | 1.8.1 |
| Song on air (ICY + server log, TrackTrust) | 1.0 | 1 |
| Tracklist: songs recognised from the sound (`tools/tracklist`), "Co dnes hrálo" on the home page, the Tracklist tab on the show's page: its days in a row (the last 14; older ones in the calendar beside them), a day with several broadcasts folds into blocks with one open, a broadcast over 25 songs has hour marks, a rerun with the same songs belongs to its premiere; a song opens a Spotify search, holding it offers Apple Music too (a right click on the Mac); the home header's song line (the one playing, or the last one recognised with its time, and up to ten before it on a swipe; while a new show has no song of its own yet, the last show's last one with its time for up to 15 minutes, never as playing and never in the new show's Tracklist), the notification / lock screen and the car | 1.8 | 1.8 (the same; the Mac has arrows beside the song, a mouse can't swipe) |
| Uložené skladby: a heart beside every song (the home header, the Tracklist, the list itself), the list in Profil with the show and the day it was heard; works without an account, a registered one has the songs on all its devices (`sync_saved_songs`, `042_saved_songs.sql`); "Zobrazit" and "Vrátit" in the toast | 1.8 | 1.8 (the same; the heart's touch area is 48 dp or the row's height, and runs over the page's margin to the edge) |
| Premiéra / Repríza: a label beside a show that repeats its episodes, in the programme, on the show's page ("Kdy hraje") and on air, where "Repríza ze čtvrtka 24. 12." names the day once three songs agree with the premiere's. Which slot repeats which is on the server (`show_reruns`, `044_show_reruns.sql`): change it there when the programme changes, no new version needed. `SlowDownRadijo/Resources/reruns.json` is what both apps are shipped with and use until the server answers. Checked on 27 Dec 2026 against `recognized_tracks` (the same songs, one week) and `played_tracks` (August to December: a rerun's recording is as long as its premiere's, week after week). A show not in it has no label | 1.8 | 1.8 (the same; the Mac has it in Živě and Program) |
| Programme from the web (specials) | 1.1 | 1 (cached week) |
| Home header: compact player, clouds, equalizer | 1.1 | 1; swipe back through earlier songs 3 (`RecentSongs`, a pager, back to now after 10 s) |
| Sleep timer | 1.0 | 1 |
| Output picker (AirPlay / Bluetooth / Cast) | 1.0 | 3 (the system output switcher: Bluetooth, wired, and Cast speakers where the phone offers them; red while elsewhere; `output_picker_opened`, `output_changed`. No Google Cast SDK of our own) |
| Programme with photos, reminder bell | 1.1 | 2 |
| Show reminders (notifications) | 1.0 | 2 (one alarm at a time, exact when allowed, else within a minute) |
| Listening stats (Supabase) | 1.0 | 2 |
| "Právě poslouchá" for admins and the superadmin only (040_live_listeners.sql): how many people listen in the apps now, by platform, and the whole station from the streams' servers (play.cz and the own one together, 046), as a card with a yellow dashed edge and "Vidí jen admini" at the top of Statistiky, and a small number with a lock on the home page opposite Menu (under ON-AIR when a host is on) that opens Statistiky; since 1.8 every app that plays says so anonymously, stats on or off, at the start, every minute and when it stops (`live_ping`, 041: no account or id, a random number per launch); older versions count only with stats on, for 6 minutes after an upload; on the Mac the number has the size of "Právě vysíláme" | 1.8 | 1.8 (the same; on the Mac the number sits beside "Právě ve vysílání") |
| Voice message | 1.0 | 2 |
| Menu, news, settings, feedback | 1.0 | 2 |
| News: links in a post open in the browser (`<a href>` with its own text, addresses written out, also `www.…`), the text's colour underlined; `link_opened` target `news` | 1.8 | 1.8 (`LinkAnnotation.Url` and the system browser; iOS `AttributedString` links and the system browser) |
| Analytics consent, PostHog | 1.0 | 2 (PostHog's capture API, no SDK) |
| Language switch (cs / en) | 1.0 | 2 |
| Heading scale, typography | 1.1 | 0 (theme); text size capped as on iOS |
| Design tokens (`design/tokens.json` → `DesignTokens`, read by Theme; colours, spacing, radii, text styles, motion) | 1.7 | 1.7 (the same values; the Statistiky glow now has iOS's opacity 0.35/0.40, was 0.38/0.42; the same test guards fonts and radii on the screens of both apps, not in the home-screen widgets) |
| Shared components from tokens: toast (hairline edge, shadow, 350 ms), shadow under the red play / record circle, ON-AIR badge (filled or plain), buttons at least 48 high that grow with the text, `liveText` for small red text | 1.7 | 1.7 (shadows are Material elevation; the tab bar's side padding is 24, on iOS 40; the widget keeps the system font, Glance can't load Manrope; the filled ON-AIR badge isn't on a screen yet) |
| One scale for text, gaps and radii: in-between sizes (9, 10, 18, 20, 26, 28, 30, 36 pt text; gaps 1, 3, 5, 7, 9, 11, 13, 15, 18, 22, 26; radii 7, 9, 11, 13, 18) moved to the nearest step; new styles Heading/Display, Copy/Text, Copy/TextSmall, Numeral/DayStrong and radius `badge` | 1.7 | 1.7 (the same values; the big listening counters, the badge medals, the story video and the Threads / Facebook letters keep their own sizes) |
| Home screen widget | 1.0 | 3 (Glance; system font, widgets cannot use Manrope) |
| In the car: CarPlay / Android Auto (live stream item, Now Playing; opening the app in the car plays at once) | 1.2 | 1.2 (`MediaLibraryService` with one item, `CarLibrary`; Now Playing is the media session; trigger `android_auto`. Opening the app plays from `onGetLibraryRoot` for Android Auto, not for the system's recent/suggested queries; iOS also pushes Now Playing, Android Auto decides its own screen. Not tried in a car or the Desktop Head Unit yet) |
| Review prompt (system) | 1.0 | 3 (Play In-App Review; the iOS rules: a week, 3 days of 10+ min in 60, 120 days apart, at most 3) |
| Profil tab: sign in with Apple / Google / e‑mail code, nickname (24 h), DJ view, mute banner, hidden listeners, chat rules, sign out, delete account (chat, phase 3) | 1.3 | 1.3 (Apple through Apple's web sign-in in a browser tab, Google through Credential Manager; the system asks before signing out and deleting). Android-only fix in 1.4.1: in 1.3–1.4 supabase-kt's lifecycle callbacks hid the session while the app was in the background, so a stats upload made a new anonymous user that replaced the signed-in one (listeners signed out, stats from zero); now off, and the stats session never replaces a session kept on the phone |
| Listeners' chat (phase 4): home page section with the ticker (last four lines, fading, same emoji in a row as "🔥 ×4"), "Napiš zprávu…" opens the chat with the keyboard; chat sheet with the show on air, pinned message, day/show dividers only before the first message, merged emoji, "↓ N nových zpráv", quick emoji and an emoji panel, draft-first sign-in then auto-send, sending/failed state, muted/blocked banner; Realtime while in the foreground | 1.3 (sheet with two heights, long-press menu with the time and Kopírovat) | 1.3 (full-height bottom sheet, long-press drop-down menu with the time and Kopírovat) |
| Chat moderation and DJ invites (phase 5): press-and-hold menu with the time and show (copy, report, hide; for DJs and admins pin/unpin, delete with undo, mute 1 h / 24 h / 7 dní with undo, unmute with time left, block with confirmation), mute status of the author; DJ invite `https://slowdownradijo.cz/dj/<code>` or `slowdownradijo://dj/<code>`: who it's for, sign-in, linking, done / expired | 1.3 (universal link via Associated Domains) | 1.3 (App Link with autoVerify, needs assetlinks.json) |
| Chat v3: writing without an account (nickname with the first message, "Už máš účet? Přihlas se"), nickname change only for registered Slowriders (first change free), Profil v3 ("Staň se Slowriderem" benefits, "Jsi součástí Slowriders od …", "Tvůj Slowride" dashboard, register sheet, welcome toast), superadmin "Správa chatu" (moderators with all their shows, invite links with share/copy, unlink; admins add/remove), badge "Moderátor" | 1.3 | 1.3 (share through the system share sheet) |
| Contests (Figma "Soutěže"): the yellow home card between the player and the chat (closing asks first and is remembered on the phone and the account), the contest page (text, rules link, question A/B/C or a free answer, phone, sign-in for listeners without an account, errors, sending, sent / already entered / ended); Profil ▸ Správa ▸ Soutěže for admins and the superadmin (running contest with numbers, end early, new contest with a preview of the card, earlier contests, answers with the split, draw winners and a replacement, the winners' phone numbers with copy / call / SMS, CSV); `contest_*` and `admin_contest_*` events; 028_contests.sql | 1.3 (contest page as a large sheet, end date with the system date-and-time picker, CSV through the share sheet as a file) | 1.3 (contest page as a full-height bottom sheet, end date with the system date then time dialogs, CSV shared as text) |
| Chat replies (Figma Chat ▸ "Chat 1.4 — Odpovědi na zprávy"): swipe a message right or "Odpovědět" first in the hold menu; "Odpovídáš: jméno" bar above the field with ✕; the reply shows a one-line quote above the name joined by a curved line ("Ty" for the listener's own message, "Původní zpráva už tu není" when deleted, hidden or gone); tapping the quote jumps to the original, tints it and shows "Zpět na nejnovější"; an emoji sent while replying is a reply, not merged; home ticker "marty ↳ karolina" and "↳ tobě" in white, tapping opens the chat on that reply; `chat_reply_started`, `is_reply`; 030_chat_replies.sql | 1.4 (swipe with a light haptic tick, VoiceOver action "Odpovědět", SF Symbol arrow in the ticker) | 1.4 (swipe with a haptic tick, TalkBack action "Odpovědět", "↳" character in the ticker) |
| Profil P1 and Statistiky S1 (Figma "Explorace 1.3"): Profil laid out like a profile (large nickname, a row of numbers: listened, messages, voice messages, days; "Upravit přezdívku" and "Moje statistiky"; the three favourite shows as a photo grid); Statistiky with today and the week in a coloured card, total / place / days with the radio, the leaderboard as your place and your neighbours' times (no race, anonymous; `get_my_stats` from 026), shows with bars, everyone together | 1.3 | 1.3 (the card glow is a radial gradient, as a blur needs Android 12+) |
| Winter look (Figma "Advent ❄︎", `docs/winter.md`): from the first Sunday of Advent to Epiphany, Prague time — snow in the home header behind the content, the bauble on the logo's "O", Nastavení → Zimní vzhled (only in season); the winter launcher icon for the 1.4 release | 1.4 (plus a winter splash, with a wish on 24–26 Dec: on the first launch of the day in 1.4, on every launch from 1.5) | 1.4 (no splash of its own: the system splash shows the winter icon; themed icons keep the plain logo) |
| Statistiky 1.4 (Figma "Statistiky 1.4", 029_period_ranking.sql): the leaderboard for this week (default), this month and all time; never the number of listeners; a place only with at least `min_period_listeners` (30) ranked in the period, otherwise the listener's own time against the period before; "Ještě X min a jsi v žebříčku"; "dní v řadě" in the strip; last week's result on Monday and Tuesday; the home block shows only this week's place | 1.4 | 1.4 |
| Budík s rádiem (Figma "Budík s rádiem", `docs/radio-alarm.md`): under the sleep timer ("Budit se rádiem" / "Vzbudí tě rádio · Po–Pá 6:30"); time, days, snooze 5/10/15/20 min (at most 3×), the show at that time, a test alarm, "Uložit budík" / "Uložit změny" (only after a change) / "Vypnout budík"; "Dobré ráno" and "Odloženo" cards on home | 1.4 (AlarmKit, iOS 26+: if the app is still running at the alarm's time, the radio starts by itself with the volume rising and a "Dobré ráno" notification; otherwise a system alarm, "Pustit rádio" opens the app and plays; system snooze with a Live Activity; 1.7 fixes leftover system alarms that rang without the radio, iOS only) | 1.4 (setAlarmClock: the radio starts by itself, volume rises over 30 s, notification with Odložit / Vypnout rádio, the phone's alarm sound if the stream isn't playing within 20 s; needs "Alarms & reminders"; no full-screen wake-up) |
| Tablets (Figma "Tablety"): every page's content in a centred column at most 640 wide (600 + the 20 margins), the clouds and the tab bar edge to edge, the tabs over the column; sizes as on the phone; tablets turn every way, phones stay portrait | 1.4 (iPad as its own device family, all four orientations, so Split View and Stage Manager work; sheets are the system's centred form sheet) | 1.4 (portrait lock only below 600 dp smallest width, `configChanges` so turning keeps a recording or a sheet; bottom sheets are Material's, at most 640 wide; the menu stays a full-screen page, its content in the column) |
| Chat 1.5: the time next to each message's author ("12:45", station time, also on a merged "🔥 ×4"); today's and yesterday's dividers carry the date ("Dnes, 2. 12.", "Včera, 1. 12."); the sheet scrolls to the newest message once its rows are laid out (an iPhone 16 Pro Max opened it scrolled past the end, on an empty area) | 1.5 | 1.5 (the scroll fix isn't needed: the list starts at its end) |
| Chat reactions (031_chat_reactions.sql): one per listener per message, from the strip at the top of the hold menu (👍 ❤️ 🔥 😂 👏 😮, and "+" for the other 34 of the picker's emoji, 1.8, 043_more_reactions.sql; until then ❤️ 🔥 😂 👏 😮 🙏) or by tapping a chip under the message ("🔥 3", the listener's own one tinted red); the same again takes it back, another swaps it; the most used first, at most six, the rest as "+3" (1.8); holding a chip or tapping "+3" lists who reacted; without a chat name the nickname comes first, then the reaction; Realtime keeps the counts live; hidden listeners aren't counted; `chat_reaction` | 1.5 (VoiceOver action "Reagovat" opens the menu) | 1.5 (TalkBack action "Reagovat") |
| Feedback e-mail: an optional field "E-mail (nepovinné)" with why we ask; a registered listener with a known e-mail sees "ozveme se ti na …, e-mail tvého účtu" instead, and the app sends their session so `send-feedback` takes the e-mail from the account; the e-mail is the message's Reply-To; `feedback_sent` `email` | 1.5 | 1.5 |
| Vzkaz e-mail: after recording, the same optional field "E-mail (nepovinné)" (or "ozveme se na …, e-mail tvého účtu" for a registered listener, whose session goes along), so the station can reply to a voice message; `send-voice-message` puts it in the Reply-To; kept for the next message; `message_sent` `email` | 1.8 | 1.8 |
| Menu → Jak nás pustit (slowdownradijo.cz/jak-si-nas-pustit as a screen): DAB+ with the coverage map recoloured from the web's (`DabCoverage` imageset, `tools/listen/dab_coverage_map.py`), 14 transmitters (7 Play.cz, 7 Fiera touch; 11 until 1.6) as pins and name chips (tap → its name on the map; the two at České Budějovice and the two at Trutnov share a pin, another tap shows the second), legend; in the car, at home; links to Play.cz (web, app), TuneIn, Apple Music, Česká rádia online, Radiohub; no other app store or platform named | 1.5 (the car text names CarPlay); 14 transmitters 1.7 | 1.5 (the car text names Android Auto, `android/l10n-overrides.json`); 14 transmitters 1.7 |
| Show page and host profile (`hosts.json`, shared: texts written for the apps from slowdownradijo.cz, the same length and tone for every show and host, Czech and English): tapping a show in the programme or the show on air opens its page (photo, title, host, "Právě hraje" or "Příště dnes 20:00", the reminder bell, what it's about, "Kdy hraje" from the week's programme with the same time on several days in one line, "Kdo ho dělá" with each host); a host's profile (photo or initials, role, bio, links, their shows); `show_opened`, `host_opened` | 1.5 (a sheet with its own navigation) | 1.5 (a full-height bottom sheet; back goes back through the pages) |
| Menu → O rádiu: who we are (the web's "O nás" rewritten), contact (e-mail, phone), the operator, partners | 1.5 | 1.5 |
| Stats after signing in to another account (a second phone, the Mac): the cached numbers belonged to the device's earlier user and stayed until the next refresh; now a change of user drops them and loads the account's at once (`stats.snapshotUser`) | not released yet | not released yet |
| Mac app (`docs/mac.md`): the iOS app through Mac Catalyst ("Optimize for Mac"), one App Store app with iPhone and iPad; a desktop layout of its own: sidebar (Živě, Program, Statistiky, Vzkaz, Novinky, the shows with the bell on, profile and settings), a player bar along the bottom with the volume, the chat always as a panel on the right, no sleep timer, pages laid out for a wide window; text 15 % larger, Rádio, Zobrazení and Nápověda menus (⌘P, ⌘1–⌘5, ⌘,); the same account, stats and analytics events (`app_version` ends in `mac`) | not released yet (no Budík, widget or CarPlay on the Mac) | — (no desktop app: Android apps on ChromeOS run the tablet layout) |
| Which device plays (035_listening_devices.sql, `docs/mac.md`): a signed-in account's devices see each other over Realtime Presence on `listening:<user id>`; one plays at a time (starting on one pauses the other, stop reason `other_device`); "Hraje na tvém Macu · Pustit tady" under the player while another device plays (trigger `handoff`); `playback_handoff` | not released yet (also in the Mac's player bar) | not released yet |
| The other app: Menu → "Slow Down na Macu" (sends a link to the Mac app through the share sheet); on the Mac, a "Poslouchej i v mobilu" card on Živě (until opened or closed) and Nastavení → Ostatní → "Appka do mobilu", both opening QR codes for the App Store and Google Play; `cross_app_promo` | not released yet (the Menu row on iPhone and iPad only) | not released yet (Menu row only) |
| Pause closes the stream: pausing (the button, notification or lock screen, headphones, a call, the sleep timer, another device taking over) ends the connection to the stream instead of holding it open, so a paused radio uses no data and isn't counted as a listener on play.cz; play connects afresh to the live edge, as before | 1.7 (the player is torn down; also the Mac) | 1.7 (`player.stop()`; the notification stays, Media3 shows it for a player stopped after it was prepared; the system reports a paused radio as "none" rather than "paused", so a car display over Bluetooth may show it as stopped) |
| Editing a sent chat message (036_chat_edits.sql): the author holds their own message → "Upravit" (after "Odpovědět", only within 15 minutes of sending, not when muted or blocked); the field takes the text with an "Upravuješ zprávu" bar and ✕ above it (✕ gives back what was in the field before), the send button turns into a tick; the message then shows "· upraveno" after the time, also in the hold menu's time line; replies' quotes follow the new text (the server updates them, Realtime brings them); the previous text is kept only for the chat admins (`chat_message_edits`, not readable through the API); errors `edit_expired`, `edit_unavailable`; `chat_message_edited` | 1.7 (iPhone, iPad and Mac: the same `ChatSheetView`; VoiceOver action "Upravit") | 1.7 (TalkBack action "Upravit") |
| Síň slávy (`docs/hall-of-fame.md`, 037_hall_of_fame.sql): Posluchač and Diskutující of the month and the year (the 1st at 7:00), Rok in the Statistiky leaderboard and the gap to 1st place (within 10 %), the Síň slávy preview in Statistiky and its screen, Ocenění and the badge detail in Profil, the switch "Ukázat mě v Síni slávy", the announcement card in the chat (not a message: older versions don't see it), the badge next to the name in the chat and its sheet, the row in the home screen's chat preview, the congratulation sheet, the story as a video to save | 1.7 (Photos, PhotoKit add-only; also the Mac) | 1.7 (Gallery, MediaStore; Android 8–9 asks for storage) |

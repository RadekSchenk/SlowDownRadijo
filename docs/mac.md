# Mac app

The Mac app is the iPhone/iPad app built with **Mac Catalyst** in the
"Optimize for Mac" mode: the same target, the same code and the same bundle id
(`cz.slowdownradijo.app`), so the App Store sells it as one app with the iPhone
and iPad versions (universal purchase). Everything the app does on an iPad it
does on the Mac, with a Mac layout on top.

## Why Catalyst, not a separate macOS app

The app leans on UIKit in about forty files (the player, the account and
Google sign-in, the chat, haptics, Safari sheets, notifications). Catalyst
compiles all of it unchanged; a native macOS target would need each of those
rewritten and then kept the same twice. "Optimize for Mac" draws the app at the
Mac's own scale (not shrunk to 77 % as the iPad-scaled mode does), so text is
not tiny.

## What is different on the Mac

The Mac is a desktop channel of its own, like a music app's desktop version
next to its phone app, not the phone screen stretched. The design is in Figma
(page "Mac app", section "Mac app · návrh 3"; components in "Mac app ·
komponenty").

The window (`Views/Mac/MacShell.swift`):

* **Sidebar** on the left (`MacSidebar`): the logo; Živě, Program,
  Statistiky, Vzkaz, then Novinky (⌘1–⌘5); "Připomenu ti" with the shows
  that have the bell on and their next start (`ShowReminderStore.nextStarts`);
  at the bottom the listener ("Můj profil" opens Profil) and the gear
  (Nastavení, also ⌘,).
* **Player bar** across the bottom (`MacPlayerBar`): the song with its cover
  and the show; play/pause (the pause icon and a turning ring right away
  while it connects) and the output (AirPlay) over the show's progress; the
  app's volume (`RadioPlayerService.appVolume`) with a mute button and a
  quiet white slider (`MacVolumeSlider`). No sleep timer: on a computer it
  isn't needed.
* **Chat** always on the right (`ChatSheetView` with `isPanel`, no close
  button); it can't be closed or opened. It's where listeners do things, so
  it gets about 40 % of what the sidebar leaves, 400–560 pt
  (`MacShell.chatWidth`); the page beside it narrows.

The pages:

| Page | Mac | Phone counterpart |
|---|---|---|
| Živě (`MacLiveView`) | the show on air as a stage (its picture, blurred, as the light behind it; title, host, about, the song with the ones before it, 1.8; "Pustit rádio" and how far the show is), "Dál dnes" as a timeline of the next three shows with their bells, "Tvůj týden": today large, the week and the rank under it, beside the week's bars (`MacWeekChart`), which grow to fill the window; the contest card and the analytics question when they apply | Rádio |
| Program (`MacProgramView`) | the week's days and the day's shows, with Premiéra / Repríza where a show repeats (1.8); a chosen show's page takes their place (1.8), "‹ Program" or Esc goes back to where the list was | Pořady on the home page (with "Co dnes hrálo", 1.8, which the Mac has only as the Tracklist tab on the show's page), the show sheet |
| Statistiky | `StatsView`'s Mac branch: open, without cards, one column (1.8); today beside the chart, the numbers between two lines (total, streak, shows heard), the leaderboard with the period beside its title, then the shows as a list with their photos | Statistiky |
| Vzkaz, Novinky | the phone's pages, in a column | the same |
| Nastavení | `SettingsView`'s Mac branch: grouped cards in one column (Přehrávání, Upozornění, Vzhled a jazyk; Soukromí, Ostatní with Zpětná vazba, Jak nás pustit, O rádiu) | Menu ▸ Nastavení |
| Profil | `ProfileView` in one column (1.8): who you are, then the settings | Profil |

Nastavení, Statistiky, Program and Profil share one column (`Platform.macColumn`)
with the title at the same height, and every page hides the system's edge
effect (`macHidesTopScrollEdge`), a strip that lit up under the pointer.

Photos go through `ArtworkImage`: on the Mac each is first made exactly as big
as it is drawn. Left to the system, a 1600 px photo in a 48 pt row was grainy.

Elsewhere:

| | iPhone / iPad | Mac |
|---|---|---|
| Text | Dynamic Type, capped at XXXL | every Manrope text 15 % larger (`Theme.Typography.Manrope.scale`): the Mac has no Dynamic Type setting |
| Menu pill / ON-AIR header (`AppHeaderView`) | on every tab | not shown: the sidebar and the menu bar do its work |
| Menu bar | — | **Rádio → Pustit / Pozastavit rádio** (⌘P); **Zobrazení → Živě, Program, Statistiky, Vzkaz, Novinky** (⌘1–⌘5) ; **Nápověda → Jak nás pustit, O rádiu, Zpětná vazba**; no New / Print (`MacCommands` in `App/MacApp.swift`) |
| Window | — | no title text, at least 1280 × 760 (`.macWindowStyle()`): sidebar, page and chat side by side; a page narrower than its content shows fewer "Dál dnes" cards |
| Show reminders | notification "Právě začíná" with "Poslouchat" | the same, as a macOS notification; when notifications are off, the toast names System Settings and its button opens the app's entry under Notifications there |
| Launch | the system launch screen, then `SplashScreenView` | no system launch screen: `SplashScreenView` shows the bare wordmark (`BrandLogo`), larger, without the purple slab; once per launch, not when the window is opened again from the Dock (the radio keeps playing with the window closed) |
| Sleep timer | in the player | not offered |
| Budík s rádiem | iOS 26+ (AlarmKit) | not offered: AlarmKit doesn't exist on the Mac (`RadioAlarmStore.isSupported` is false) |
| Home Screen widget, CarPlay | yes | no (the widget extension is iOS only: `platformFilter: iOS`) |
| Media keys, Control Center's Now Playing | lock screen | yes, the same `MPRemoteCommandCenter` |

Code that differs uses `Platform.isMac` (Theme.swift) or
`#if targetEnvironment(macCatalyst)`. Analytics: the same events; the page
views are the same screens (Živě counts as `home`, Program as `program`), the
chat panel counts as the `chat` screen once per launch (no `chat_opened`:
nothing opens it).

## Signing in and stats across devices

Nothing Mac-specific: the account and the listening stats are the same
Supabase project and functions. Signing in on the Mac with the same Apple ID,
Google account or e-mail as on the phone opens the same account, and
Statistiky shows the same numbers (`get_my_stats` sums every device). Listening
on the Mac adds to them.

* The Mac's `app_version` in the stats ends in `mac` (as Android's ends in
  `android`); `backend/supabase/sql/034_mac_platform.sql` counts those
  registrations as platform `mac`.
* PostHog tells the Mac apart by `$os` = `macOS` (posthog-ios sets it for
  Catalyst).

## Which device plays ("Hraje na tvém Macu")

Every device signed in to the same account (iPhone, iPad, Mac, Android)
joins the private Realtime channel `listening:<user id>`
(`backend/supabase/sql/035_listening_devices.sql`) and shows itself with
Presence: a random device id, its kind (`iphone`, `ipad`, `mac`,
`android_phone`, `android_tablet`) and, while the radio plays, since when.
Nothing is stored.

* **One device plays.** A device that sees another start after it pauses
  (stop reason `other_device`). After a phone call the radio doesn't come
  back if another device took over meanwhile.
* **"Hraje na tvém Macu · Pustit tady"** under the phone's player (and in the
  Mac's player bar) while another device plays and this one doesn't. "Pustit
  tady" (trigger `handoff`), or just play, moves the radio here.
* Joined while the app is in front or the radio plays; anonymous users (one
  device anyway) aren't. Code: `ListeningDevicesService.swift`,
  `PlayingElsewhereView.swift`; Android `player/ListeningDevices.kt`.
* PostHog: `playback_handoff` (`from`, `to`, `source`: `banner` / `play`).

## Before the first Mac release

1. **Apple Developer account:** the App ID `cz.slowdownradijo.app` already has
   Sign in with Apple and Associated Domains; Xcode's automatic signing makes
   the Mac Catalyst provisioning profile on the first signed Mac build (Xcode →
   the SlowDownRadijo target → Signing, destination "My Mac").
2. **App Store Connect:** add the macOS platform to the existing app, Mac
   screenshots (at least 1280 × 800), the Mac's age rating and privacy answers
   are shared with iOS.
3. **Google sign-in:** the iOS OAuth client works for Catalyst; try it on a
   signed build.
4. **Supabase:** run `034_mac_platform.sql`.
5. Archive with destination "Any Mac (Mac Catalyst)" and upload like the iOS
   build.

## Running it locally

Xcode → scheme SlowDownRadijo → destination **My Mac (Mac Catalyst)** → Run.
From the command line, unsigned:

```bash
xcodebuild -project SlowDownRadijo.xcodeproj -scheme SlowDownRadijo -destination 'platform=macOS,variant=Mac Catalyst' CODE_SIGNING_ALLOWED=NO build
```

An unsigned or ad-hoc signed build runs, but Sign in with Apple, Google and
the keychain (staying signed in) need Xcode's signing with the team. To test
signing in from the command line, build it signed (Xcode must be signed in to
the team's account):

```bash
xcodebuild -project SlowDownRadijo.xcodeproj -scheme SlowDownRadijo -destination 'platform=macOS,variant=Mac Catalyst' -allowProvisioningUpdates build
```

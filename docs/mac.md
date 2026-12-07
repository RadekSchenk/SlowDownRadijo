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
  and the show; play/pause with the sleep timer and the output (AirPlay) over
  the show's progress; the app's volume (`RadioPlayerService.appVolume`) and
  the Chat button.
* **Chat** as a panel on the right (`ChatSheetView` with `onClose`), opened
  and closed with the Chat button or ⌘J; it stays open from page to page and
  between launches.

The pages:

| Page | Mac | Phone counterpart |
|---|---|---|
| Živě (`MacLiveView`) | the show on air as an open hero (photo, title, host, about; no buttons: the bar plays), "Dál dnes" as cards, "Tvůj týden" with the week's chart (`MacWeekChart`); the contest card and the analytics question when they apply | Rádio |
| Program (`MacProgramView`) | the week's days, the day's shows on the left, the chosen show's page on the right | Pořady on the home page, the show sheet |
| Statistiky | `StatsView`'s Mac branch: open, without cards; today beside the chart, the numbers between two lines (plus the number of shows heard), the leaderboard beside the shows | Statistiky |
| Vzkaz, Novinky | the phone's pages, in a column | the same |
| Nastavení | `SettingsView`'s Mac branch: grouped cards in two columns (Přehrávání, Upozornění, Vzhled a jazyk; Soukromí, Ostatní with Zpětná vazba, Jak nás pustit, O rádiu) | Menu ▸ Nastavení |
| Profil | `ProfileView` in two columns: who you are on the left, the settings on the right | Profil |

Elsewhere:

| | iPhone / iPad | Mac |
|---|---|---|
| Text | Dynamic Type, capped at XXXL | every Manrope text 15 % larger (`Theme.Typography.Manrope.scale`): the Mac has no Dynamic Type setting |
| Menu pill / ON-AIR header (`AppHeaderView`) | on every tab | not shown: the sidebar and the menu bar do its work |
| Menu bar | — | **Rádio → Pustit / Pozastavit rádio** (⌘P); **Zobrazení → Živě, Program, Statistiky, Vzkaz, Novinky** (⌘1–⌘5) and **Chat** (⌘J); **Nápověda → Jak nás pustit, O rádiu, Zpětná vazba**; no New / Print (`MacCommands` in `App/MacApp.swift`) |
| Window | — | no title text, at least 1040 × 700 (`.macWindowStyle()`) |
| Show reminders | notification "Právě začíná" with "Poslouchat" | the same, as a macOS notification |
| Budík s rádiem | iOS 26+ (AlarmKit) | not offered: AlarmKit doesn't exist on the Mac (`RadioAlarmStore.isSupported` is false) |
| Home Screen widget, CarPlay | yes | no (the widget extension is iOS only: `platformFilter: iOS`) |
| Media keys, Control Center's Now Playing | lock screen | yes, the same `MPRemoteCommandCenter` |

Code that differs uses `Platform.isMac` (Theme.swift) or
`#if targetEnvironment(macCatalyst)`. Analytics: the same events; the page
views are the same screens (Živě counts as `home`, Program as `program`), the
chat panel sends `chat_opened` with the source `mac_player_bar`,
`mac_shortcut` or `invite`.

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
the keychain (staying signed in) need Xcode's signing with the team.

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

| | iPhone / iPad | Mac |
|---|---|---|
| Navigation | bottom tab bar | sidebar on the left (`Views/Mac/MacSidebar.swift`): Rádio, Statistiky, Vzkaz, Profil; at the bottom the show on air with play/pause, so the radio can be stopped from any page |
| Text | Dynamic Type, capped at XXXL | every Manrope text 15 % larger (`Theme.Typography.Manrope.scale`): the Mac has no Dynamic Type setting |
| Content column | 640 | 720 (`Theme.Layout.contentColumnWidth`) |
| Large sheets (Menu, chat, show page, contest) | sheet / form sheet | page-sized sheet (`.macLargeSheet()`) |
| Menu bar | — | **Rádio → Pustit / Pozastavit rádio** (⌘P); **Zobrazení → Rádio, Statistiky, Vzkaz, Profil** (⌘1–⌘4); no New / Print (`MacCommands` in `App/MacApp.swift`) |
| Window | — | no title text, at least 860 × 640 (`.macWindowStyle()`) |
| Budík s rádiem | iOS 26+ (AlarmKit) | not offered: AlarmKit doesn't exist on the Mac (`RadioAlarmStore.isSupported` is false) |
| Home Screen widget, CarPlay | yes | no (the widget extension is iOS only: `platformFilter: iOS`) |
| Media keys, Control Center's Now Playing | lock screen | yes, the same `MPRemoteCommandCenter` |

Code that differs uses `Platform.isMac` (Theme.swift) or
`#if targetEnvironment(macCatalyst)`.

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

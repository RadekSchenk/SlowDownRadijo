# Tracklist listener

A Mac program that listens to the live stream and recognises the songs with
ShazamKit. `listen` only writes a local log; `run` also sends the songs to
Supabase (`recognized_tracks`), where the apps' Tracklist (1.8) reads them.

Why: since 9 December 2026 the stream's `StreamTitle` is empty, and before that
most hosted shows sent only the show's name for the whole hour.

## Once: the App ID

In Apple Developer (team 9W8BX34TJH) ▸ Identifiers, register the App ID
`cz.slowdownradijo.tracklist` (explicit) with **App Services ▸ ShazamKit** on.
Without it every attempt ends with `HTTP 401`.

The stream's address comes from the server (`stream_addresses()`, 045), asked for at every
connection; without an answer it is `stream.slowdownradijo.cz`.

## Build and run

```
xcodegen
xcodebuild -project TracklistListener.xcodeproj -scheme TracklistListener -configuration Release \
  -derivedDataPath build -allowProvisioningUpdates build
APP=build/Build/Products/Release/TracklistListener.app/Contents/MacOS/TracklistListener
$APP selftest
$APP match song.m4a             # a known recording, checks the whole path
$APP listen build/log.jsonl 60      # minutes; without it, until stopped
$APP report build/log.jsonl
$APP run build/log.jsonl key.txt    # listens and uploads; the file holds the write key
$APP rows build/log.jsonl           # a log's songs as rows for recognized_tracks
python3 fill_artwork.py rows.json rows-full.json   # covers and links for an older log
```

It tries the last 11 seconds of sound every 15 seconds. A song needs two
matches to get into the tracklist (`Sources/Tracklist.swift`). The report's
percentage is the share of attempts with any match, so talking lowers it.

## For good, on a Mac that stays on

`./install.sh` copies the built app to `~/Library/Application Support/SlowDownTracklist/`
and starts it with the LaunchAgent `cz.slowdownradijo.tracklist`: at login, and
again whenever it ends. Beside it are `key.txt` (the write key, readable only by
its owner; its SHA-256 is in `tracklist_writers`), `log.jsonl` and `output.txt`.
Runs since 21 December 2026 on Radek's Mac. The Mac must be on, logged in and
online; idle sleep is held off, a closed lid is not. The app is signed for
development: build and install again before the profile ends (21 December 2027).

```
launchctl print gui/$UID/cz.slowdownradijo.tracklist | grep state    # is it running
launchctl bootout gui/$UID/cz.slowdownradijo.tracklist               # stop it
```

A new Mac or a lost key: `openssl rand -hex 32 > key.txt` (chmod 600), its
SHA-256 into `tracklist_writers`, and delete the old row there.

#!/bin/zsh
# Runs the listener for good on this Mac: copies the built app out of the
# repository and starts it with a LaunchAgent (at login, and again if it ends).
# The write key must already be in $HOME_DIR/key.txt (README.md).
set -e
cd "${0:A:h}"
HOME_DIR="$HOME/Library/Application Support/SlowDownTracklist"
LABEL=cz.slowdownradijo.tracklist
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
[[ -s "$HOME_DIR/key.txt" ]] || { echo "missing $HOME_DIR/key.txt"; exit 1; }
launchctl bootout "gui/$UID/$LABEL" 2>/dev/null && sleep 2 || true
rm -rf "$HOME_DIR/TracklistListener.app"
cp -R build/Build/Products/Release/TracklistListener.app "$HOME_DIR/"
cat > "$PLIST" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$HOME_DIR/TracklistListener.app/Contents/MacOS/TracklistListener</string>
    <string>run</string>
    <string>$HOME_DIR/log.jsonl</string>
    <string>$HOME_DIR/key.txt</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>30</integer>
  <key>StandardOutPath</key><string>$HOME_DIR/output.txt</string>
  <key>StandardErrorPath</key><string>$HOME_DIR/output.txt</string>
</dict></plist>
P
plutil -lint "$PLIST"
launchctl bootstrap "gui/$UID" "$PLIST"

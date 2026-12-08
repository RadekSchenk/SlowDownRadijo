#!/bin/bash
# Builds the app for the App Store and uploads it to App Store Connect,
# where it shows up in TestFlight after a few minutes of processing.
#
# Run on a Mac with Xcode signed in (Settings → Accounts) to an Apple ID
# in the Slow Down Radio s.r.o. team:
#
#   tools/release/upload.sh          # iPhone and iPad
#   tools/release/upload.sh --mac    # the Mac app (Mac Catalyst, docs/mac.md)
#   tools/release/upload.sh --all    # both, with the same build number
#
# The version shown in the App Store is MARKETING_VERSION in project.yml;
# the build number is the time of the build (yymmddHHMM), so every upload
# gets a new, higher one without anything to edit. iOS and the Mac are one
# app in App Store Connect, each platform with its own builds.
set -euo pipefail
cd "$(dirname "$0")/../.."

PLATFORMS=(ios)
case "${1:-}" in
  --mac) PLATFORMS=(mac) ;;
  --all) PLATFORMS=(ios mac) ;;
  "") ;;
  *) echo "Usage: $0 [--mac|--all]"; exit 2 ;;
esac

BUILD_NUMBER=$(date +%y%m%d%H%M)

xcodegen generate

for PLATFORM in "${PLATFORMS[@]}"; do
  if [ "${PLATFORM}" = mac ]; then
    DESTINATION='generic/platform=macOS,variant=Mac Catalyst'
    NAME="Mac"
  else
    DESTINATION='generic/platform=iOS'
    NAME="iOS"
  fi
  ARCHIVE="build/SlowDownRadijo-${PLATFORM}.xcarchive"
  rm -rf "${ARCHIVE}" "build/export-${PLATFORM}"

  echo "▶ Archiving the ${NAME} build ${BUILD_NUMBER}…"
  xcodebuild archive \
    -project SlowDownRadijo.xcodeproj \
    -scheme SlowDownRadijo \
    -configuration Release \
    -destination "${DESTINATION}" \
    -archivePath "${ARCHIVE}" \
    -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="${BUILD_NUMBER}" \
    | grep -E "error:|warning: .*signing|\*\* ARCHIVE" || true
  test -d "${ARCHIVE}" || { echo "✗ ${NAME} archive failed — run without the grep to see why."; exit 1; }

  echo "▶ Uploading the ${NAME} build to App Store Connect…"
  xcodebuild -exportArchive \
    -archivePath "${ARCHIVE}" \
    -exportOptionsPlist tools/release/ExportOptions.plist \
    -exportPath "build/export-${PLATFORM}" \
    -allowProvisioningUpdates

  echo "✓ ${NAME} build ${BUILD_NUMBER} uploaded. It appears in App Store Connect → TestFlight once processed (usually 5–15 min)."
done

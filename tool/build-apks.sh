#!/usr/bin/env bash
# Builds the two Android APKs to share with testers, into build/apks/:
#
#   dashcam-replay-<version>-arm64.apk      ~18 MB, almost every phone since 2017
#   dashcam-replay-<version>-universal.apk  ~49 MB, also old 32-bit phones,
#                                           Chromebooks and emulators
#
# Share the arm64 one by default; if a phone says "App not installed", send
# the universal one.
#
# Why not `flutter build apk --split-per-abi`? It adds 1000/2000/4000 to the
# build number of each APK, so a phone that installed the arm64 APK (build
# 2004) would refuse the universal one (build 4) as a "downgrade".
# `--target-platform` keeps the normal build number.
#
# Usage (Git Bash, from the project folder):  tool/build-apks.sh
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(grep '^version:' pubspec.yaml | cut -d' ' -f2)   # e.g. 0.4.0+4
name=${version%%+*}                                        # e.g. 0.4.0
defines=(
  --dart-define=APP_VERSION="$version"
  --dart-define=GIT_COMMIT="$(git rev-parse HEAD)"
  --dart-define=BUILD_DATE="$(date -u +%Y-%m-%d)"
)
out=build/apks
mkdir -p "$out"

echo "== arm64 APK ($version)"
flutter build apk --release --target-platform android-arm64 "${defines[@]}"
cp build/app/outputs/flutter-apk/app-release.apk "$out/dashcam-replay-$name-arm64.apk"

echo "== universal APK ($version)"
flutter build apk --release "${defines[@]}"
cp build/app/outputs/flutter-apk/app-release.apk "$out/dashcam-replay-$name-universal.apk"

if [ -n "$(git status --porcelain)" ]; then
  echo "Note: uncommitted changes are included; the commit shown in the app is HEAD."
fi
ls -l "$out"/dashcam-replay-"$name"-*.apk

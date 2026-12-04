# Dashcam Replay

A dashcam app that continuously records the camera into a rolling buffer (2 minutes by default) and lets you instantly replay the last 15s, 30s, 1m or 1m50, while recording keeps running.

Built with Flutter for Android, iOS and the web. The pink crossed-katanas mark is a wink to the *Contours O Katana* salon, where the idea came from.

## Status

Phase 1 (prototype, pure Dart):
- Full-screen live preview (portrait and landscape) with REC indicator and buffer counter
- Continuous recording in 5s segments into a ring buffer
- Time buttons (15s, 30s, 1m, 1m50). By default they **save a clip** of the last N seconds while the live view continues; a setting switches them to **open replay** instead
- Saved clips screen (play, delete); clips persist on phones, browser keeps them until the tab closes
- Replay screen with timeline, ±5s, pause, slow motion, back to live

Phase 2: gapless recording.
- Android: native Kotlin recorder (Camera2 + MediaCodec), cutting MP4 segments on keyframes without ever stopping the encoder (`android/app/src/main/kotlin/.../GaplessRecorder.kt`)
- Browser: two MediaRecorders overlapping by 0.5s
- iPhone: still the camera plugin (small gap at each switch) until Phase 4 (0.6.0)

Tester feedback round 1:
- Fixed the very zoomed preview in phone browsers (iPhone)
- Optional sound recording (Settings > Record sound, off by default)
- Switch camera button (back / front), remembered
- Zoom buttons 1x / 2x, plus 0.5x where the camera has an ultra-wide lens (Android)

Phase 3: everyday use.
- Android keeps recording in the background and with the screen off (foreground service with a "recording" notification and a Stop button); swiping the app away quits
- Export a clip as one video: Android gallery (Movies/Dashcam Replay), browser download or share sheet
- Settings: buffer length (2 / 5 / 10 min), quality (720p / 1080p), always landscape, keep screen on
- Dark launch screen, replay timeline can be dragged, a new file starts when the phone is rotated
- Auto-start when charging is not possible for apps on recent Android; use the phone's automations (Samsung Modes and Routines, Tasker...) to open the app, it starts recording by itself

0.4.0:
- French translation: the app follows the phone language (English or French), Settings > Language can force one; the Android recording notification is translated too
- Clear message when the camera permission is refused
- iPhone test build without a Mac: manual GitHub workflow that builds an unsigned .ipa, installed with Sideloadly (see the user manual)

0.5.0: automatic detection.
- Watch mode (Android): the phone watches a scene and saves each visit by itself when something moves (10 s before, as long as it moves, 30 s after), with a motion meter, a detection zone, thumbnails, sensitivity and timing settings. Started for a tester filming tortoises
- Shock detection (phone apps): a shock or a hard brake saves 30 s before and after
- Longer buffer on phones: 30 minutes and 1 hour
- Only the newest 50 automatic clips are kept; no new automatic clip below 500 MB free

0.5.1: Watch mode, easier to set up.
- A **Start watching** button (with a 10 s countdown) so the phone can be positioned without false visits; **Stop watching** to move it again
- Watch mode has its own settings, suited to slow animals: buffer 5 min, 30 s kept before, 2 min after the last motion, clips up to 10 min; a still visitor takes ~5 min to blend into the scene

0.5.2: fewer false visits, and numbers to tune with.
- **Ignore wind** (on by default): cells that keep flickering (leaves, grass) are ignored, and only one moving blob counts, not scattered spots
- **Detection log** (Settings): each visit with how long it moved and how strong it was, plus what was ignored (wind, small movements, light changes), grouped per minute; **Copy** to send it in a message

0.6.0 (Phase 4): the iPhone app gets its own recorder.
- Native iPhone recorder (Swift, AVFoundation): gapless 5 s files, like Android, behind the same Dart interface
- **Watch mode on iPhone** (app on screen), with the wind filter and the detection log
- Export a clip to **Photos**
- Safety net: Settings > Recording > New iPhone recorder (on by default) switches back to the classic recorder; it switches by itself if the new one fails or crashes

## Documentation

- [docs/architecture.md](docs/architecture.md): how the app works, for maintainers (diagrams, recipes for new features)
- [docs/user-manual.md](docs/user-manual.md): using the app and running it on Android, in a browser, on iPhone, in the emulator ([French version](docs/user-manual.fr.md))

## Run

```
flutter pub get
flutter run -d chrome      # browser, uses the webcam
flutter run                # connected Android device or emulator
flutter test               # unit tests
flutter test tool/generate_icons_test.dart   # regenerate app icons from the mark
```

To share the Android app with testers, `tool/build-apks.sh` (Git Bash) builds `build/apks/dashcam-replay-<version>-arm64.apk` (~18 MB, almost every phone) and `-universal.apk` (~49 MB, fallback for old phones).

Settings > About shows the version, commit and build date. The GitHub deployment passes them with `--dart-define` (see `.github/workflows/deploy-web.yml`); a local build without them shows "Built locally". To set them locally (bash):

```
flutter build apk --dart-define=APP_VERSION=$(grep '^version:' pubspec.yaml | cut -d' ' -f2) \
  --dart-define=GIT_COMMIT=$(git rev-parse HEAD) --dart-define=BUILD_DATE=$(date -u +%Y-%m-%d)
```

## Code layout

| Folder | Content |
|---|---|
| `lib/recording/` | Segment recorder, ring buffer, Dart side of the native Android recorder |
| `lib/clips/` | Saving, listing and exporting clips (`export/`: WebM and MP4 joiners for the browser) |
| `lib/detection/` | Automatic clips: event recorder (before/after/cut) and detection controller (motion, shocks) |
| `lib/settings/` | User settings (time buttons, detection, sound, camera, buffer, quality, display, language) |
| `lib/l10n/` | Translations: `app_en.arb`, `app_fr.arb` (code generated by `flutter gen-l10n`) |
| `lib/replay/` | Replay controller (plays segments in sequence) |
| `lib/platform/` | Phone vs browser differences (files vs blob URLs, how segments are recorded) |
| `lib/ui/` | Live and replay screens, HUD widgets |

# Dashcam Replay — User manual

How to use the app, and how to run it in each environment: on an Android
phone, in a browser, on an iPhone, in the Android emulator, and from the
source code.

Version described: 0.5.1. *Version française : [user-manual.fr.md](user-manual.fr.md).*

---

## Contents

1. [What the app does](#1-what-the-app-does)
2. [Using the app](#2-using-the-app)
3. [Running it: which option for which device](#3-running-it-which-option-for-which-device)
4. [Android phone (APK)](#4-android-phone-apk)
5. [Browser (computer or phone)](#5-browser-computer-or-phone)
6. [iPhone](#6-iphone)
7. [For developers: from the source code](#7-for-developers-from-the-source-code)
8. [Android emulator](#8-android-emulator)
9. [Publishing](#9-publishing)
10. [Troubleshooting](#10-troubleshooting)

---

## 1. What the app does

Dashcam Replay turns a phone into a dashcam. It films continuously but only
keeps the **last few minutes** (2 by default), so storage never fills up.
When something happens, tap **15s, 30s, 1m or 1m50** to keep that moment as
a clip. Recording continues while you do.

It can also save clips **by itself** (0.5.0):
- **Watch mode** (Android, iPhone app): the phone watches a scene and saves each
  "visit" when something moves: animals in the garden (it started with a
  tester filming tortoises), birds at a feeder, a pet, a door.
- **Shock detection** (phone apps): in the car, a shock or a hard brake
  saves the 30 seconds before and after.

---

## 2. Using the app

### The live screen

```text
┌─────────────────────────────────────────────┐
│ ● REC 🎤   Buffer 1:42 / 2:00   14:31  🎞  ⚙ │  ← status, clips, settings
│                                             │
│                camera view                  │
│                                       [2×]  │  ← zoom (if available)
│                                       [1×]  │
│                                       [⟲]   │  ← switch camera
│ [⤓ 15s] [⤓ 30s] [⤓ 1m] [⤓ 1m50]       (✂)   │  ← time buttons, logo
└▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬───────────────────────────┘  ← buffer filling up
```

- **REC** shows that recording is running; the **microphone** icon appears
  when sound is recorded too.
- **Buffer 1:42 / 2:00**: how far back you can go right now. It fills up
  during the first minutes.
- **Time buttons**: keep the last 15 s, 30 s, 1 min or 1 min 50 s as a clip
  (a confirmation appears at the top). A button stays grey until the buffer
  holds that much video. Saving takes up to 5 seconds (the piece being
  recorded is included).
- **🎞 Saved clips** (with the number of clips), **⚙ Settings**.
- **Zoom** (0.5×, 1×, 2×) and **camera switch** appear only when the device
  supports them.

### Saved clips

Tap the clips icon. For each clip:
- **tap the clip** to watch it (pause, ±5 s, slow motion, drag the timeline);
- **⤓ Export video**:
  - Android: saved in the gallery, folder **Movies/Dashcam Replay**;
  - browser on a computer: **Download**;
  - browser on a phone: **Share / Save video** (on iPhone, choose
    "Save video" to put it in Photos);
- **🗑 Delete**.

In the browser, clips are kept only until the tab is closed or reloaded:
export the ones you want to keep.

### Replay mode

In Settings, "Time buttons" can be switched to **Open replay**: a time
button then shows the past seconds on screen right away (recording continues
underneath). Tap **Live** to come back.

### Settings

| Setting | What it does |
|---|---|
| Time buttons | Save a clip (default) or open replay |
| Automatic detection | Off (default), when something moves (Watch mode, Android and iPhone app), or on a shock (car). See below |
| Buffer length | 2, 5, 10, 30 minutes or 1 hour of history (browser: up to 10 minutes). 1 hour in 720p uses about 1.8 GB |
| Video quality | 720p (default) or 1080p: sharper, but bigger files and a warmer phone |
| Record sound | Off by default (it also records passengers). The microphone permission is asked the first time |
| Always landscape | For a phone mounted sideways (phone app only) |
| Keep screen on | The screen stays on while recording (on by default) |
| Language | Phone language (default), English or Français |
| About | Version and commit (tap to see the code), the salon's Instagram |

### Watch mode: saving each visit automatically (Android, iPhone app)

For a scene where something only happens from time to time: animals in the
garden, birds at a feeder, a pet, a door.

1. Put the phone on a stand, **plugged in**, pointed at the scene.
2. Settings → Automatic detection → **When something moves**.
3. Optional: **Detection zone** → drag a rectangle over the area to watch
   (e.g. the ground in front of a shelter); motion elsewhere (trees, sky,
   a road) is ignored.
4. Back on the live screen, the app records but **doesn't detect yet**
   ("Not watching yet"): take your time to position the phone. The small
   meter shows how much of the image changes right now (the white tick is
   the threshold): when the phone is still and the scene is calm, it should
   stay well below the tick.
5. Tap **Start watching**. A 10-second countdown lets you step back (so
   your hand isn't the first "visit"), then the pill shows **Watching**.
   When something moves past the threshold, **Visit in progress** appears.
6. To move the phone again, tap **Stop watching** (no false visits), then
   **Start watching** again. When the app is reopened, it always starts in
   "Not watching yet".

Each visit becomes a clip by itself:

```text
  30 s before     the visitor moves        2 min after the last motion
 |<---------->|------------------------|<-------------------------->|
 [============================ one clip ============================]
```

| Setting | Default | Meaning |
|---|---|---|
| Sensitivity | Medium | Higher catches smaller or slower visitors, but also wind and shadows |
| Kept before the detection | 30 s (10 s, 1 min) | Taken from the buffer: the clip shows the visitor arriving |
| Kept after the last motion | 2 min (30 s, 1 min, 5 min) | Recording goes on while it moves; a pause stays in the same clip |
| Maximum clip length | 10 min (5, 20 min) | A longer visit is split into several clips |
| Detection zone | Whole image | Only motion inside the rectangle counts |
| Ignore wind | On | Leaves and grass that flicker, and small scattered movements, don't count: an animal is one moving blob |
| Buffer length | 5 min | Watch mode has its own buffer length, separate from the car one: each mode remembers its own |

The defaults suit slow animals like tortoises: they arrive slowly and stop
often without leaving.

Good to know:
- A visitor that stays perfectly still for about **5 minutes** becomes
  "part of the scene"; the visit then ends 2 minutes later. When it moves
  again, a new visit starts.
- When the whole image changes at once (a cloud, a light turned on), it is
  not counted as a visit.
- Automatic clips show a thumbnail of the moment of detection in the clip
  list. Only the **50** most recent automatic clips are kept; clips saved
  with the time buttons are never deleted.
- If the phone has less than 500 MB free, no new automatic clip is saved (a
  message says so).
- The notification shows the number of visits ("Watching · 3 visits").
- Long press on the **Watching** pill to simulate a detection (to try it).
- Phones see poorly at night without light.
- Some older phones can't analyse the image while recording: a message
  says so, and recording continues normally.
- **iPhone:** iOS stops the camera when the app leaves the screen or the
  screen locks, so keep the app open with **Keep screen on** (and the phone
  plugged in). An Android phone can watch with the screen off.
- On the meter, a faint bar behind the coloured one is movement the wind
  filter ignores.

#### Adjusting the settings with the detection log

Settings → Automatic detection → **Detection log** lists what happened,
newest first:

| Line | What it tells you |
|---|---|
| Watching started | the settings in use |
| Visit · moved for 0:45 | a clip was saved; *Peak 3.2 % · threshold 1 %* says how clearly it was seen |
| Ignored as wind (23×) | in that minute, movement that the wind filter didn't count |
| Small movement, below the threshold (4×) | something moved, but too little to count |
| Light change ignored | a cloud or a lamp changed the whole image |

How to read it:
- **A visitor was missed** (you saw it, no clip): look at the lines at
  that time. *Small movement* with a peak close to the threshold → set the
  sensitivity to **High**. *Ignored as wind* while there was no wind →
  turn **Ignore wind** off.
- **Too many empty clips**: if their *peak* is just above the threshold,
  set the sensitivity to **Low**, or draw a **detection zone** away from
  the moving plants.

The **Copy** button (top right) copies the whole log as text: paste it in
a message to whoever helps you set up the app. The log keeps the last 300
lines; the bin icon clears it.

### Shock detection (car)

Settings → Automatic detection → **On a shock (car)**. A shock or a hard
brake saves 30 s before and 30 s after (more if shocks continue). The
sensitivity setting chooses the force: Low ≈ 3 g, Medium ≈ 2 g, High ≈ 1.5 g
(High may also catch potholes and speed bumps). The phone must be firmly
mounted, or a phone falling from its holder will count as a shock.

### Recording in the background (Android)

On Android, recording continues when you switch to another app (GPS, music)
or turn the screen off. A notification **"Dashcam Replay is recording"**
stays visible:
- **tap it** to come back to the app;
- **Stop recording** stops it (the app then shows "Recording stopped" with a
  **Start recording** button; the buffer is kept, so you can still save a
  clip);
- **swiping the app away** from the recent apps quits it completely.

In the browser and on iPhone, the page must stay on screen to record.

### Tips for the car

- Mount the phone so the camera sees the road, and plug it in: video
  recording uses a lot of battery.
- To start recording automatically when you get in the car, use your phone's
  automations to **open the app** when it connects to the car's Bluetooth or
  charger (Samsung Modes and Routines, Google driving mode, Tasker...). The
  app starts recording as soon as it opens.
- If recording stops by itself after a while, your phone's battery saver may
  be closing it: in Android settings, set the app's battery usage to
  "Unrestricted".

---

## 3. Running it: which option for which device

```mermaid
flowchart TD
  Q{What do you have?}
  Q -->|Android phone| A[Install the APK<br/>section 4]
  Q -->|Computer| W[Open the website<br/>section 5]
  Q -->|iPhone| I[Open the website in Safari<br/>section 6]
  Q -->|Developer PC| D[Run from source<br/>section 7]
  D --> E[Android emulator<br/>section 8]
  D --> C[Chrome / Edge]
  D --> P[Connected Android phone]
```

| Environment | Best for | Background recording | Clips kept after closing |
|---|---|---|---|
| Android app (APK) | real use in the car, Watch mode | ✅ | ✅ |
| Browser on a computer | trying it with a webcam | ❌ | ❌ |
| Browser on a phone | quick test, iPhone users | ❌ | ❌ |
| Android emulator | development and tests | ✅ | ✅ |

---

## 4. Android phone (APK)

The APK is the Android app file. It's not on the Play Store yet, so it is
installed by hand ("sideloading").

1. Get the APK (built in section 7, in `build/apks/`). There are two:
   - `dashcam-replay-<version>-arm64.apk` (~18 MB): use this one, it works
     on almost every phone made since 2017;
   - `dashcam-replay-<version>-universal.apk` (~49 MB): only if the phone
     says **App not installed** with the first one (old 32-bit phones).
     Nobody needs to know their phone's processor.
2. Copy it to the phone: USB cable, Google Drive, or by sending it to
   yourself (email, WhatsApp...).
3. Open it on the phone. Android asks to allow **installing unknown apps**
   for the app you opened it from (Files, Drive, Chrome...): allow it.
4. Tap **Install**, then **Open**.
5. Allow the **camera** (required), **notifications** (to see the
   recording notification) and, if you turn sound on, the **microphone**.

**Updating:** install the new APK over the old one; clips and settings are
kept. Android refuses an APK with a lower build number than the installed
one. If it says the app is "signed differently", uninstall the old one first
(this deletes its clips: export them before).

Requires Android 7.0 or later. Background recording and the 0.5× zoom work
best on Android 11+.

---

## 5. Browser (computer or phone)

Open **https://messan.github.io/dashcam-replay/** and allow the camera (and
the microphone if you turn sound on in Settings).

- **Recommended:** Chrome or Edge (computer or Android), Safari on iPhone.
- **HTTPS is required** for the camera: the official site uses it. A local
  copy works on `http://localhost` only.
- **Keep the tab visible:** browsers pause the camera of hidden tabs.
- **Memory:** the video is kept in the browser's memory (about 20 MB per
  minute in 720p). Prefer a 2-minute buffer on phones.
- **Clips disappear** when the tab is closed or reloaded: export them.
- No automatic detection in the browser.
- The site updates automatically when a new version is published; reload the
  page to get it (Settings > About shows the version and commit).

**Add to the home screen** (works like an app): Chrome menu → "Add to home
screen" / "Install app"; Safari → Share → "Add to Home Screen".

---

## 6. iPhone

Today the iPhone version is the **website** (section 5) in **Safari**:

1. Open https://messan.github.io/dashcam-replay/ in Safari.
2. Allow the camera.
3. Optionally: Share → **Add to Home Screen** to open it like an app.
4. To keep a clip: Saved clips → ⤓ → **Share / Save video** → **Save
   video** (it goes to Photos).

Limits: Safari stops the camera when the screen locks or Safari goes to the
background (recording restarts by itself when you come back, but the time
in between is not recorded). Zoom 2× works on recent iOS; 0.5× is not
available yet.

### Test version of the iPhone app (without a Mac)

The app can also be installed as a real iPhone app for testing. Since
0.6.0 it has its own recorder, like the Android app: no gap between files,
**Watch mode**, shock detection, and clips exported to **Photos**. It
records only while the app is on screen (iOS doesn't allow the camera in
the background).

1. **Build:** GitHub → Actions → **Build iOS (unsigned IPA)** → **Run
   workflow** (about 5 minutes). Download the **dashcam-replay-ios**
   artifact and unzip it: `dashcam-replay-unsigned.ipa`.
2. **Install from Windows:** install iTunes and iCloud from apple.com (not
   the Microsoft Store) and **Sideloadly**. Plug in the iPhone, drag the
   `.ipa` into Sideloadly, enter an Apple Account, click Start.
3. **On the iPhone:** Settings → Privacy & Security → **Developer Mode** (iOS
   16+), then Settings → General → VPN & Device Management → trust the
   developer.

With a free Apple Account the app stops opening after **7 days**: install
it again (clips are kept).

**If recording misbehaves** (black image, error, crash): Settings →
Recording → turn off **New iPhone recorder** to go back to the classic one
(short gaps every 5 seconds, no Watch mode). The app does it by itself if
the new recorder fails to start or made the app close; a message then says
so. Please tell what happened (screenshots, iPhone model, iOS version).

Publishing the app (TestFlight, App Store) requires an Apple Developer
account ($99/year).

---

## 7. For developers: from the source code

### Install the tools (once)

| Tool | Why | Where |
|---|---|---|
| Git | get the code | https://git-scm.com |
| Flutter SDK 3.50.1 (stable) | build the app | https://docs.flutter.dev/get-started/install |
| Android Studio | Android SDK, emulator | https://developer.android.com/studio |
| Chrome or Edge | browser version | — |

Check everything with:

```bash
flutter doctor
```

Fix what it reports (usually: accept the Android licences with
`flutter doctor --android-licenses`).

### Get the code and dependencies

```bash
git clone https://github.com/Messan/dashcam-replay.git
cd dashcam-replay
flutter pub get
```

### Run

| Target | Command |
|---|---|
| Chrome (webcam) | `flutter run -d chrome` |
| Edge | `flutter run -d edge` |
| Connected Android phone (USB debugging on) | `flutter run` |
| Android emulator (running) | `flutter run -d emulator-5554` |
| List available targets | `flutter devices` |

While `flutter run` is running: **r** = hot reload (applies Dart changes in a
second), **R** = full restart, **q** = quit. Kotlin changes need a new
`flutter run`.

### Check

```bash
flutter analyze     # must say "No issues found!"
flutter test        # unit tests
```

### Build

```bash
# The two APKs to share (arm64 + universal), with the version, commit
# and date shown in Settings > About (Git Bash, ~10 min)
tool/build-apks.sh
# → build/apks/dashcam-replay-<version>-arm64.apk and -universal.apk

# Or a single universal APK (release, signed with the debug key)
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk

# Web version
flutter build web --release
# → build/web/  (serve it over HTTPS, or localhost for testing)
```

**Version and commit in Settings > About:** add the build info (bash):

```bash
flutter build apk --release \
  --dart-define=APP_VERSION=$(grep '^version:' pubspec.yaml | cut -d' ' -f2) \
  --dart-define=GIT_COMMIT=$(git rev-parse HEAD) \
  --dart-define=BUILD_DATE=$(date -u +%Y-%m-%d)
```

Without them, About shows "Built locally".

**Testing the web build locally:**

```bash
cd build/web
python -m http.server 8765
# open http://localhost:8765
```

### Regenerate the icons

After changing the O'Katana mark (`lib/ui/widgets/okatana_mark.dart`):

```bash
flutter test tool/generate_icons_test.dart
```

---

## 8. Android emulator

1. Android Studio → **Device Manager** → create a device (e.g. "Medium Phone",
   API 36).
2. In its advanced settings, set the **back camera** to **VirtualScene** (a
   virtual room you can look around in) and the front camera to
   **Emulated**.
3. Start it from Device Manager, or from a terminal:

   ```bash
   emulator -avd Medium_Phone_API_36
   ```

4. Run the app (`flutter run`) or install a built APK:

   ```bash
   adb install -r build/app/outputs/flutter-apk/app-debug.apk
   adb shell am start -n com.okatana.dashcamreplay/.MainActivity
   ```

Useful commands:

| What | Command |
|---|---|
| Screenshot | `adb exec-out screencap -p > shot.png` |
| Rotate the virtual phone | `adb emu rotate` (90° per call) |
| Home / screen off | `adb shell input keyevent KEYCODE_HOME` / `KEYCODE_POWER` |
| List recorded segments | `adb exec-out run-as com.okatana.dashcamreplay ls cache/segments` |
| Exported videos | `adb shell ls "/sdcard/Movies/Dashcam Replay/"` |
| Logs of the recorder | `adb logcat -s GaplessRecorder RecorderService` |
| Try Watch mode | the **front** camera (Emulated) shows a moving image; the back camera's room is still |
| Try shock detection | `adb emu sensor set acceleration 25:9.8:0`, then back to `0:9.81:0` |

To look around in the VirtualScene: hold **Alt** and use the mouse and
W/A/S/D keys in the emulator window.

On Windows, Git Bash rewrites paths starting with `/`: prefix adb commands
that contain device paths with `MSYS_NO_PATHCONV=1`.

---

## 9. Publishing

- **Website:** every push to the `main` branch on GitHub rebuilds and
  publishes https://messan.github.io/dashcam-replay/ (about 3 minutes; see
  the repository's **Actions** tab).
- **Android APK:** build both with `tool/build-apks.sh` (section 7) and
  share the arm64 one (the universal one as a fallback). For the Play
  Store, a proper signing key and a store listing are needed (Phase 4).
- **iPhone:** Phase 4 (Mac or Codemagic, Apple Developer account).

---

## 10. Troubleshooting

| Problem | What to do |
|---|---|
| "Camera permission was refused" | Allow the camera in the phone's settings (Apps → Dashcam Replay → Permissions) or the browser's site settings, then tap Retry |
| Black screen in the browser | Check that the page is HTTPS (or localhost) and that no other app uses the camera |
| Sound is not recorded | Turn on Settings → Record sound and allow the microphone; the REC pill shows 🎤 when it works |
| Recording stops in the background (Android) | Allow notifications; set battery usage to "Unrestricted"; don't swipe the app away (that quits it) |
| The preview looks very zoomed (iPhone browser) | Fixed in 0.2.0: reload the page (About shows the version) |
| A time button stays grey | The buffer doesn't hold that much video yet: wait |
| Watch mode saves too many clips (wind, shadows) | Lower the sensitivity, or draw a detection zone that leaves out moving plants and the sky |
| Watch mode misses the visitor | Raise the sensitivity; check that the visitor isn't tiny in the image (move the phone closer); look at the meter while it passes |
| Nothing is detected although things move | Did you tap **Start watching**? When the app opens, it is always "Not watching yet" |
| "This phone's camera can't do motion detection while recording" | The camera can't send a third image stream; Watch mode isn't available on this phone |
| 1080p looks like 720p | The camera doesn't offer 1080p for recording; the app falls back to the best size available |
| The APK won't install | Allow "install unknown apps"; if it says "signed differently", uninstall the old version first (export clips before) |
| Clips gone in the browser | Browser clips last until the tab is closed or reloaded: export them |
| "Export failed" in the browser | Try Chrome/Edge or Safari; very old browsers may record in a format that can't be joined |

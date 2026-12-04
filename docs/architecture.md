# Dashcam Replay — Technical architecture

This document is for anyone who maintains the app or adds features to it.
It explains **what each part does, why it was built that way, and how the
parts talk to each other**. Flutter concepts are explained the first time
they appear, so a developer new to Flutter can follow.

Version described: 0.6.0.

---

## Table of contents

1. [The app in one picture](#1-the-app-in-one-picture)
2. [The core idea: a ring buffer of short files](#2-the-core-idea-a-ring-buffer-of-short-files)
3. [Project layout](#3-project-layout)
4. [Flutter basics used everywhere](#4-flutter-basics-used-everywhere)
5. [Recording: one interface, three implementations](#5-recording-one-interface-three-implementations)
6. [The Android native recorder (gapless)](#6-the-android-native-recorder-gapless)
7. [Background recording on Android](#7-background-recording-on-android)
8. [The browser recorder (overlapping recorders)](#8-the-browser-recorder-overlapping-recorders)
9. [The ring buffer](#9-the-ring-buffer)
10. [Replay](#10-replay)
11. [Clips: saving and storage](#11-clips-saving-and-storage)
12. [Exporting clips](#12-exporting-clips)
13. [Settings](#13-settings)
14. [The UI](#14-the-ui)
15. [Platform differences at a glance](#15-platform-differences-at-a-glance)
16. [Build, version and deployment](#16-build-version-and-deployment)
17. [Tests and how to verify changes](#17-tests-and-how-to-verify-changes)
18. [Recipes: adding common features](#18-recipes-adding-common-features)
19. [Known limitations and traps](#19-known-limitations-and-traps)
20. [Translations (English, French)](#20-translations-english-french)
21. [Automatic detection (Watch mode, shocks)](#21-automatic-detection-watch-mode-shocks)

---

## 1. The app in one picture

Dashcam Replay films continuously and always keeps the **last few minutes**
(2 by default). When something happens on the road, one tap on **15s, 30s,
1m or 1m50** saves that part as a clip (or replays it, depending on a
setting). Recording never stops while you do so.

```mermaid
flowchart LR
  CAM[Camera] --> REC[Segment recorder<br/>5 s files]
  REC --> RB[(Ring buffer<br/>last N minutes)]
  RB --> LIVE[Live screen<br/>time buttons]
  RB --> REPLAY[Replay screen]
  RB --> CLIPS[(Saved clips)]
  CLIPS --> EXPORT[Export:<br/>gallery / download]
```

It runs on **Android** and **iPhone** (native recorders: Kotlin and Swift,
the most complete versions), and in the **browser** (desktop and phone).

---

## 2. The core idea: a ring buffer of short files

A video file can't easily be "cut from the front" while it is being
written. So instead of one endless file, the recorder produces **many short
files ("segments") of about 5 seconds**. A list in memory, the **ring
buffer**, keeps the most recent ones and deletes the oldest.

```text
time ──────────────────────────────────────────────────────────▶
        deleted                 kept (last 2 min)            being recorded
   [seg 1][seg 2] … [seg 7][seg 8][seg 9] … [seg 30][seg 31] [seg 32…]
                       ▲                                ▲
                  oldest kept                       newest finished
```

- **Saving the last 30 s** = keeping the 6–7 segments that cover those 30 s.
- **Replaying from 1 min ago** = finding the segment that contains that
  moment and playing segments one after another.

Two difficulties come from this design, and much of the code exists to
solve them:

1. **Gaps between segments.** If the recorder stops and restarts every 5 s,
   the time it takes to restart is lost. Android solves it with a native
   recorder that never stops (section 6); the browser with two overlapping
   recorders (section 8).
2. **Playing many files as one.** Replay chains segments seamlessly
   (section 10) and export joins them into one file (section 12).

---

## 3. Project layout

```text
lib/
  main.dart                 entry point; creates the long-lived objects
  config.dart               fixed values (segment length, time buttons)
  build_info.dart           version / commit shown in Settings > About
  recording/                recording and the ring buffer
    segment.dart              one recorded file (path, start, duration)
    segment_recorder.dart     the recorder used by the UI (picks a platform)
    native_capture.dart       Dart side of the Android native recorder
    capture_zoom.dart         zoom range + setter (all platforms)
    ring_buffer.dart          keeps the last N minutes
    segment_timeline.dart     interface shared by the buffer and clips
  platform/                 code that differs per platform
    segment_capture*.dart     how segments are recorded (browser / plugin)
    segment_files*.dart       files on phones vs blob URLs in the browser
  replay/
    replay_controller.dart    plays segments one after another
  detection/                automatic clips (section 21)
    event_recorder.dart       detections -> clips (before / after / cut)
    detection_controller.dart motion + shocks -> events; notification text
  clips/
    clip*.dart                saving and listing clips
    export/                   exporting a clip as one video
  settings/app_settings.dart  user settings (saved on the device)
  l10n/                     translations: app_en.arb, app_fr.arb (+ generated code)
  ui/                       screens and widgets
android/app/src/main/kotlin/com/okatana/dashcamreplay/
  MainActivity.kt           Android screen + bridge to Dart
  GaplessRecorder.kt        native camera + encoder recorder
  MotionDetector.kt         Watch mode: motion in the image, thumbnails
  RecorderService.kt        keeps recording in the background
  ClipExporter.kt           joins segments, saves to the gallery
test/                       unit tests
tool/generate_icons_test.dart  regenerates the app icons
web/                        browser shell (index.html, manifest, icons)
ios/                        iPhone project (built unsigned by build-ios.yml)
l10n.yaml                   translation generator settings
```

**Rule of thumb:** UI code never talks to a platform directly. It talks to
`SegmentRecorder`, `RingBuffer`, `ClipStore` and `AppSettings`. Platform
details live in `platform/`, `native_capture.dart` and the Kotlin files.

---

## 4. Flutter basics used everywhere

If you are new to Flutter, these five ideas cover most of the code.

**Widgets.** Everything on screen is a *widget*, a small object describing a
piece of UI. A `StatelessWidget` just draws itself from its inputs; a
`StatefulWidget` has a `State` object that survives redraws (used for
timers, controllers, animations).

**`ChangeNotifier` + `ListenableBuilder` (state management).** Long-lived
objects (recorder, buffer, clip store, settings) extend `ChangeNotifier`.
When their data changes they call `notifyListeners()`. Screens wrap their
UI in a `ListenableBuilder(listenable: …)`, which rebuilds automatically.
No extra package (Provider, Riverpod, Bloc) is used: it is enough for this
app's size and easy to learn.

```mermaid
sequenceDiagram
  participant R as SegmentRecorder (ChangeNotifier)
  participant B as RingBuffer (ChangeNotifier)
  participant UI as LiveScreen (ListenableBuilder)
  R->>B: add(segment)
  B->>B: trim old segments
  B-->>UI: notifyListeners()
  UI->>UI: build() again: buffer counter, buttons
```

**`async` / `await` / `Future`.** Camera and file operations take time. A
`Future` is a value that arrives later; `await` waits for it *without
freezing the UI*.

**Conditional imports.** `dart:io` (files) doesn't exist in the browser and
`package:web` doesn't exist on phones. Files like `segment_files.dart` pick
the right implementation at compile time:

```dart
export 'segment_files_io.dart'
    if (dart.library.js_interop) 'segment_files_web.dart';
```

Both implementations expose the same functions, so the rest of the code
doesn't care which one it gets.

**Platform channels.** Dart can't call Android APIs directly. A
`MethodChannel` is a named pipe for calls from Dart to Kotlin ("start",
"stop", "zoom", "exportClip"); an `EventChannel` is a stream of messages
from Kotlin to Dart ("new segment", "screen rotated", "error", "stopped").
Values crossing the bridge are simple types: numbers, strings, lists, maps.

---

## 5. Recording: one interface, three implementations

The UI only knows `SegmentRecorder` (`lib/recording/segment_recorder.dart`).
It decides how to record depending on the platform:

```mermaid
flowchart TD
  UI[LiveScreen] --> SR[SegmentRecorder]
  SR -->|Android, iPhone| NC[NativeCapture<br/>native_capture.dart]
  NC <-->|MethodChannel / EventChannel| GR[GaplessRecorder.kt]
  NC <-->|same channels| GS[GaplessRecorder.swift]
  SR -->|browser| WEB[segment_capture_web.dart<br/>2 overlapping MediaRecorders]
  SR -->|iPhone fallback| IO[segment_capture_io.dart<br/>camera plugin, stop + restart]
  GR --> SEG[Segment]
  GS --> SEG
  WEB --> SEG
  IO --> SEG
  SEG --> RB[(RingBuffer.add)]
```

| Platform | How segments are made | Gap at each switch |
|---|---|---|
| Android | Native: camera → encoder that never stops, file switched on a keyframe | none |
| Browser | Two `MediaRecorder`s overlapping by 0.5 s | none (overlap removed at playback) |
| iPhone app | Native (AVFoundation): every frame to one `AVAssetWriter`, a new writer every 5 s (always starts on a keyframe) | none |
| iPhone fallback | `camera` plugin stopped and restarted every 5 s | a few hundred ms |

### What `SegmentRecorder` does

- **Status:** `idle → starting → recording`, or `error` (with a message).
  The UI shows a loading screen, the preview, or an error with Retry.
- **Follows the settings:** it listens to `AppSettings`. When the camera,
  sound or quality setting changes, it restarts itself (`_onSettingsChanged`).
  The buffer keeps what was already recorded.
- **Camera switch:** `switchCamera()` saves the next camera in the settings,
  which triggers the restart. On Android the choice is "back"/"front"; on
  other platforms it is the camera's name, among `switchableCameras()` (one
  per direction; the shortest name, e.g. "Back Camera" rather than "Back
  Ultra Wide Camera").
- **Zoom:** exposes `zoomLevels` (among 0.5×, 1×, 2×, depending on what the
  camera supports) and `setZoom()`. Each platform provides a `CaptureZoom`
  (min, max, setter).
- **Sound:** `soundOn` is what is *really* recorded (the microphone may have
  been refused even if the setting is on).
- **Stopped from the notification (Android):** `stoppedByUser` makes the live
  screen offer "Start recording" instead of restarting by itself.

---

## 6. The Android native recorder (gapless)

File: `android/app/src/main/kotlin/.../GaplessRecorder.kt`.

### Why native code?

The Flutter `camera` plugin can only record one file at a time. Stopping and
restarting it every 5 s re-initialises the camera; on the emulator we
measured only **66 %** of the time actually recorded. The native recorder
reaches **about 100 %**.

### How it works

The camera (Camera2 API) sends every image to **two places at once**:

```mermaid
flowchart LR
  C[Camera2<br/>repeating capture request] --> P[Preview surface<br/>Flutter Texture]
  C --> E[MediaCodec H.264 encoder<br/>input surface<br/>never stopped]
  M[Microphone<br/>AudioRecord] --> A[MediaCodec AAC encoder]
  E -->|encoded frames| W[writeFrame]
  A -->|encoded samples| Q[audio queue]
  Q -->|flushAudio until video time| W
  W --> F1[seg_…_0.mp4]
  W --> F2[seg_…_1.mp4]
  W --> F3[seg_…_2.mp4]
```

- **Keyframes.** A video file can only start with a *keyframe* (a complete
  image; the other frames only store differences). The encoder makes one
  every second. Just before 5 s, `writeFrame` asks for an immediate keyframe
  (`PARAMETER_KEY_REQUEST_SYNC_FRAME`) and switches to a new `MediaMuxer`
  (MP4 writer) exactly on it. Every frame lands in exactly one file.
- **Timestamps.** The first keyframe's time is tied to the wall clock once
  (`anchorPts`, `anchorWallMs`). Each segment's start time is computed from
  it, so segments follow each other exactly.
- **Sound.** Audio and video encoders deliver at different delays. Audio
  samples wait in `pendingAudio` and are written only once the video has
  reached their time (`flushAudio`), so sound and images of the same moment
  end up in the same file.
- **Orientation.** MP4 files carry a rotation hint. It is computed when a
  file starts: `(sensor − displayRotation)` for the back camera,
  `(sensor + displayRotation)` for the front one. When the screen rotates,
  `requestCut()` asks for a keyframe and starts a new file right away, so at
  most a fraction of a second plays sideways.
- **Zoom.** `CONTROL_ZOOM_RATIO` (Android 11+; can go below 1 on phones with
  an ultra-wide lens), or a crop region on older Android.
- **Quality.** `chooseSize()` picks the largest 16:9 size up to 720 or 1080
  lines supported by both the preview and the encoder. 4 Mbit/s in 720p,
  8 Mbit/s in 1080p.
- **Files.** In `cacheDir/segments`, named `seg_<runId>_<n>.mp4` (unique
  across restarts). The folder is emptied only once per app launch.

### The preview in Flutter

Kotlin creates a `SurfaceProducer` (a texture Flutter can draw). Dart shows
it with a `Texture(textureId)` widget in `CoverNativePreview`
(`lib/ui/widgets/cover.dart`). The camera sensor is mounted sideways, so the
image is turned with `RotatedBox` by quarter turns:

```text
handlesRotation (Android already turned it):  turns = −displayRotation
back camera:                                  turns = sensor − displayRotation
front camera:                                 turns = sensor + displayRotation, mirrored
```

### The Dart ↔ Kotlin conversation

```mermaid
sequenceDiagram
  participant D as Dart (NativeCapture)
  participant A as MainActivity.kt
  participant G as GaplessRecorder.kt
  D->>A: listen EventChannel "dashcam/recorder/events"
  D->>A: invoke "start" {segmentMs, facing, audio, lines}
  A->>A: ask permissions (camera, mic, notifications)
  A->>G: start(...)
  G-->>A: onReady(info: textureId, size, sensor, zoom range…)
  A->>A: RecorderService.start()
  A-->>D: result = info
  loop every ~5 s
    G-->>D: event {type: segment, path, startMs, durationMs}
  end
  G-->>D: event {type: rotation, degrees}
  D->>A: invoke "zoom" {value}
  D->>A: invoke "stop"
  A->>G: stop(): last segment delivered, camera closed
```

---

## 7. Background recording on Android

A dashcam must keep recording when the screen is off or another app (GPS,
music) is in front. Android normally takes the camera away from background
apps and may kill them. Three pieces solve it:

```mermaid
flowchart LR
  subgraph Process["App process"]
    S[RecorderService<br/>foreground service<br/>notification + Stop<br/>wake lock] -. keeps alive .-> R
    R[Recording object<br/>current GaplessRecorder] -->|segment events| E
    E[Cached Flutter engine<br/>Dart code + ring buffer]
    A[MainActivity<br/>the visible screen] -->|start / stop| R
  end
```

1. **Foreground service** (`RecorderService.kt`). Started when recording
   starts, with type `camera` (+ `microphone` if sound is on). It shows the
   notification "Dashcam Replay is recording" with a **Stop recording**
   action, and holds a partial wake lock (CPU awake, screen may be off).
2. **A Flutter engine that outlives the screen** (`MainActivity.provideFlutterEngine`).
   The engine runs the Dart code. It is created once and stored in
   `FlutterEngineCache`, so it is **not** destroyed when Android closes the
   activity. Reopening the app attaches the same engine: same buffer, same
   state.
3. **Recording state outside the activity** (`object Recording` in
   `RecorderService.kt`): the current recorder and the event sink live as
   long as the process.

**The preview surface.** In the background Flutter may release the preview's
surface. `GaplessRecorder` listens (`onSurfaceCleanup` / `onSurfaceAvailable`)
and re-creates the camera session with only the encoder, then with both when
the app returns. Recording continues.

**How recording ends:**

| Action | Result |
|---|---|
| Notification → Stop recording | recorder stopped, service stopped, Dart gets `{type: stopped}` → "Recording stopped" screen; the buffer is kept |
| App swiped away from recent apps | `onTaskRemoved`: recorder stopped, engine destroyed (a real quit) |
| Dart calls `stop()` (e.g. restart for a new setting) | service stopped 2 s later unless recording restarts (no notification blink) |

On resume after a camera error (camera taken by another app, phone call),
`LiveScreen` restarts recording by itself (`AppLifecycleListener`). This also
helps the browser and iPhone versions.

---

## 8. The browser recorder (overlapping recorders)

File: `lib/platform/segment_capture_web.dart`.

The browser's `MediaRecorder` makes one file per recording. Stopping one and
starting the next leaves a hole (40–65 ms measured). So the next recorder is
started **before** the current one stops:

```text
recorder A  |=====segment 1=====|··|
recorder B                   |=====segment 2=====|··|
recorder A                                    |=====segment 3=====|
                             ↑ 0.5 s overlap
```

- The camera plugin (`camera_web`) shows the preview. The recorder opens
  **its own stream** of the same camera (matched by label), with the
  microphone if sound is on.
- Format: WebM VP8 (+ Opus) on Chrome/Edge/Firefox, MP4 on Safari.
- Segments are kept **in memory** as `blob:` URLs (no file system).
- Replay switches to the next segment as soon as the playhead reaches its
  start (`_nextSegmentStarted`), so the overlap is never shown twice. Export
  removes it too (section 12).
- Zoom uses the `zoom` track constraint where the browser supports it
  (Safari iOS 17+, Chrome on Android), applied to both streams.

---

## 9. The ring buffer

File: `lib/recording/ring_buffer.dart`.

- `add(segment)` appends and trims: the oldest segment is dropped as long as
  the remaining ones still cover `maxDuration` (so there is **always at least**
  `maxDuration` of history). Dropped segments are passed to `onEvict`, which
  deletes the file (or frees the blob).
- `maxDuration` follows the "Buffer length" setting and can change at any
  time.
- `locate(time)` finds which segment contains a moment, and where inside it.
- **Protecting segments that are in use:**
  - `hold()` / `release()`: nothing is deleted meanwhile. Used while a clip
    is being saved (a few seconds).
  - `keepFrom(owner, time)` / `unkeep(owner)`: segments from `time` onwards
    are kept. The replay calls it with the segment it plays, so older ones
    can still be deleted and memory stays bounded even if a replay stays
    open a long time.

`RingBuffer` and `ClipTimeline` both implement `SegmentTimeline`, the
interface the replay player needs. That's why the same replay screen plays
the live buffer and saved clips.

---

## 10. Replay

Files: `lib/replay/replay_controller.dart`, `lib/ui/replay_screen.dart`.

```mermaid
sequenceDiagram
  participant S as ReplayScreen
  participant C as ReplayController
  participant T as Timeline (buffer or clip)
  participant V as video_player
  S->>C: begin(target time)
  C->>T: locate(target) → segment, offset
  C->>T: keepFrom(this, segment.start)
  C->>V: open segment, seek(offset), play
  C->>V: preload next segment
  loop video ticks
    V-->>C: position
    alt end of segment or next segment started
      C->>V: switch to the preloaded one
      C->>V: preload the following one
    end
  end
```

- **Preloading:** while one segment plays, the next is already loaded, so
  the switch is short.
- **Segments by object, not index:** the buffer drops old segments during a
  replay, which shifts positions. The controller remembers `Segment` objects
  and looks up their current index when needed.
- **Generations:** every jump increments `_generation`; a slow load from an
  older jump is discarded.
- **Browser:** WebM files from `MediaRecorder` have no seek index, so replay
  starts at the beginning of the segment that contains the requested time
  (`canSeekWithinSegment = false`).
- **Controls:** ±5 s, pause, slow motion (1×, 0.5×, 0.25×), draggable
  timeline (the video jumps when the finger lifts), back to live.

---

## 11. Clips: saving and storage

Files: `lib/clips/clip_store.dart`, `clip.dart`, `clip_storage.dart`,
`platform/segment_files_*.dart`.

When the user taps "30s", the segment being recorded isn't finished yet. So
`ClipStore.saveLast` creates a **request** that waits until the buffer
contains footage up to the moment of the tap:

```mermaid
sequenceDiagram
  participant U as User taps 30s
  participant CS as ClipStore
  participant RB as RingBuffer
  participant ST as ClipStorage
  U->>CS: saveLast(30 s)
  CS->>RB: hold() (nothing deleted meanwhile)
  Note over CS: waits for the current segment (≤ 5 s)
  RB-->>CS: new segment covers "now"
  CS->>ST: keepSegments(id, matching segments)
  ST-->>CS: copies (phone) / pinned blobs (browser)
  CS->>ST: saveIndex(clip)
  CS->>RB: release()
  CS-->>U: "✓ Clip saved"
```

- A clip = `from`, `to`, and the **whole** segments that cover that period
  (so it may contain a few extra seconds; playback starts at `from`).
- **Phones:** segments are copied to `documents/clips/<id>/` with a
  `clip.json` index. Clips survive restarts.
- **Browser:** blobs are "pinned" (not freed by the buffer). Clips last until
  the tab is closed or reloaded.
- A safety timer finishes the request with whatever exists if recording
  stops.

---

## 12. Exporting clips

Entry point: `lib/clips/export/clip_export.dart` (conditional import).

### Android: one MP4 in the gallery

`ClipExporter.kt`, called through the "exportClip" channel method on a
background thread:

1. For each segment, a `MediaExtractor` reads the compressed samples (H.264
   video, AAC sound).
2. A `MediaMuxer` writes them into one MP4, with times shifted by each
   segment's wall-clock start. **No decoding or re-encoding**: fast and
   lossless.
3. It starts on the keyframe just before `from` and stops at `to`.
4. Segments recorded with other settings (another size or codec) are skipped.
5. The file is published in `Movies/Dashcam Replay` via `MediaStore`
   (Android 10+, no permission), or written to the public Movies folder and
   announced to the gallery (Android 7–9, storage permission).

### Browser: joining files in Dart

The browser can't run `MediaMuxer`, so two small pure-Dart "joiners" do the
same job by editing the container structure:

```mermaid
flowchart TD
  P[Clip segments<br/>blob URLs] --> F[fetch bytes]
  F --> D{format?}
  D -->|WebM| W[concatWebm<br/>webm_concat.dart]
  D -->|MP4| M[concatFragmentedMp4<br/>mp4_concat.dart]
  W --> B[one Blob]
  M --> B
  B --> Q{phone + share supported?}
  Q -->|yes| SH[navigator.share<br/>iPhone: Save video → Photos]
  Q -->|no| DL[download link]
```

**WebM** is a tree of *elements* (ID, size, content):

```text
EBML header | Segment [ Info | Tracks | Cluster | Cluster | … ]
                                         └ Timecode + frames (SimpleBlock)
```

A frame's time = its cluster's `Timecode` + a small offset stored in the
frame. The joiner keeps the header, `Info` (without `Duration`) and `Tracks`
of the first file, then copies every cluster with its `Timecode` shifted to
where the part belongs, leaving out frames after `keepUntil` (the 0.5 s
overlap with the next part, or the end of the clip). Parts with different
tracks are skipped.

**Fragmented MP4** (Safari) is a list of *boxes*:

```text
ftyp | moov (track descriptions) | moof + mdat | moof + mdat | …
                                    │      └ compressed frames
                                    └ per track (traf): start time (tfdt)
                                      and frame list (trun)
```

The joiner keeps `ftyp` + `moov` of the first file, then rewrites each `moof`:
new sequence number, `tfdt` shifted, frames after `keepUntil` removed from
`trun` (their bytes stay unused in `mdat`, which is allowed), and data offsets
fixed for the new `moof` size.

**Why two steps in the UI ("Preparing…" then "Download / Share")?** Browsers
only allow downloads and the share sheet right after a tap. Joining takes a
moment, so the file is prepared first and the second tap hands it over.

---

## 13. Settings

File: `lib/settings/app_settings.dart` (a `ChangeNotifier`). Values are saved
with `shared_preferences` (Android/iOS preferences, `localStorage` in the
browser).

| Setting | Type | Default | Used by |
|---|---|---|---|
| Time buttons | `TimeButtonAction` | save clip | `LiveScreen` |
| Record sound | bool | off | `SegmentRecorder` (restart) |
| Camera | String? | back | `SegmentRecorder` (restart) |
| Buffer length | 2/5/10/30/60 min (browser: up to 10), one value per profile | 2 (car), 5 (Watch mode) | `RingBuffer.maxDuration` (via `main.dart`) |
| Video quality | `VideoQuality` | 720p | `SegmentRecorder` (restart) |
| Orientation | `ScreenOrientation` | auto | `SystemChrome` (via `main.dart`) |
| Keep screen on | bool | on | `LiveScreen` (`wakelock_plus`) |
| Language | `AppLanguage` | phone language | `MaterialApp.locale` (via `main.dart`) |
| Detection | `DetectionMode` | off | `SegmentRecorder` (restart for motion), `DetectionController` |
| Sensitivity | `Sensitivity` | medium | native `motionConfig` (live), shock threshold |
| Before / after / max clip (Watch mode) | 10-30-60 s / 30 s-1-2-5 min / 5-10-20 min | 30 s / 2 min / 10 min | `EventTiming` |
| Detection zone | 4 doubles or null | whole image | native `motionConfig` (live) |

**Adding a setting** is described in [recipe 18.1](#181-add-a-setting).

---

## 14. The UI

```mermaid
flowchart LR
  L[LiveScreen<br/>preview + HUD + time buttons] -->|time button<br/>replay mode| R[ReplayScreen<br/>live buffer]
  L -->|clips icon| C[ClipsScreen<br/>play / export / delete]
  C -->|tap a clip| RC[ReplayScreen<br/>clip mode]
  L -->|gear icon| S[SettingsScreen]
```

- **Navigation:** `Navigator.push` stacks screens like cards. The live screen
  (and the recorder) keeps running underneath.
- **`LiveScreen`:** full-screen preview (`CoverNativePreview` on Android,
  `CoverCameraPreview` elsewhere), HUD pills (REC + mic, buffer counter,
  clock), zoom buttons, camera switch, O'Katana mark, time buttons, buffer
  bar. A 1 s timer refreshes the clock and counter.
- **Previews fill the screen** (`BoxFit.cover`, cropping edges like a phone
  camera app). In the browser the stream is already upright, so its own
  aspect ratio is used as is (this fixed the "very zoomed" iPhone bug).
- **Colours** are in `app_colors.dart`; the brand pink is `AppColors.brand`.
- **The O'Katana mark** (`okatana_mark.dart`) is drawn in code with a
  `CustomPainter`; `tool/generate_icons_test.dart` renders it to the app
  icons.

---

## 15. Platform differences at a glance

| Feature | Android app | Browser (computer) | Browser (phone) | iPhone app |
|---|---|---|---|---|
| Gapless recording | ✅ native | ✅ overlap | ✅ overlap | ✅ native |
| Sound | ✅ | ✅ | ✅ | ✅ |
| Camera switch | ✅ | if 2 webcams | ✅ | ✅ |
| Zoom 2× | if supported | ❌ usually | ✅ | ✅ |
| Zoom 0.5× | ultra-wide phones | ❌ | ❌ | ❌ |
| Background / screen off | ✅ | tab must stay open | ❌ | ❌ |
| Clips survive restart | ✅ | ❌ | ❌ | ✅ |
| Export | gallery | download | share sheet | Photos |
| Keep screen on | ✅ | ✅ | ✅ (recent browsers) | ✅ |
| Watch mode | ✅ | ❌ | ❌ | ✅ (app on screen) |
| Shock detection | ✅ | ❌ | ❌ | ✅ (app on screen) |

---

## 16. Build, version and deployment

- **Version:** `version: 0.4.0+4` in `pubspec.yaml` = version name 0.4.0,
  build number 4. Android refuses to install a lower build number over a
  higher one, so always increase it.
- **Build info:** `--dart-define=APP_VERSION=… GIT_COMMIT=… BUILD_DATE=…`
  become constants in `lib/build_info.dart`, shown in Settings > About.
  Without them the app shows "Built locally".
- **Web deployment:** every push to `main` runs
  `.github/workflows/deploy-web.yml`: tests, `flutter build web` with the
  build info and `--base-href /dashcam-replay/`, then publication on GitHub
  Pages.
- **Android APK:** `tool/build-apks.sh` builds two release APKs into
  `build/apks/` (signed with the debug key: fine for testing, not for the
  Play Store):
  - **arm64** (`--target-platform android-arm64`, ~18 MB): the one to share;
  - **universal** (all three processor types, ~49 MB): fallback for old
    32-bit phones, Chromebooks, emulators.

  It does **not** use `--split-per-abi`: that adds 1000/2000/4000 to each
  APK's build number, so a phone with the arm64 APK would refuse the
  universal one (or the next release) as a downgrade. On the Play Store an
  **AAB** (`flutter build appbundle`) replaces both: Google cuts it per
  phone.
- **iPhone test build:** `.github/workflows/build-ios.yml` (run by hand from
  the Actions tab, or `gh workflow run build-ios.yml`) builds an **unsigned**
  `.ipa` on a GitHub macOS machine (~5 min). It is signed and installed from
  Windows with Sideloadly and a free Apple Account; the app then works for
  7 days. See [user-manual.md](user-manual.md#6-iphone).
- **Icons:** `flutter test tool/generate_icons_test.dart` regenerates web and
  Android icons from the mark.

See [user-manual.md](user-manual.md) for the exact commands.

---

## 17. Tests and how to verify changes

- `flutter analyze` must report no issues.
- `flutter test` runs the unit tests: ring buffer (trimming, hold, keepFrom,
  locate), clip store (waiting for the current segment, ranges, triggers,
  cap on automatic clips), event recorder (whole visits, cuts, no
  double-saving, buffer kept, low storage), camera switch rule, and the
  settings screen in English and French.
  - Watch mode on the emulator: the **front** camera's test image moves
    (detections), the back camera's room is still. Shocks:
    `adb emu sensor set acceleration 25:9.8:0` then back to `0:9.81:0`.
- **Manual checks that matter** (the camera can't be unit-tested):
  - Android emulator: the back camera shows a virtual room. Install with
    `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.
  - Gaps: pull segment files with `adb exec-out run-as com.okatana.dashcamreplay …`
    and compare file durations with wall-clock times (coverage ≈ 100 %).
  - Browser: Chrome/Edge with `--use-fake-device-for-media-stream` gives a
    fake camera; `--use-file-for-fake-video-capture=file.y4m` feeds a custom
    (e.g. portrait) video.
  - Background: press Home or the power button, wait, come back: the buffer
    must have kept growing.

---

## 18. Recipes: adding common features

### 18.1 Add a setting

1. `app_settings.dart`: add a key, a field with its default, a getter, a
   `setX()` that updates, calls `notifyListeners()` and saves; read it in
   `load()`.
2. `settings_screen.dart`: add a `SwitchListTile`, a `_Choice` drop-down or a
   `RadioGroup`.
3. Use it:
   - if it changes **how recording works**, add it to `_startedX` and
     `_onSettingsChanged()` in `SegmentRecorder` (it will restart by itself)
     and pass it down to each platform;
   - if it acts **outside the recorder**, apply it in `_applySettings()` in
     `main.dart`;
   - if it's **UI only**, read it in the screen (it's in the
     `ListenableBuilder`'s listenables).

### 18.1b Add or change a text the user sees

Never write user-visible text directly in a widget: add it to
`lib/l10n/app_en.arb` and `lib/l10n/app_fr.arb`, then use
`AppLocalizations.of(context).yourKey`. See
[section 20](#20-translations-english-french).

### 18.2 Add a time button (e.g. 5 min)

Add the duration to `AppConfig.rewindOptions`. Make sure the buffer is long
enough (the button stays disabled until the buffer holds that much).

### 18.3 Add a native Android capability

1. Kotlin: handle a new method name in `MainActivity`'s `MethodChannel`
   handler (or send a new `{type: …}` event through `Recording.events`).
2. Dart: call it from `NativeCapture` (`_methods.invokeMethod('name', {...})`),
   or handle the new event type in its stream listener.
3. Expose it through `SegmentRecorder` so the UI never talks to channels.
4. Long work goes on a background thread; results go back on the main
   thread (`runOnUiThread` / `main.post`).

### 18.4 Change something in the native recorder

- Encoder settings: the `MediaFormat` in `start()`.
- Segment length: `AppConfig.segmentLength` (passed as `segmentMs`).
- Camera parameters (exposure, stabilisation…): set them on the
  `CaptureRequest.Builder` in `openSession()` (and keep `request` for later
  changes, like `setZoom()` does).
- Remember the threads: camera and encoder callbacks run on `handler`;
  `muxer`, `pendingAudio` and segment state are only touched there.

### 18.5 Support a new export format or target

Implement it in `clip_export_io.dart` / `clip_export_web.dart`, returning an
`ExportReady` (message + optional action for browsers). The clips screen
doesn't need to change.

---

## 18b. The iPhone recorder (Phase 4)

`ios/Runner/GaplessRecorder.swift` is the iPhone twin of
`GaplessRecorder.kt`, behind the **same channels** (`RecorderPlugin.swift`,
registered in `AppDelegate.swift`): `native_capture.dart` and everything
above it work unchanged.

```mermaid
flowchart LR
  CAM[AVCaptureSession] --> VO[AVCaptureVideoDataOutput<br/>YUV, turned portrait]
  MIC[microphone] --> AO[AVCaptureAudioDataOutput]
  VO --> TEX[FlutterTexture<br/>preview]
  VO --> MD[MotionDetector.swift<br/>2 per second]
  VO --> W[AVAssetWriter<br/>seg_n.mp4]
  AO --> W
  W -->|finished| EV[event 'segment' → Dart]
```

| Topic | How |
|---|---|
| Cutting files | Each frame goes to the current `AVAssetWriter`; when the file reaches 5 s (or the screen rotated), the next frame starts a new writer. A new writer always starts with a keyframe, so any frame can start a file: no gap |
| Sound at a cut | The previous file stays open for the sound recorded before the cut, then is finished (at most 1 s later) |
| Orientation | The camera connection turns images to **portrait**, never mirrored (front camera too), so `sensorOrientation` = 0 and `handlesRotation` = false: Dart's usual formulas apply. Each file gets a `transform` for the screen rotation at its start |
| Screen rotation | Read from the window scene every 0.5 s (Android's convention: 90 = home side on the right) → `rotation` event + new file |
| Times | Camera clock linked to wall-clock time at the first frame; re-linked after a pause (the clock stops while the phone sleeps) |
| Background | iOS stops the camera: the file in progress is closed at its last frame, and recording resumes by itself on return (a gap in the buffer) |
| Start reply | Sent with the **first image**, so its real size is known; no image in 5 s → error |
| Motion | `MotionDetector.swift`: a line-by-line port of the Kotlin one (same numbers, wind filter), on the brightness plane of the recorded image (every 4th pixel); thumbnail via Core Image |
| Export | `ClipExporter.swift`: `AVMutableComposition` of the segments, trimmed, exported without re-encoding, saved to **Photos** (permission "add only") |
| Free space | `volumeAvailableCapacityForImportantUsage` |

**Safety net** (the Swift code can't be run before reaching a tester's
phone): Settings → Recording → **New iPhone recorder** (on by default)
switches back to the camera plugin. If the native recorder fails to start,
the plugin is used for this run with a message. If the app **dies** while
starting it (`iosNativeStartPending` still set at the next launch, cleared
by the first file), the setting is turned off by itself and the user is
told.

---

## 19. Known limitations and traps

- **iPhone app:** iOS doesn't allow the camera in the background; recording
  (and Watch mode) pauses when the app leaves the screen or the screen
  locks. The Swift code is only compiled on GitHub's macOS machines
  (`build-ios.yml`) and tested on a real iPhone through Sideloadly: there is
  no iOS simulator on Windows.
- **Real-device testing:** heat, battery and aggressive battery savers
  (Xiaomi, Huawei, some Samsung modes) can only be checked on real phones.
- **Browser memory:** segments and clips live in RAM (≈ 20 MB per minute in
  720p). Long buffers on phones may hit memory limits.
- **Browser preview vs recording:** two streams of the same camera are open
  (preview and recorder). Tested on Chrome/Edge; other browsers may behave
  differently.
- **Restarting the recorder** (camera, sound or quality change) leaves a gap
  of about a second.
- **Do not** call `RingBuffer.segments[i]` with indexes kept across awaits:
  the list shifts when old segments are dropped. Keep `Segment` objects.
- **Do not** start the camera foreground service from the background:
  Android 14 forbids it. Start recording only from a user action or while the
  app is visible.
- **Do not** call `navigator.share` or trigger downloads after an `await` in
  the browser: they need a fresh user tap.
- **Translations:** the Android notification follows the **phone's**
  language (Android resources), not the in-app Language setting. Technical
  error details coming from the system stay in English, under a translated
  title. The iPhone permission texts (camera, microphone) follow the
  **phone's** language too (`InfoPlist.strings`, read by iOS itself).
  Exception: in detection mode, Dart replaces the notification text with
  one in the app's language ("Watching · 3 visits").
- **Detection:** restarting the recorder (camera switch, quality, turning
  Watch mode on/off) ends the current visit (its clip is saved). Watch mode
  needs a native recorder (Android, iPhone): the browser and the iPhone
  fallback plugin give no image stream while recording. Night: phones see little without light. Motion
  thresholds were tuned on the emulator; real scenes (grass in the wind,
  small animals far away) need real tests: the motion meter is there for
  that.
- **Long buffers** (30 min, 1 h) are files: about 30 MB per minute in 720p
  (1.8 GB per hour), 60 MB in 1080p.

---

## 20. Translations (English, French)

The app speaks English and French. By default it follows the phone (or
browser) language, with English for any other language; Settings >
Language can force one.

```mermaid
flowchart LR
  A["lib/l10n/app_en.arb<br/>(template)"] --> G["flutter gen-l10n<br/>(runs with pub get / run / build)"]
  B["lib/l10n/app_fr.arb"] --> G
  G --> C["app_localizations*.dart<br/>(generated)"]
  C --> W["Widgets:<br/>AppLocalizations.of(context).settings"]
  S["AppSettings.language"] --> M["MaterialApp.locale"]
  M --> W
```

**FLUTTER CONCEPT: localization (l10n).** Texts live in `.arb` files (JSON:
one key per text). Flutter generates a class with one getter per key
(`l.settings`), or a method when the text has a placeholder
(`l.clipSaved('30s')` for `"✓ Clip saved: last {duration}"`).
`MaterialApp` gets the supported languages and the "delegates" that load
the texts: ours (`AppLocalizations.delegate`) and Flutter's own
(`GlobalMaterialLocalizations.delegates`, for built-in buttons and
pickers). `locale: null` means "use the phone's language".

| Where | Mechanism | Files |
|---|---|---|
| Flutter screens | gen-l10n | `lib/l10n/app_en.arb`, `app_fr.arb`, `l10n.yaml` |
| Android notification | Android resources | `res/values/strings.xml`, `res/values-fr/strings.xml` |
| iPhone | `CFBundleLocalizations` in `Info.plist` (en, fr) | without it iOS reports English to Flutter |
| iPhone permission prompts | `InfoPlist.strings` (same keys as `Info.plist`) | `ios/Runner/en.lproj/`, `ios/Runner/fr.lproj/`, listed in `project.pbxproj` |

**Adding a text:**
1. Add the key to `app_en.arb` (with an `@key` description and placeholders
   if needed), then the French text to `app_fr.arb`.
2. Run `flutter pub get` (or just `flutter run`): the code is regenerated.
3. Use `AppLocalizations.of(context).key` in the widget (remove `const` from
   the widgets that now use it).

**Adding a language** (e.g. German): create `app_de.arb` with every key,
add `de` to `CFBundleLocalizations` in `ios/Runner/Info.plist`, add
`ios/Runner/de.lproj/InfoPlist.strings` (and register it in
`project.pbxproj`: easiest with Xcode, or copy the `fr` entries), add
`res/values-de/strings.xml`, and add `german('de', 'Deutsch')` to
`AppLanguage`.

**Numbers and dates:** use `NumberFormat` / `DateFormat` from `intl` with
the current locale (e.g. the export size: "12.4 MB" / "12,4 Mo").

---

## 21. Automatic detection (Watch mode, shocks)

Since 0.5.0 the app can save clips **by itself**:

- **Watch mode** (`DetectionMode.motion`, Android): something moves in the
  image. Made for a tester filming tortoises (a camera trap), also good
  for any animal, a garden, a door.
- **Shock mode** (`DetectionMode.shock`, phone apps): the phone feels a
  shock or a hard brake (car).

```mermaid
flowchart LR
  subgraph Android["Kotlin (GaplessRecorder)"]
    CAM["camera"] --> IR["ImageReader<br/>~320×180 YUV"]
    IR --> MD["MotionDetector<br/>2 analyses / s"]
  end
  MD -- "'motion' events<br/>(level, threshold, detected, jpeg)" --> SR["SegmentRecorder<br/>.motionSamples"]
  ACC["sensors_plus<br/>accelerometer"] --> DC
  SR --> DC["DetectionController"]
  DC -- "activity(at, timing)" --> ER["EventRecorder"]
  DC -- "tick() every second" --> ER
  ER -- "saveRange(from, to, trigger, thumbnail)" --> CS["ClipStore"]
  ER -- "keepFrom / unkeep" --> RB["RingBuffer"]
  DC -- "notificationStatus" --> NOTIF["Android notification<br/>'Watching · 3 visits'"]
```

### 21.1 The event recorder (shared by every trigger)

`lib/detection/event_recorder.dart`. A detection starts an **event**; each
new detection (`activity`) pushes its end further. The clip covers:

```text
 before    detection     activity    activity            end
   |<-10s->|-------------|-----------|<------ 30s ------->|
   [==================== saved clip =====================]
```

| Rule | Why |
|---|---|
| Starts `before` (5/10/30 s) before the detection, from the buffer | the visitor's arrival is in the clip |
| Ends `after` (10/30/60 s) after the **last** activity | a short pause doesn't cut the visit |
| Cut every `maxLength` (2/5/10 min); the event goes on | no endless file; clips stay exportable |
| A new event never starts before the previous clip's end | no footage saved twice |
| `timeline.keepFrom(this, start)` while the event lasts | a 10-min visit survives a 2-min buffer |
| No new event below 500 MB free (`lowStorage`) | the phone never fills up |

Time is passed in (`activity(at)`, `tick(now)`), never read from the clock,
so `test/event_recorder_test.dart` replays whole visits instantly.

Shock events use a fixed window: 30 s before, 30 s after
(`DetectionController.shockBefore/After`).

### 21.2 Motion detection (Android, Kotlin)

`MotionDetector.kt`, fed by a **third camera output** (`ImageReader`,
YUV, the smallest 16:9 size ≥ 320 px wide) next to the preview and the
encoder. No AI, just arithmetic:

1. Two images per second are reduced to a grid of **64×48 cells** (average
   brightness of each cell, from the Y plane).
2. Each cell is compared with a **reference grid** (the scene without the
   visitor). Changed = brightness difference above 30/22/15 (sensitivity
   low/medium/high).
3. **Level** = share of the watched cells that changed. Motion when the level
   is ≥ 2 % / 1 % / 0.4 % on **two analyses in a row**.
4. The reference follows the scene: unchanged cells blend in fast (10 % per
   analysis), changed cells very slowly (0.2 %). A slow tortoise stays
   visible, even when it stops to eat; one that stays still ~5 minutes
   becomes part of the scene.
5. Above **50 %** changed at once it's a lighting change (cloud, lamp): the
   reference is reset, no detection.
6. **Zone:** cells outside the zone are ignored. The zone is stored in the
   *upright image* (as the user draws it, 0..1) and converted to the
   camera image with the same rotation as the video
   (`videoRotation()`), mirrored for the front camera.
7. When motion starts, the frame is converted to a small upright **JPEG**
   (≤ 320 px wide): the clip's thumbnail.
8. **Wind filter** (`ignoreWind`, setting "Ignore wind", on by default).
   Leaves and grass change many cells, but not like an animal:
   - they **flicker**: each cell has a score, +1 each time it flips
     between changed and unchanged, fading 2 % per analysis. A cell
     flipping every n analyses settles near 50 / n; above **4** (a flip
     every ~6 s or faster) the cell is ignored. An animal walking in and
     out flips a cell twice: never ignored. The scores build up while the
     user positions the phone, before "Start watching";
   - they are **scattered**: only the **biggest group of touching changed
     cells** (diagonals included) counts as the level. Wider gaps were
     rejected: with wind changing 10–15 % of the grass at once, spots 2
     cells apart already join into one big group.

   The level without the filter is sent too (`raw`): the live meter draws
   it as a faint bar behind, and the detection log reports what was
   ignored. Unit tests on made-up scenes (wind, a swaying bush, a slow
   tortoise): `android/app/src/test/.../MotionDetectorTest.kt`, run with
   `cd android && ./gradlew :app:testDebugUnitTest` (needs Android
   Studio's JDK 17: `JAVA_HOME="/c/Program Files/Android/Android Studio/jbr"`).

```text
 changed cells          flicker filter          biggest group
 . x . . x . .          . x . . . . .           . . . . . . .
 . . x x x . x   --->   . . x x x . .   --->    . . x x x . .   level = 7 cells
 x . x x x x .          . . x x x x .           . . x x x x .
 (wind + tortoise)      (leaves removed)        (lone spots removed)
```

If the camera refuses three outputs (`onConfigureFailed`), the session is
reopened **without** the analysis stream and Dart gets
`motionUnavailable` (shown on the live screen). Recording never fails
because of detection.

### 21.3 Start watching, and the Watch profile

Watch mode doesn't detect right away: `DetectionController` starts
**disarmed** (never saved, so every app start begins this way). The image is
analysed and the meter shown, so the user can position the phone; "Start
watching" runs a 10 s countdown (`startDelay`), then `watching` is true and
only then `mode` returns `DetectionMode.motion`. "Stop watching" disarms
(and closes a visit in progress). Leaving Watch mode disarms too.

Watch mode has its own **buffer length** (`watchBufferMinutes`, default 5
min; the car keeps `bufferMinutes`, default 2): `AppSettings.bufferLength`
returns the one of the current mode, `setBufferMinutes` writes it. The
timings (before 30 s, after 2 min, max 10 min) are only used by Watch mode.

### 21.3b What the user sees

| Where | What |
|---|---|
| Live screen | "Not watching yet" + meter and a big **Start watching** button; countdown + Cancel; then "Watching" + meter and **Stop watching**; "Visit in progress" (red) during an event; long press on the Watching pill simulates a detection |
| Notification (Android) | "Watching · 3 visits" / "Shock detection on · 1 incident", set from Dart in the app's language (`notificationStatus`), even with the screen off |
| Clip list | thumbnail (motion) or icon, "· Motion detected" / "· Shock detected"; only the newest **50** automatic clips are kept (`ClipStore.maxAutoClips`), manual clips never deleted |
| Settings | mode, sensitivity, before / after / max length, zone (`ZoneScreen`: the whole camera image, drag a rectangle), Ignore wind, Detection log |

### 21.3c The detection log

`DetectionLog` (`lib/detection/detection_log.dart`) records what happened,
to tune the settings with real numbers rather than "it missed one":

| Line | When |
|---|---|
| Watching started / stopped | with the settings in use (sensitivity, wind filter, zone) |
| Visit | first detection, how long it moved, peak level (and peak without the wind filter), threshold |
| Shock | peak in g, threshold |
| Ignored as wind | the raw level crossed the threshold, the filtered one didn't |
| Small movement | level ≥ half the threshold, not a detection |
| Light change | the reference was reset |
| Not saved: phone almost full | free space below 500 MB |

Ignored movements happen many times per minute, so they are **grouped**:
one line per kind and per minute, with a count and the peak. Like
`EventRecorder`, time is passed in, so `test/detection_log_test.dart`
replays an afternoon in a few lines. The last 300 lines are kept in
`shared_preferences`. `DetectionController` feeds it (motion samples,
event start/end, shocks, low storage). Settings → Detection log shows it
newest first; **Copy** puts it in the clipboard as text, for a tester to
paste in a message.

### 21.4 Files

| File | Role |
|---|---|
| `lib/detection/event_recorder.dart` | events → clips (before, extend, after, cut) |
| `lib/detection/detection_controller.dart` | wires detectors, settings, free space, notification, log |
| `lib/detection/detection_log.dart` | the detection log (grouping, storage) |
| `lib/ui/detection_log_screen.dart` | showing and copying the log |
| `android/.../MotionDetector.kt` | brightness grid, reference, zone, wind filter, thumbnail |
| `android/.../GaplessRecorder.kt` | the `ImageReader` output, `setMotionConfig` |
| `lib/ui/zone_screen.dart` | drawing the zone |
| `lib/clips/clip.dart` | `ClipTrigger`, `thumbnail` (saved in `clip.json`) |

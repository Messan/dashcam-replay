# Dashcam Replay

A dashcam app that continuously records the camera into a rolling buffer (2 minutes by default) and lets you instantly replay the last 15s, 30s, 1m or 1m50, while recording keeps running.

Built with Flutter for Android, iOS and the web.

## Status

Phase 1 (prototype, pure Dart):
- Full-screen live preview (portrait and landscape) with REC indicator and buffer counter
- Continuous recording in 5s segments into a ring buffer
- Time buttons (15s, 30s, 1m, 1m50). By default they **save a clip** of the last N seconds while the live view continues; a setting switches them to **open replay** instead
- Saved clips screen (play, delete); clips persist on phones, browser keeps them until the tab closes
- Replay screen with timeline, ±5s, pause, slow motion, back to live

Known Phase 1 limitation: a small gap at each segment switch (the recorder is restarted). Phase 2 replaces it with a gapless native recorder.

## Run

```
flutter pub get
flutter run -d chrome      # browser, uses the webcam
flutter run                # connected Android device
flutter test               # unit tests
```

## Code layout

| Folder | Content |
|---|---|
| `lib/recording/` | Segment recorder (camera) and ring buffer |
| `lib/clips/` | Saving and listing clips |
| `lib/settings/` | User settings (time-button action) |
| `lib/replay/` | Replay controller (plays segments in sequence) |
| `lib/platform/` | Phone vs browser differences (files vs blob URLs) |
| `lib/ui/` | Live and replay screens, HUD widgets |

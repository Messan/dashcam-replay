/// Exporting a saved clip as one video file, per platform:
/// * Android: saved in the gallery (`clip_export_io.dart` + Kotlin
///   `ClipExporter.kt`);
/// * browser: downloaded, or shared on phones (`clip_export_web.dart`);
/// * iPhone app: not yet (Phase 4).
library;

export 'clip_export_io.dart'
    if (dart.library.js_interop) 'clip_export_web.dart';

/// Platform-specific helpers for segment files.
///
/// FLUTTER CONCEPT: conditional import
/// Phones store segments as real files (`dart:io`), but `dart:io` doesn't
/// exist in the browser, where segments are in-memory `blob:` URLs.
/// This line picks the right implementation when the app is compiled:
/// the web build gets `segment_files_web.dart`, phones get the `_io` one.
/// Both files expose exactly the same functions.
library;

export 'segment_files_io.dart'
    if (dart.library.js_interop) 'segment_files_web.dart';

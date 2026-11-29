/// How video is cut into segments, per platform.
///
/// * Phones (`_io`): the camera plugin's recorder is stopped and restarted
///   every segment (small gap at each switch; Phase 2 replaces it with a
///   gapless native recorder).
/// * Browser (`_web`): two MediaRecorders take turns with a short overlap,
///   so there is always one recording: no gap.
///
/// Both files expose the same `recordSegments` function (see the
/// conditional-import explanation in `segment_files.dart`).
library;

export 'segment_capture_io.dart'
    if (dart.library.js_interop) 'segment_capture_web.dart';

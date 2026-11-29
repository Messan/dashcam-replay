import 'dart:io';

import 'package:video_player/video_player.dart';

// Android / iOS: segments are MP4 files in the app's cache folder.

VideoPlayerController videoControllerFor(String path) =>
    VideoPlayerController.file(File(path));

Future<void> deleteSegmentFile(String path) async {
  try {
    await File(path).delete();
  } catch (_) {
    // Already gone: nothing to do.
  }
}

/// MP4 files support accurate seeking inside a segment.
const bool canSeekWithinSegment = true;

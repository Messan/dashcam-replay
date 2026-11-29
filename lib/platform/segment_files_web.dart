import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

// Browser: segments are WebM videos kept in memory, addressed by `blob:` URLs.

VideoPlayerController videoControllerFor(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));

/// Frees the memory held by the blob. Without this, memory would grow forever.
Future<void> deleteSegmentFile(String path) async {
  web.URL.revokeObjectURL(path);
}

/// WebM files produced by the browser's recorder have no seek index, so
/// seeking inside them is unreliable. In the browser, replay therefore
/// starts at the beginning of the segment containing the requested time
/// (at most one segment length earlier than asked).
const bool canSeekWithinSegment = false;

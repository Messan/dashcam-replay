import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

import '../clips/clip.dart';
import '../clips/clip_storage.dart';
import '../recording/segment.dart';

// Browser: segments are WebM videos kept in memory, addressed by `blob:` URLs.
// Saved clips simply keep their blobs alive ("pinned") until deleted or until
// the tab is closed/reloaded.

/// Blob URLs that belong to a saved clip and must not be freed.
final Set<String> _pinned = {};

VideoPlayerController videoControllerFor(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));

/// Frees the memory held by the blob. Without this, memory would grow forever.
Future<void> deleteSegmentFile(String path) async {
  if (_pinned.contains(path)) return; // Still used by a saved clip.
  web.URL.revokeObjectURL(path);
}

/// WebM files produced by the browser's recorder have no seek index, so
/// seeking inside them is unreliable. In the browser, replay therefore
/// starts at the beginning of the segment containing the requested time
/// (at most one segment length earlier than asked).
const bool canSeekWithinSegment = false;

ClipStorage createClipStorage() => _MemoryClipStorage();

class _MemoryClipStorage implements ClipStorage {
  @override
  bool get persistent => false;

  @override
  Future<List<Segment>> keepSegments(
      String clipId, List<Segment> segments) async {
    _pinned.addAll(segments.map((s) => s.path));
    return segments;
  }

  @override
  Future<void> saveIndex(Clip clip) async {}

  @override
  Future<List<Clip>> loadAll() async => [];

  @override
  Future<void> delete(Clip clip) async {
    for (final s in clip.segments) {
      _pinned.remove(s.path);
      web.URL.revokeObjectURL(s.path);
    }
  }
}

import 'dart:typed_data';

import '../recording/segment.dart';
import 'clip.dart';

/// Where saved clips live. One implementation per platform
/// (see lib/platform/): files on the phone, memory in the browser.
abstract class ClipStorage {
  /// True when clips survive an app restart (phone), false in the browser.
  bool get persistent;

  /// Makes [segments] safe from the ring buffer (copy on phone, pin in
  /// browser) and returns the segments to use from now on.
  Future<List<Segment>> keepSegments(String clipId, List<Segment> segments);

  /// Stores a JPEG [jpeg] as the clip's thumbnail; returns its path (or
  /// `blob:` URL), to put in [Clip.thumbnail].
  Future<String> saveThumbnail(String clipId, Uint8List jpeg);

  Future<void> saveIndex(Clip clip);

  Future<List<Clip>> loadAll();

  Future<void> delete(Clip clip);
}

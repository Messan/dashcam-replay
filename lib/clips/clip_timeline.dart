import 'package:flutter/foundation.dart';

import '../recording/segment.dart';
import '../recording/segment_timeline.dart';
import 'clip.dart';

/// Lets the replay player play a saved clip (a fixed list of segments).
class ClipTimeline extends ChangeNotifier implements SegmentTimeline {
  ClipTimeline(this.clip);

  final Clip clip;

  @override
  List<Segment> get segments => clip.segments;

  @override
  DateTime? get oldestStart =>
      clip.segments.isEmpty ? null : clip.segments.first.start;

  @override
  (int, Duration)? locate(DateTime t) => locateIn(clip.segments, t);

  // A clip's files are never deleted automatically: nothing to hold.
  @override
  void hold() {}

  @override
  void release() {}

  @override
  void keepFrom(Object owner, DateTime from) {}

  @override
  void unkeep(Object owner) {}
}

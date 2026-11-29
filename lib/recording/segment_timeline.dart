import 'package:flutter/foundation.dart';

import 'segment.dart';

/// Anything the replay player can play: the live ring buffer, or a saved clip.
///
/// DART CONCEPT: abstract class used as an *interface*
/// It lists what an object must offer, without saying how. `RingBuffer` and
/// `ClipTimeline` both "implement" it, so the replay screen can play either
/// one without knowing which it got.
abstract class SegmentTimeline implements Listenable {
  /// Segments, oldest first.
  List<Segment> get segments;

  DateTime? get oldestStart;

  /// Which segment contains [t], and where inside it (null = after the end).
  (int, Duration)? locate(DateTime t);

  /// Keep all segments from being deleted (e.g. while a clip is saved).
  void hold();
  void release();

  /// Keep the segments from [from] onwards (older ones may be deleted).
  /// The replay calls it with the segment it plays, so the buffer does not
  /// grow without limit while a replay stays open. [owner] identifies the
  /// caller; [unkeep] ends it.
  void keepFrom(Object owner, DateTime from);
  void unkeep(Object owner);
}

/// Shared implementation of [SegmentTimeline.locate].
(int, Duration)? locateIn(List<Segment> segments, DateTime t) {
  for (var i = 0; i < segments.length; i++) {
    final s = segments[i];
    if (t.isBefore(s.start)) return (i, Duration.zero); // before / in a gap
    if (s.contains(t)) return (i, t.difference(s.start));
  }
  return null;
}

import 'package:flutter/foundation.dart';

import 'segment.dart';
import 'segment_timeline.dart';

/// Keeps the most recent segments and throws away the old ones.
///
/// FLUTTER CONCEPT: `ChangeNotifier`
/// A ChangeNotifier is an object that can tell the UI "I changed, redraw
/// yourself". It calls `notifyListeners()`, and widgets that listen to it
/// (with `ListenableBuilder`) rebuild automatically. It's built into Flutter,
/// so we don't need any extra state-management package.
class RingBuffer extends ChangeNotifier implements SegmentTimeline {
  RingBuffer({required Duration maxDuration, required this.onEvict})
      // ignore: prefer_initializing_formals (the public name reads better)
      : _maxDuration = maxDuration;

  Duration _maxDuration;

  /// How much history to keep (a setting: it can change at any time).
  Duration get maxDuration => _maxDuration;
  set maxDuration(Duration value) {
    if (value == _maxDuration) return;
    _maxDuration = value;
    _trim();
    notifyListeners();
  }

  /// Called when a segment is dropped, so its file can be deleted.
  final void Function(Segment segment) onEvict;

  final List<Segment> _segments = [];

  /// While > 0, old segments are kept even past [maxDuration]. Replay and
  /// clip saving use this so the video they need isn't deleted under them.
  int _holds = 0;

  /// Times from which segments must be kept, per replay (see [keepFrom]).
  final Map<Object, DateTime> _keepFrom = {};

  /// Read-only view of the segments, oldest first.
  @override
  List<Segment> get segments => List.unmodifiable(_segments);

  bool get isEmpty => _segments.isEmpty;

  @override
  DateTime? get oldestStart => _segments.isEmpty ? null : _segments.first.start;

  /// How far back in time we can go from [now].
  Duration available(DateTime now) {
    final oldest = oldestStart;
    return oldest == null ? Duration.zero : now.difference(oldest);
  }

  void add(Segment segment) {
    _segments.add(segment);
    _trim();
    notifyListeners();
  }

  /// Prevent deletion of old segments (call [release] when done).
  @override
  void hold() => _holds++;

  @override
  void release() {
    if (_holds > 0) _holds--;
    _trim();
    notifyListeners();
  }

  /// Finds which segment contains time [t], and where inside it.
  ///
  /// Returns `null` when [t] is newer than anything recorded (i.e. "live").
  /// If [t] is older than the buffer, returns the very first segment.
  ///
  /// DART CONCEPT: the return type `(int, Duration)?` is a *record*: a small
  /// anonymous tuple. Read it with `result.$1` and `result.$2`.
  @override
  void keepFrom(Object owner, DateTime from) {
    _keepFrom[owner] = from;
    _trim();
  }

  @override
  void unkeep(Object owner) {
    _keepFrom.remove(owner);
    _trim();
    notifyListeners();
  }

  @override
  (int, Duration)? locate(DateTime t) => locateIn(_segments, t);

  void clear() {
    for (final s in _segments) {
      onEvict(s);
    }
    _segments.clear();
    notifyListeners();
  }

  /// Drop the oldest segment as long as the remaining ones still cover
  /// [maxDuration]. So we always keep *at least* maxDuration of history.
  /// A segment a replay still needs (see [keepFrom]) is never dropped.
  void _trim() {
    if (_holds > 0) return;
    while (_segments.length > 1 &&
        _segments.last.end.difference(_segments[1].start) >= maxDuration &&
        _keepFrom.values.every((t) => !_segments.first.end.isAfter(t))) {
      onEvict(_segments.removeAt(0));
    }
  }
}

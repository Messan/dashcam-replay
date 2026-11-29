import 'package:flutter/foundation.dart';

import 'segment.dart';

/// Keeps the most recent segments and throws away the old ones.
///
/// FLUTTER CONCEPT: `ChangeNotifier`
/// A ChangeNotifier is an object that can tell the UI "I changed, redraw
/// yourself". It calls `notifyListeners()`, and widgets that listen to it
/// (with `ListenableBuilder`) rebuild automatically. It's built into Flutter,
/// so we don't need any extra state-management package.
class RingBuffer extends ChangeNotifier {
  RingBuffer({required this.maxDuration, required this.onEvict});

  /// How much history to keep.
  final Duration maxDuration;

  /// Called when a segment is dropped, so its file can be deleted.
  final void Function(Segment segment) onEvict;

  final List<Segment> _segments = [];

  /// While > 0, old segments are kept even past [maxDuration]. The replay
  /// screen uses this so the video it is playing isn't deleted under it.
  int _holds = 0;

  /// Read-only view of the segments, oldest first.
  List<Segment> get segments => List.unmodifiable(_segments);

  bool get isEmpty => _segments.isEmpty;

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
  void hold() => _holds++;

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
  (int, Duration)? locate(DateTime t) {
    for (var i = 0; i < _segments.length; i++) {
      final s = _segments[i];
      if (t.isBefore(s.start)) return (i, Duration.zero); // before / in a gap
      if (s.contains(t)) return (i, t.difference(s.start));
    }
    return null;
  }

  void clear() {
    for (final s in _segments) {
      onEvict(s);
    }
    _segments.clear();
    notifyListeners();
  }

  /// Drop the oldest segment as long as the remaining ones still cover
  /// [maxDuration]. So we always keep *at least* maxDuration of history.
  void _trim() {
    if (_holds > 0) return;
    while (_segments.length > 1 &&
        _segments.last.end.difference(_segments[1].start) >= maxDuration) {
      onEvict(_segments.removeAt(0));
    }
  }
}

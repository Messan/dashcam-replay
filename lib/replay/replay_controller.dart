import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../platform/segment_files.dart';
import '../recording/segment.dart';
import '../recording/segment_timeline.dart';

/// Plays the buffered segments one after another, starting at a given time.
///
/// To keep the switch between segments short, the *next* segment is loaded
/// in advance while the current one plays ("preloading").
///
/// Segments are remembered as objects, not as positions in the list: the
/// live buffer keeps dropping its oldest segments while a replay is open,
/// which shifts the positions.
class ReplayController extends ChangeNotifier {
  ReplayController(this.buffer, {this.endAt});

  /// The live ring buffer or a saved clip.
  final SegmentTimeline buffer;

  /// Optional stop point (end of a clip). Playback pauses there.
  final DateTime? endAt;

  DateTime? _startAt;

  static const List<double> speeds = [1.0, 0.5, 0.25];

  VideoPlayerController? _current;
  Segment? _segment;

  VideoPlayerController? _next;
  Segment? _nextSegment;
  Future<void>? _nextReady;

  /// Position of the playing segment in the timeline (-1 if gone).
  int get _index {
    final s = _segment;
    return s == null ? -1 : buffer.segments.indexOf(s);
  }

  double _speed = 1.0;
  bool _paused = false;
  bool _reachedEnd = false;
  bool _advancing = false;
  bool _disposed = false;
  String? _error;

  /// Increases on every jump, so a slow load from an older jump is ignored.
  int _generation = 0;

  VideoPlayerController? get video => _current;
  double get speed => _speed;
  bool get paused => _paused;
  String? get error => _error;

  /// True when playback ran past the last segment (caught up with live, or end of clip).
  bool get reachedEnd => _reachedEnd;

  /// Wall-clock time of the frame currently on screen.
  DateTime? get playheadTime {
    final c = _current;
    final seg = _segment;
    if (c == null || seg == null) return null;
    var pos = c.value.position;
    if (pos > seg.duration) pos = seg.duration;
    return seg.start.add(pos);
  }

  /// Start replaying from [target].
  Future<void> begin(DateTime target) async {
    _startAt = target;
    await jumpTo(target);
  }

  Future<void> jumpTo(DateTime target) async {
    final end = endAt;
    final hit = (end != null && !target.isBefore(end)) ? null : buffer.locate(target);
    if (hit == null) {
      _stopAtEnd();
      return;
    }
    _reachedEnd = false;
    await _open(buffer.segments[hit.$1], hit.$2);
  }

  /// Ran past the end: pause and flag it (the screen decides what to do).
  void _stopAtEnd() {
    if (_reachedEnd) return;
    _reachedEnd = true;
    _paused = true;
    _current?.pause();
    _notify();
  }

  Future<void> skip(Duration delta) async {
    final now = playheadTime;
    if (now != null) await jumpTo(now.add(delta));
  }

  Future<void> togglePause() async {
    // At the end of a clip, "Play" starts it again from the beginning.
    if (_reachedEnd && _startAt != null) {
      _paused = false;
      await jumpTo(_startAt!);
      return;
    }
    _paused = !_paused;
    final c = _current;
    if (c != null) _paused ? await c.pause() : await c.play();
    _notify();
  }

  Future<void> cycleSpeed() async {
    final i = speeds.indexOf(_speed);
    _speed = speeds[(i + 1) % speeds.length];
    await _current?.setPlaybackSpeed(_speed);
    _notify();
  }

  Future<void> _open(Segment segment, Duration offset) async {
    final gen = ++_generation;
    // Keep this segment and the newer ones while we play them.
    buffer.keepFrom(this, segment.start);

    final VideoPlayerController c;
    final Future<void> ready;
    if (identical(_nextSegment, segment) && _next != null) {
      c = _next!;
      ready = _nextReady!;
      _next = null;
      _nextSegment = null;
      _nextReady = null;
    } else {
      c = videoControllerFor(segment.path);
      ready = c.initialize();
    }

    try {
      await ready;
      if (gen != _generation || _disposed) {
        await c.dispose();
        return;
      }
      if (canSeekWithinSegment && offset > Duration.zero) {
        await c.seekTo(offset);
      }
      await c.setPlaybackSpeed(_speed);
      if (!_paused) await c.play();
    } catch (e) {
      if (gen == _generation) {
        _error = 'Cannot play segment: $e';
        _notify();
      }
      await c.dispose();
      return;
    }

    final old = _current;
    old?.removeListener(_onVideoTick);
    _current = c;
    _segment = segment;
    _error = null;
    c.addListener(_onVideoTick);
    _notify();
    await old?.dispose();
    _preload();
  }

  /// Loads the segment after the current one, if it is already recorded.
  void _preload() {
    final segs = buffer.segments;
    final i = _index + 1;
    final next = i > 0 && i < segs.length ? segs[i] : null;
    if (next != null && identical(next, _nextSegment)) return;
    _next?.dispose();
    _next = null;
    _nextSegment = null;
    _nextReady = null;
    if (next == null) return; // Will be created on demand.
    final c = videoControllerFor(next.path);
    _next = c;
    _nextSegment = next;
    _nextReady = c.initialize();
  }

  /// Called by the video player many times per second.
  void _onVideoTick() {
    final c = _current;
    if (c == null) return;
    final v = c.value;
    if (v.hasError) _error = v.errorDescription;
    final end = endAt;
    final ph = playheadTime;
    if (end != null && ph != null && !ph.isBefore(end)) {
      _stopAtEnd(); // End of the clip reached in the middle of a segment.
    } else if ((v.isCompleted || _nextSegmentStarted(ph)) &&
        !_advancing &&
        !_reachedEnd) {
      _advancing = true;
      _advance().whenComplete(() => _advancing = false);
    }
    _notify();
  }

  /// Browser segments overlap a little (see `segment_capture_web.dart`):
  /// switch as soon as the playhead reaches the start of the next one,
  /// rather than at the end of the current one, so nothing is shown twice.
  /// (Phone segments don't overlap, so this never triggers there.)
  bool _nextSegmentStarted(DateTime? playhead) {
    final segs = buffer.segments;
    final next = _index + 1;
    return playhead != null &&
        next > 0 &&
        next < segs.length &&
        !playhead.isBefore(segs[next].start);
  }

  Future<void> _advance() async {
    final segs = buffer.segments;
    final next = _index + 1;
    if (next > 0 && next < segs.length) {
      await _open(segs[next], Duration.zero);
    } else {
      _stopAtEnd(); // Nothing newer recorded yet / end of clip.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _current?.removeListener(_onVideoTick);
    _current?.dispose();
    _next?.dispose();
    buffer.unkeep(this);
    super.dispose();
  }
}

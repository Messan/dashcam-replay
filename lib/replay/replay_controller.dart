import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../platform/segment_files.dart';
import '../recording/segment_timeline.dart';

/// Plays the buffered segments one after another, starting at a given time.
///
/// To keep the switch between segments short, the *next* segment is loaded
/// in advance while the current one plays ("preloading").
class ReplayController extends ChangeNotifier {
  ReplayController(this.buffer, {this.endAt});

  /// The live ring buffer or a saved clip.
  final SegmentTimeline buffer;

  /// Optional stop point (end of a clip). Playback pauses there.
  final DateTime? endAt;

  DateTime? _startAt;

  static const List<double> speeds = [1.0, 0.5, 0.25];

  VideoPlayerController? _current;
  int _index = 0;

  VideoPlayerController? _next;
  int? _nextIndex;
  Future<void>? _nextReady;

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
    final segs = buffer.segments;
    if (c == null || _index >= segs.length) return null;
    final seg = segs[_index];
    var pos = c.value.position;
    if (pos > seg.duration) pos = seg.duration;
    return seg.start.add(pos);
  }

  /// Start replaying from [target].
  Future<void> begin(DateTime target) async {
    _startAt = target;
    buffer.hold(); // Keep segments alive while we replay them.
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
    await _open(hit.$1, hit.$2);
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

  Future<void> _open(int index, Duration offset) async {
    final gen = ++_generation;
    final segs = buffer.segments;

    final VideoPlayerController c;
    final Future<void> ready;
    if (_nextIndex == index && _next != null) {
      c = _next!;
      ready = _nextReady!;
      _next = null;
      _nextIndex = null;
      _nextReady = null;
    } else {
      c = videoControllerFor(segs[index].path);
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
    _index = index;
    _error = null;
    c.addListener(_onVideoTick);
    _notify();
    await old?.dispose();
    _preload(index + 1);
  }

  void _preload(int index) {
    if (_nextIndex == index) return;
    _next?.dispose();
    _next = null;
    _nextIndex = null;
    _nextReady = null;
    final segs = buffer.segments;
    if (index >= segs.length) return; // Will be created on demand.
    final c = videoControllerFor(segs[index].path);
    _next = c;
    _nextIndex = index;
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
        next < segs.length &&
        !playhead.isBefore(segs[next].start);
  }

  Future<void> _advance() async {
    final next = _index + 1;
    if (next < buffer.segments.length) {
      await _open(next, Duration.zero);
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
    buffer.release();
    super.dispose();
  }
}

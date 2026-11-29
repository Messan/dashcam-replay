import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../platform/segment_files.dart';
import '../recording/ring_buffer.dart';

/// Plays the buffered segments one after another, starting at a given time.
///
/// To keep the switch between segments short, the *next* segment is loaded
/// in advance while the current one plays ("preloading").
class ReplayController extends ChangeNotifier {
  ReplayController(this.buffer);

  final RingBuffer buffer;

  static const List<double> speeds = [1.0, 0.5, 0.25];

  VideoPlayerController? _current;
  int _index = 0;

  VideoPlayerController? _next;
  int? _nextIndex;
  Future<void>? _nextReady;

  double _speed = 1.0;
  bool _paused = false;
  bool _reachedLive = false;
  bool _advancing = false;
  bool _disposed = false;
  String? _error;

  /// Increases on every jump, so a slow load from an older jump is ignored.
  int _generation = 0;

  VideoPlayerController? get video => _current;
  double get speed => _speed;
  bool get paused => _paused;
  String? get error => _error;

  /// True when replay has caught up with the present: the UI goes back to live.
  bool get reachedLive => _reachedLive;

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
    buffer.hold(); // Keep segments alive while we replay them.
    await jumpTo(target);
  }

  Future<void> jumpTo(DateTime target) async {
    final hit = buffer.locate(target);
    if (hit == null) {
      _reachedLive = true;
      _notify();
      return;
    }
    await _open(hit.$1, hit.$2);
  }

  Future<void> skip(Duration delta) async {
    final now = playheadTime;
    if (now != null) await jumpTo(now.add(delta));
  }

  Future<void> togglePause() async {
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
    if (v.isCompleted && !_advancing) {
      _advancing = true;
      _advance().whenComplete(() => _advancing = false);
    }
    _notify();
  }

  Future<void> _advance() async {
    final next = _index + 1;
    if (next < buffer.segments.length) {
      await _open(next, Duration.zero);
    } else {
      _reachedLive = true; // Nothing newer recorded yet.
      _notify();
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

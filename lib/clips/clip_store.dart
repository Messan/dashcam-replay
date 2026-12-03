import 'dart:async';

import 'package:flutter/foundation.dart';

import '../recording/ring_buffer.dart';
import '../recording/segment.dart';
import 'clip.dart';
import 'clip_storage.dart';

/// Saves "the last N seconds" as clips and keeps the list of saved clips.
///
/// When the user taps "30s", the segment currently being recorded isn't in
/// the buffer yet. So a save request waits until the buffer has footage up
/// to the moment of the tap, then copies the matching segments.
class ClipStore extends ChangeNotifier {
  ClipStore({
    required this.buffer,
    required this.storage,
    required this.segmentLength,
    this.maxAutoClips = 50,
  });

  final RingBuffer buffer;
  final ClipStorage storage;
  final Duration segmentLength;

  /// Automatic clips (detections) kept; beyond, the oldest ones are
  /// deleted. Clips saved with a time button are never deleted.
  final int maxAutoClips;

  final List<Clip> _clips = [];
  final List<_Request> _pending = [];

  /// Saved clips, newest first.
  List<Clip> get clips => List.unmodifiable(_clips);

  /// Number of clips waiting for the current segment to finish.
  int get pendingCount => _pending.length;

  Future<void> load() async {
    try {
      _clips
        ..clear()
        ..addAll(await storage.loadAll())
        ..sort((a, b) => b.to.compareTo(a.to));
    } catch (_) {
      // Unreadable storage: start with an empty list.
    }
    notifyListeners();
  }

  /// Save the last [back] of video. Completes with the clip (or null if
  /// nothing could be saved) once the footage is available.
  Future<Clip?> saveLast(Duration back, {DateTime? now}) {
    final to = now ?? DateTime.now();
    return saveRange(to.subtract(back), to, now: now);
  }

  /// Save the video from [from] to [to] (used by automatic detection).
  /// Waits until the buffer has footage up to [to].
  Future<Clip?> saveRange(
    DateTime from,
    DateTime to, {
    ClipTrigger trigger = ClipTrigger.manual,
    Uint8List? thumbnail,
    DateTime? now,
  }) {
    final request = _Request(
      from: from,
      to: to,
      trigger: trigger,
      thumbnail: thumbnail,
    );
    if (_pending.isEmpty) buffer.addListener(_check);
    _pending.add(request);
    buffer.hold(); // Don't let the needed segments be deleted meanwhile.
    // Safety net: if recording stops, save whatever exists after a while.
    final untilTo = to.difference(now ?? DateTime.now());
    request.timeout = Timer(
      (untilTo.isNegative ? Duration.zero : untilTo) + segmentLength * 3,
      () => _finish(request),
    );
    notifyListeners();
    _check();
    return request.done.future;
  }

  Future<void> delete(Clip clip) async {
    _clips.remove(clip);
    notifyListeners();
    await storage.delete(clip);
  }

  /// Called every time the buffer changes (a new segment arrived).
  void _check() {
    final segs = buffer.segments;
    if (segs.isEmpty) return;
    final recordedUntil = segs.last.end;
    for (final r in List.of(_pending)) {
      if (!recordedUntil.isBefore(r.to)) _finish(r);
    }
  }

  Future<void> _finish(_Request r) async {
    if (r.started) return;
    r.started = true;
    r.timeout?.cancel();

    final parts = [
      for (final s in buffer.segments)
        if (s.end.isAfter(r.from) && s.start.isBefore(r.to)) s,
    ];

    Clip? clip;
    try {
      if (parts.isNotEmpty) {
        final prefix = r.trigger.automatic ? r.trigger.name : 'clip';
        final id = '${prefix}_${r.to.millisecondsSinceEpoch}';
        final List<Segment> kept = await storage.keepSegments(id, parts);
        final jpeg = r.thumbnail;
        clip = Clip(
          id: id,
          from: r.from,
          to: r.to,
          segments: kept,
          trigger: r.trigger,
          thumbnail:
              jpeg == null ? null : await storage.saveThumbnail(id, jpeg),
        );
        await storage.saveIndex(clip);
        _clips
          ..add(clip)
          ..sort((a, b) => b.to.compareTo(a.to)); // newest first
        if (clip.trigger.automatic) await _pruneAutoClips();
      }
    } catch (_) {
      clip = null;
    }

    _pending.remove(r);
    if (_pending.isEmpty) buffer.removeListener(_check);
    buffer.release();
    notifyListeners();
    r.done.complete(clip);
  }

  /// Deletes the oldest automatic clips beyond [maxAutoClips].
  Future<void> _pruneAutoClips() async {
    final auto = [
      for (final c in _clips)
        if (c.trigger.automatic) c,
    ]; // newest first
    for (final old in auto.skip(maxAutoClips)) {
      _clips.remove(old);
      try {
        await storage.delete(old);
      } catch (_) {
        // Already gone.
      }
    }
  }

  /// Number of saved automatic clips.
  int get autoClipCount => _clips.where((c) => c.trigger.automatic).length;

  @override
  void dispose() {
    for (final r in _pending) {
      r.timeout?.cancel();
    }
    buffer.removeListener(_check);
    super.dispose();
  }
}

class _Request {
  _Request({
    required this.from,
    required this.to,
    required this.trigger,
    required this.thumbnail,
  });

  final DateTime from;
  final DateTime to;
  final ClipTrigger trigger;
  final Uint8List? thumbnail;
  final Completer<Clip?> done = Completer<Clip?>();
  Timer? timeout;
  bool started = false;
}

import 'package:flutter/foundation.dart';

import '../clips/clip.dart';
import '../clips/clip_store.dart';
import '../recording/segment_timeline.dart';

/// Turns detections (motion in the image, shocks) into saved clips.
///
/// A detection starts an *event*. The clip covers:
///  - [EventTiming.before] of video recorded before the detection (taken
///    from the ring buffer, which is why it can start in the past);
///  - everything while the detection goes on: each new [activity] pushes the
///    end further;
///  - [EventTiming.after] after the last activity (a countdown, reset by
///    each activity).
///
/// ```
/// before   detection      activity   activity          end
///   |<-10s->|---------------|----------|<----- 30s ----->|
///   [================= saved clip ======================]
/// ```
///
/// A very long event is cut every [EventTiming.maxLength]: a clip is saved
/// and the next one starts right where it ends (the event goes on). An
/// event that starts just after another one never re-saves the previous
/// clip's footage.
///
/// Time is passed in explicitly ([activity], [tick]) instead of read from
/// the clock, so tests can replay a whole visit in a few lines. In the app,
/// `DetectionController` calls [tick] every second.
class EventRecorder extends ChangeNotifier {
  EventRecorder({required this.clips, required this.timeline});

  final ClipStore clips;

  /// The ring buffer: asked to keep the event's footage while it lasts.
  final SegmentTimeline timeline;

  _Event? _event;
  DateTime? _lastSavedTo;
  final Map<ClipTrigger, int> _counts = {};
  bool _lowStorage = false;

  /// True while an event (a "visit") is being recorded.
  bool get active => _event != null;

  /// What started the current event.
  ClipTrigger? get activeTrigger => _event?.trigger;

  /// When the current event was detected.
  DateTime? get activeSince => _event?.detectedAt;

  /// Events of this kind detected since the app started (shown in the
  /// notification: "3 visits").
  int countOf(ClipTrigger trigger) => _counts[trigger] ?? 0;

  /// True when the last detection was ignored because the phone is almost
  /// full (see [activity]'s `hasRoom`).
  bool get lowStorage => _lowStorage;

  /// Something was detected at [at]. Starts an event, or extends the
  /// current one. [thumbnail]: a JPEG of the detection moment (kept for
  /// the first clip of the event). [hasRoom]: false when the phone is
  /// almost full; a new event is then not started.
  void activity(
    DateTime at, {
    required ClipTrigger trigger,
    required EventTiming timing,
    Uint8List? thumbnail,
    bool hasRoom = true,
  }) {
    final event = _event;
    if (event != null) {
      final end = at.add(timing.after);
      if (end.isAfter(event.end)) event.end = end;
      event.thumbnail ??= thumbnail;
      return;
    }
    if (!hasRoom) {
      if (!_lowStorage) {
        _lowStorage = true;
        notifyListeners();
      }
      return;
    }
    _lowStorage = false;
    var start = at.subtract(timing.before);
    final previous = _lastSavedTo;
    if (previous != null && start.isBefore(previous)) start = previous;
    _event = _Event(
      trigger: trigger,
      detectedAt: at,
      chunkStart: start,
      end: at.add(timing.after),
      maxLength: timing.maxLength,
      thumbnail: thumbnail,
    );
    _counts[trigger] = countOf(trigger) + 1;
    // Keep the footage from the start of the clip until it is saved, even
    // if the event lasts longer than the buffer.
    timeline.keepFrom(this, start);
    notifyListeners();
  }

  /// Time passes: ends the event after its countdown, or cuts it at the
  /// maximum length.
  void tick(DateTime now) {
    final event = _event;
    if (event == null) return;
    final chunkEnd = event.chunkStart.add(event.maxLength);
    if (!now.isBefore(event.end) && !event.end.isAfter(chunkEnd)) {
      _save(event, event.chunkStart, event.end);
      _endEvent();
    } else if (!now.isBefore(chunkEnd)) {
      _save(event, event.chunkStart, chunkEnd);
      event.chunkStart = chunkEnd;
      timeline.keepFrom(this, chunkEnd);
    }
  }

  /// Ends the current event now (detection turned off, recording stopped):
  /// saves what was recorded so far.
  void flush(DateTime now) {
    final event = _event;
    if (event == null) return;
    final end = now.isBefore(event.end) ? now : event.end;
    if (end.isAfter(event.chunkStart)) _save(event, event.chunkStart, end);
    _endEvent();
  }

  void _save(_Event event, DateTime from, DateTime to) {
    _lastSavedTo = to;
    // ClipStore holds the buffer itself until the copy is done.
    clips.saveRange(
      from,
      to,
      trigger: event.trigger,
      thumbnail: event.thumbnail,
    );
    event.thumbnail = null; // only on the first clip of the event
  }

  void _endEvent() {
    _event = null;
    timeline.unkeep(this);
    notifyListeners();
  }

  @override
  void dispose() {
    timeline.unkeep(this);
    super.dispose();
  }
}

/// How much video an event keeps around a detection.
class EventTiming {
  const EventTiming({
    required this.before,
    required this.after,
    required this.maxLength,
  });

  /// Kept before the detection (from the ring buffer).
  final Duration before;

  /// Kept after the last activity.
  final Duration after;

  /// A longer event is split into clips of this length.
  final Duration maxLength;
}

class _Event {
  _Event({
    required this.trigger,
    required this.detectedAt,
    required this.chunkStart,
    required this.end,
    required this.maxLength,
    required this.thumbnail,
  });

  final ClipTrigger trigger;
  final DateTime detectedAt;
  final Duration maxLength;

  /// Start of the clip being recorded (moves on at each cut).
  DateTime chunkStart;

  /// When the event ends if nothing else happens.
  DateTime end;

  Uint8List? thumbnail;
}

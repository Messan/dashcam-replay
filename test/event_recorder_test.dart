// Unit tests for automatic clips around detections (EventRecorder).
// Time is passed explicitly, so a whole "visit" replays instantly.
// Run with: flutter test

import 'dart:typed_data';

import 'package:dashcam_replay/clips/clip.dart';
import 'package:dashcam_replay/clips/clip_store.dart';
import 'package:dashcam_replay/detection/event_recorder.dart';
import 'package:dashcam_replay/recording/ring_buffer.dart';
import 'package:dashcam_replay/recording/segment.dart';
import 'package:flutter_test/flutter_test.dart';

import 'clip_store_test.dart' show FakeStorage;

final t0 = DateTime(2026, 1, 1, 12);
DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

/// A clip store that only records what it was asked to save.
class SpyClipStore extends ClipStore {
  SpyClipStore(RingBuffer buffer)
      : super(
          buffer: buffer,
          storage: FakeStorage(),
          segmentLength: const Duration(seconds: 5),
        );

  final saved = <(DateTime, DateTime, ClipTrigger, Uint8List?)>[];

  @override
  Future<Clip?> saveRange(
    DateTime from,
    DateTime to, {
    ClipTrigger trigger = ClipTrigger.manual,
    Uint8List? thumbnail,
    DateTime? now,
  }) async {
    saved.add((from, to, trigger, thumbnail));
    return null;
  }
}

const timing = EventTiming(
  before: Duration(seconds: 10),
  after: Duration(seconds: 30),
  maxLength: Duration(minutes: 5),
);

void main() {
  late RingBuffer buffer;
  late SpyClipStore clips;
  late EventRecorder events;

  setUp(() {
    buffer = RingBuffer(maxDuration: const Duration(seconds: 20), onEvict: (_) {});
    clips = SpyClipStore(buffer);
    events = EventRecorder(clips: clips, timeline: buffer);
  });

  void motion(int s, {Uint8List? thumb}) => events.activity(at(s),
      trigger: ClipTrigger.motion, timing: timing, thumbnail: thumb);

  test('a visit: 10 s before, extended while it moves, 30 s after', () {
    final thumb = Uint8List.fromList([7]);
    motion(100, thumb: thumb); // the tortoise appears
    expect(events.active, isTrue);
    motion(110);
    motion(140); // last movement
    events.tick(at(169));
    expect(clips.saved, isEmpty); // countdown not over: 30 s after 140
    events.tick(at(170));
    expect(clips.saved, [(at(90), at(170), ClipTrigger.motion, thumb)]);
    expect(events.active, isFalse);
    expect(events.countOf(ClipTrigger.motion), 1);
    expect(events.countOf(ClipTrigger.shock), 0);
  });

  test('a long visit is cut every maxLength, the event goes on', () {
    motion(0); // clip starts at -10 s
    for (var s = 0; s <= 600; s += 10) {
      motion(s);
      events.tick(at(s));
    }
    // Cut at -10+300 = 290, then at 590.
    expect(clips.saved.map((c) => (c.$1, c.$2)), [
      (at(-10), at(290)),
      (at(290), at(590)),
    ]);
    expect(clips.saved[1].$4, isNull); // thumbnail only on the first clip
    events.tick(at(630));
    expect(clips.saved.last.$1, at(590));
    expect(clips.saved.last.$2, at(630)); // 30 s after the last motion (600)
    expect(events.active, isFalse);
  });

  test('a new visit right after does not re-save the previous footage', () {
    motion(0);
    events.tick(at(30)); // ends: saved -10..30
    motion(35); // would start at 25, but 25..30 is already saved
    events.tick(at(65));
    expect(clips.saved.map((c) => (c.$1, c.$2)), [
      (at(-10), at(30)),
      (at(30), at(65)),
    ]);
    expect(events.countOf(ClipTrigger.motion), 2);
  });

  test('keeps the event footage in the buffer while it lasts', () {
    motion(12); // clip starts at 2 s
    // 60 s of segments in a 20 s buffer: without keepFrom, 0..40 would go.
    for (var i = 0; i < 12; i++) {
      buffer.add(Segment(
          path: 'seg_$i', start: at(5 * i), duration: const Duration(seconds: 5)));
    }
    expect(buffer.segments.first.path, 'seg_0'); // contains 2 s: kept
    events.tick(at(42)); // ends
    expect(buffer.segments.first.path, isNot('seg_0')); // trimmed again
  });

  test('flush saves what was recorded so far', () {
    motion(50);
    events.flush(at(60));
    expect(clips.saved.map((c) => (c.$1, c.$2)), [(at(40), at(60))]);
    expect(events.active, isFalse);
  });

  test('no new event when the phone is almost full', () {
    events.activity(at(0),
        trigger: ClipTrigger.motion, timing: timing, hasRoom: false);
    expect(events.active, isFalse);
    expect(events.lowStorage, isTrue);
    motion(10);
    expect(events.active, isTrue);
    expect(events.lowStorage, isFalse);
  });
}

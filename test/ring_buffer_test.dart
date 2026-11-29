// Unit tests for the ring buffer: pure Dart logic, no camera needed.
// Run with: flutter test

import 'package:dashcam_replay/recording/ring_buffer.dart';
import 'package:dashcam_replay/recording/segment.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 1, 1, 12);

/// Segment number [i], 5 seconds long, back to back.
Segment seg(int i) => Segment(
      path: 'seg_$i',
      start: t0.add(Duration(seconds: 5 * i)),
      duration: const Duration(seconds: 5),
    );

void main() {
  late List<String> evicted;
  late RingBuffer buffer;

  setUp(() {
    evicted = [];
    buffer = RingBuffer(
      maxDuration: const Duration(seconds: 20),
      onEvict: (s) => evicted.add(s.path),
    );
  });

  test('keeps at least maxDuration and evicts older segments', () {
    for (var i = 0; i < 10; i++) {
      buffer.add(seg(i));
    }
    // 20s max with 5s segments -> exactly 4 segments cover 20s.
    expect(buffer.segments.map((s) => s.path),
        ['seg_6', 'seg_7', 'seg_8', 'seg_9']);
    expect(evicted, ['seg_0', 'seg_1', 'seg_2', 'seg_3', 'seg_4', 'seg_5']);
  });

  test('hold() prevents eviction until release()', () {
    for (var i = 0; i < 4; i++) {
      buffer.add(seg(i)); // 0..20s: exactly full, nothing evicted yet
    }
    buffer.hold();
    for (var i = 4; i < 10; i++) {
      buffer.add(seg(i));
    }
    expect(buffer.segments.length, 10);
    expect(evicted, isEmpty);

    buffer.release();
    expect(buffer.segments.first.path, 'seg_6');
    expect(evicted.length, 6);
  });

  test('keepFrom() keeps only what a replay still needs', () {
    for (var i = 0; i < 4; i++) {
      buffer.add(seg(i));
    }
    // A replay plays seg_2 (starts at 10s): seg_2 and newer must stay.
    final replay = Object();
    buffer.keepFrom(replay, t0.add(const Duration(seconds: 10)));
    for (var i = 4; i < 10; i++) {
      buffer.add(seg(i));
    }
    // seg_0 and seg_1 could go; seg_2.. are kept although older than 20s.
    expect(buffer.segments.first.path, 'seg_2');
    expect(evicted, ['seg_0', 'seg_1']);

    buffer.unkeep(replay);
    expect(buffer.segments.first.path, 'seg_6');
  });

  test('locate() finds segment and offset', () {
    for (var i = 0; i < 4; i++) {
      buffer.add(seg(i));
    }
    final hit = buffer.locate(t0.add(const Duration(seconds: 12)));
    expect(hit, isNotNull);
    expect(hit!.$1, 2); // seg_2 covers 10s..15s
    expect(hit.$2, const Duration(seconds: 2));
  });

  test('locate() before the buffer returns the first segment', () {
    buffer.add(seg(3));
    final hit = buffer.locate(t0);
    expect(hit, (0, Duration.zero));
  });

  test('locate() after the buffer returns null (live)', () {
    buffer.add(seg(0));
    expect(buffer.locate(t0.add(const Duration(seconds: 30))), isNull);
  });

  test('locate() inside a gap returns the next segment start', () {
    buffer.add(seg(0)); // 0..5s
    buffer.add(seg(2)); // 10..15s (gap 5..10s)
    expect(buffer.locate(t0.add(const Duration(seconds: 7))),
        (1, Duration.zero));
  });

  test('available() measures from the oldest segment', () {
    buffer.add(seg(0));
    buffer.add(seg(1));
    expect(buffer.available(t0.add(const Duration(seconds: 12))),
        const Duration(seconds: 12));
  });
}

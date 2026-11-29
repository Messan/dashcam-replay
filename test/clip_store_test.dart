// Unit tests for clip saving, with a fake in-memory storage.
// Run with: flutter test

import 'package:dashcam_replay/clips/clip.dart';
import 'package:dashcam_replay/clips/clip_storage.dart';
import 'package:dashcam_replay/clips/clip_store.dart';
import 'package:dashcam_replay/recording/ring_buffer.dart';
import 'package:dashcam_replay/recording/segment.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 1, 1, 12);

Segment seg(int i) => Segment(
      path: 'seg_$i',
      start: t0.add(Duration(seconds: 5 * i)),
      duration: const Duration(seconds: 5),
    );

class FakeStorage implements ClipStorage {
  final saved = <Clip>[];
  final deleted = <Clip>[];

  @override
  bool get persistent => false;

  @override
  Future<List<Segment>> keepSegments(String id, List<Segment> s) async => s;

  @override
  Future<void> saveIndex(Clip clip) async => saved.add(clip);

  @override
  Future<List<Clip>> loadAll() async => [];

  @override
  Future<void> delete(Clip clip) async => deleted.add(clip);
}

void main() {
  late RingBuffer buffer;
  late FakeStorage storage;
  late ClipStore store;
  late List<String> evicted;

  setUp(() {
    evicted = [];
    buffer = RingBuffer(
      maxDuration: const Duration(seconds: 20),
      onEvict: (s) => evicted.add(s.path),
    );
    storage = FakeStorage();
    store = ClipStore(
      buffer: buffer,
      storage: storage,
      segmentLength: const Duration(seconds: 5),
    );
  });

  test('waits for the current segment, then saves overlapping segments',
      () async {
    for (var i = 0; i < 4; i++) {
      buffer.add(seg(i)); // recorded 0..20s
    }
    // User taps "10s" at t=22s: wants 12s..22s; 20..25s is still recording.
    final future = store.saveLast(const Duration(seconds: 10),
        now: t0.add(const Duration(seconds: 22)));
    expect(store.pendingCount, 1);

    buffer.add(seg(4)); // 20..25s arrives -> request can complete
    final clip = await future;

    expect(clip, isNotNull);
    expect(clip!.segments.map((s) => s.path), ['seg_2', 'seg_3', 'seg_4']);
    expect(clip.duration, const Duration(seconds: 10));
    expect(store.clips, [clip]);
    expect(storage.saved, [clip]);
    expect(store.pendingCount, 0);
  });

  test('holds the buffer while a save is pending', () async {
    for (var i = 0; i < 4; i++) {
      buffer.add(seg(i));
    }
    final future = store.saveLast(const Duration(seconds: 20),
        now: t0.add(const Duration(seconds: 20)));
    // seg_4 would normally evict seg_0; the pending save holds it.
    // (Here the request completes on that same add, then releases.)
    buffer.add(seg(4));
    final clip = await future;
    expect(clip!.segments.first.path, 'seg_0');
  });

  test('delete removes the clip from the list and storage', () async {
    buffer.add(seg(0));
    final future =
        store.saveLast(const Duration(seconds: 3), now: t0.add(const Duration(seconds: 4)));
    final clip = (await future)!;
    await store.delete(clip);
    expect(store.clips, isEmpty);
    expect(storage.deleted, [clip]);
  });
}

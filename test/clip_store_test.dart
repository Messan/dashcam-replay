// Unit tests for clip saving, with a fake in-memory storage.
// Run with: flutter test

import 'dart:typed_data';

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
  Future<String> saveThumbnail(String id, Uint8List jpeg) async =>
      '$id/thumb.jpg';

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

  test('saveRange keeps the trigger and the thumbnail', () async {
    for (var i = 0; i < 3; i++) {
      buffer.add(seg(i));
    }
    final clip = await store.saveRange(
      t0.add(const Duration(seconds: 2)),
      t0.add(const Duration(seconds: 12)),
      trigger: ClipTrigger.motion,
      thumbnail: Uint8List.fromList([1, 2, 3]),
      now: t0.add(const Duration(seconds: 15)),
    );
    expect(clip!.trigger, ClipTrigger.motion);
    expect(clip.id, startsWith('motion_'));
    expect(clip.thumbnail, '${clip.id}/thumb.jpg');
    expect(clip.segments.map((s) => s.path), ['seg_0', 'seg_1', 'seg_2']);
  });

  test('only the newest automatic clips are kept', () async {
    store = ClipStore(
      buffer: buffer,
      storage: storage,
      segmentLength: const Duration(seconds: 5),
      maxAutoClips: 2,
    );
    buffer.add(seg(0));
    final manual = await store.saveLast(const Duration(seconds: 1),
        now: t0.add(const Duration(seconds: 1)));
    final auto = <Clip>[];
    for (var i = 1; i <= 3; i++) {
      auto.add((await store.saveRange(
        t0,
        t0.add(Duration(seconds: i + 1)),
        trigger: ClipTrigger.motion,
        now: t0.add(const Duration(seconds: 5)),
      ))!);
    }
    expect(store.autoClipCount, 2);
    expect(storage.deleted, [auto.first]); // the oldest automatic one
    expect(store.clips, contains(manual)); // manual clips are never pruned
  });

  test('clips saved before 0.5.0 (no trigger) read as manual', () {
    final clip = Clip.fromJson({
      'id': 'clip_1',
      'from': 0,
      'to': 1000,
      'segments': <Object>[],
    });
    expect(clip.trigger, ClipTrigger.manual);
    expect(clip.thumbnail, isNull);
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

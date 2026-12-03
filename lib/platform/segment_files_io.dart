import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../clips/clip.dart';
import '../clips/clip_storage.dart';
import '../recording/segment.dart';

// Android / iOS: segments are MP4 files in the app's cache folder.
// Saved clips are copied to the app's documents folder (not auto-cleaned).

VideoPlayerController videoControllerFor(String path) =>
    VideoPlayerController.file(File(path));

Future<void> deleteSegmentFile(String path) async {
  try {
    await File(path).delete();
  } catch (_) {
    // Already gone: nothing to do.
  }
}

/// A clip's thumbnail, for an `Image` widget.
ImageProvider thumbnailImage(String path) => FileImage(File(path));

/// MP4 files support accurate seeking inside a segment.
const bool canSeekWithinSegment = true;

ClipStorage createClipStorage() => _FileClipStorage();

/// Layout: `documents/clips/clipId/seg_0.mp4, seg_1.mp4, ..., clip.json`
class _FileClipStorage implements ClipStorage {
  @override
  bool get persistent => true;

  Future<Directory> _root() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${Platform.pathSeparator}clips');
  }

  Future<Directory> _dirFor(String clipId) async =>
      Directory('${(await _root()).path}${Platform.pathSeparator}$clipId');

  String _fileName(String path) => path.split(RegExp(r'[\\/]')).last;

  @override
  Future<List<Segment>> keepSegments(
      String clipId, List<Segment> segments) async {
    final dir = await _dirFor(clipId);
    await dir.create(recursive: true);
    final kept = <Segment>[];
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      final dot = s.path.lastIndexOf('.');
      final ext = dot >= 0 ? s.path.substring(dot) : '.mp4';
      final dest = '${dir.path}${Platform.pathSeparator}seg_$i$ext';
      await File(s.path).copy(dest);
      kept.add(Segment(path: dest, start: s.start, duration: s.duration));
    }
    return kept;
  }

  @override
  Future<String> saveThumbnail(String clipId, Uint8List jpeg) async {
    final dir = await _dirFor(clipId);
    await dir.create(recursive: true);
    final file = File('${dir.path}${Platform.pathSeparator}thumb.jpg');
    await file.writeAsBytes(jpeg);
    return file.path;
  }

  @override
  Future<void> saveIndex(Clip clip) async {
    final dir = await _dirFor(clip.id);
    final json = jsonEncode(clip.toJson(mapPath: _fileName));
    await File('${dir.path}${Platform.pathSeparator}clip.json')
        .writeAsString(json);
  }

  @override
  Future<List<Clip>> loadAll() async {
    final root = await _root();
    if (!await root.exists()) return [];
    final clips = <Clip>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final index = File('${entry.path}${Platform.pathSeparator}clip.json');
      if (!await index.exists()) continue;
      try {
        final json = jsonDecode(await index.readAsString());
        clips.add(Clip.fromJson(
          (json as Map).cast<String, Object?>(),
          resolvePath: (name) => '${entry.path}${Platform.pathSeparator}$name',
        ));
      } catch (_) {
        // Skip a damaged clip instead of failing the whole list.
      }
    }
    return clips;
  }

  @override
  Future<void> delete(Clip clip) async {
    final dir = await _dirFor(clip.id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

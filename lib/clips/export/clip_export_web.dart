import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../clip.dart';
import 'export_part.dart';
import 'export_ready.dart';
import 'mp4_concat.dart';
import 'webm_concat.dart';

export 'export_ready.dart';

bool get canExportClips => true;

/// Browser: joins the clip's recordings into one file in memory, then
/// offers to download it (computer) or share it (phone: "Save video" on
/// iPhone puts it in Photos).
Future<ExportReady> prepareClipExport(Clip clip) async {
  final segments = clip.segments;
  if (segments.isEmpty) throw Exception('Empty clip');

  final parts = <ExportPart>[];
  for (var i = 0; i < segments.length; i++) {
    final s = segments[i];
    // Keep until the next recording starts (they overlap by about 0.5s)
    // and not past the end of the clip.
    var keep = clip.to.difference(s.start);
    if (i + 1 < segments.length) {
      final untilNext = segments[i + 1].start.difference(s.start);
      if (untilNext < keep) keep = untilNext;
    }
    parts.add(ExportPart(
      bytes: await _read(s.path),
      offset: s.start.difference(segments.first.start),
      keepUntil: keep,
    ));
  }

  final first = parts.first.bytes;
  final isWebm = first.length > 4 &&
      first[0] == 0x1A &&
      first[1] == 0x45 &&
      first[2] == 0xDF &&
      first[3] == 0xA3;
  final Uint8List video;
  try {
    video = isWebm ? concatWebm(parts) : concatFragmentedMp4(parts);
  } on FormatException catch (e) {
    throw Exception("This browser's video format can't be exported yet "
        '(${e.message}).');
  }

  final ext = isWebm ? 'webm' : 'mp4';
  final mime = isWebm ? 'video/webm' : 'video/mp4';
  final name = 'Dashcam_${_stamp(clip.from)}.$ext';
  final file = web.File(
    [video.toJS].toJS,
    name,
    web.FilePropertyBag(type: mime),
  );
  final mb = (video.length / (1024 * 1024)).toStringAsFixed(1);

  final share = _isPhone() && _canShare(file);
  return ExportReady(
    message: 'Video ready ($mb MB).',
    actionLabel: share ? 'Share / Save video' : 'Download',
    deliver: () => share ? _share(file) : _download(file, name),
  );
}

Future<Uint8List> _read(String blobUrl) async {
  final response = await web.window.fetch(blobUrl.toJS).toDart;
  final buffer = await response.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

bool _isPhone() {
  final ua = web.window.navigator.userAgent;
  return ua.contains('iPhone') ||
      ua.contains('iPad') ||
      ua.contains('Android') ||
      ua.contains('Mobile');
}

bool _canShare(web.File file) {
  try {
    return web.window.navigator
        .canShare(web.ShareData(files: [file].toJS));
  } catch (_) {
    return false; // No Web Share API (most computers' Firefox, ...).
  }
}

Future<void> _share(web.File file) async {
  await web.window.navigator.share(web.ShareData(files: [file].toJS)).toDart;
}

Future<void> _download(web.File file, String name) async {
  final url = web.URL.createObjectURL(file);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link.click();
  link.remove();
  // Give the browser time to start the download before freeing the memory.
  Future<void>.delayed(const Duration(minutes: 1), () {
    web.URL.revokeObjectURL(url);
  });
}

String _stamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}_'
      '${two(t.hour)}-${two(t.minute)}-${two(t.second)}';
}

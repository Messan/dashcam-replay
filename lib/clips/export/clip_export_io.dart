import 'dart:io';

import 'package:flutter/services.dart';

import '../clip.dart';
import 'export_ready.dart';

export 'export_ready.dart';

const _channel = MethodChannel('dashcam/recorder');

/// The phone apps (not desktop builds).
bool get canExportClips => Platform.isAndroid || Platform.isIOS;

/// Joins the clip's files into one MP4 in the gallery: Android
/// (Movies/Dashcam Replay, `ClipExporter.kt`) or iPhone (Photos,
/// `ClipExporter.swift`).
Future<ExportReady> prepareClipExport(Clip clip) async {
  try {
    final where = await _channel.invokeMethod<String>('exportClip', {
      'parts': [
        for (final s in clip.segments)
          {'path': s.path, 'startMs': s.start.millisecondsSinceEpoch},
      ],
      'fromMs': clip.from.millisecondsSinceEpoch,
      'toMs': clip.to.millisecondsSinceEpoch,
    });
    return ExportReady(galleryPath: where);
  } on PlatformException catch (e) {
    throw Exception(e.message ?? e.code);
  }
}

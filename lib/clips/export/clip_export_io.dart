import 'dart:io';

import 'package:flutter/services.dart';

import '../clip.dart';
import 'export_ready.dart';

export 'export_ready.dart';

const _channel = MethodChannel('dashcam/recorder');

/// Android only for now (the iPhone app comes in Phase 4).
bool get canExportClips => Platform.isAndroid;

/// Android: joins the clip's files into one MP4 in the gallery
/// (Movies/Dashcam Replay), done by Kotlin (`ClipExporter.kt`).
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
    return ExportReady(message: 'Saved in the gallery:\n$where');
  } on PlatformException catch (e) {
    throw Exception(e.message ?? e.code);
  }
}

import 'dart:async';

import 'package:camera/camera.dart';

import '../recording/capture_zoom.dart';
import '../recording/segment.dart';

/// Phones: stop + restart the camera plugin's recorder every [segmentLength].
/// Simple, but a few hundred milliseconds are lost at each restart.
///
/// The sound and quality are chosen when the [controller] is created
/// (`enableAudio`, resolution preset), so [audio] and [lines] are not used
/// here.
///
/// Records until [stopSignal] completes, calling [onSegment] for each file.
Future<void> recordSegments({
  required CameraController controller,
  required Duration segmentLength,
  required Future<void> stopSignal,
  required bool audio,
  required int lines,
  required void Function(bool withSound, CaptureZoom? zoom) onStarted,
  required void Function(Segment segment) onSegment,
}) async {
  CaptureZoom? zoom;
  try {
    zoom = CaptureZoom(
      min: await controller.getMinZoomLevel(),
      max: await controller.getMaxZoomLevel(),
      set: controller.setZoomLevel,
    );
  } on CameraException {
    // No zoom on this camera.
  }
  onStarted(controller.enableAudio, zoom);
  var stopped = false;
  unawaited(stopSignal.then((_) => stopped = true));

  while (!stopped) {
    await controller.startVideoRecording();
    final start = DateTime.now();

    // Wait one segment length, or less if recording is stopped meanwhile.
    await Future.any([Future<void>.delayed(segmentLength), stopSignal]);

    final file = await controller.stopVideoRecording();
    onSegment(Segment(
      path: file.path,
      start: start,
      duration: DateTime.now().difference(start),
    ));
  }
}

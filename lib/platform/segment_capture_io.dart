import 'dart:async';

import 'package:camera/camera.dart';

import '../recording/segment.dart';

/// Phones: stop + restart the camera plugin's recorder every [segmentLength].
/// Simple, but a few hundred milliseconds are lost at each restart.
///
/// The sound is chosen when the [controller] is created (`enableAudio`),
/// so [audio] is not used here.
///
/// Records until [stopSignal] completes, calling [onSegment] for each file.
Future<void> recordSegments({
  required CameraController controller,
  required Duration segmentLength,
  required Future<void> stopSignal,
  required bool audio,
  required void Function(bool withSound) onStarted,
  required void Function(Segment segment) onSegment,
}) async {
  onStarted(controller.enableAudio);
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

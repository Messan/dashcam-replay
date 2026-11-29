import 'package:camera/camera.dart';
import 'package:dashcam_replay/recording/segment_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

CameraDescription cam(String name, CameraLensDirection d) =>
    CameraDescription(name: name, lensDirection: d, sensorOrientation: 0);

void main() {
  test('iPhone: one plain back camera and the front one', () {
    final cameras = [
      cam('Front Camera', CameraLensDirection.front),
      cam('Back Dual Wide Camera', CameraLensDirection.back),
      cam('Back Camera', CameraLensDirection.back),
      cam('Back Ultra Wide Camera', CameraLensDirection.back),
    ];
    expect(switchableCameras(cameras).map((c) => c.name),
        ['Front Camera', 'Back Camera']);
  });

  test('computer with two webcams: both', () {
    final cameras = [
      cam('Integrated Webcam', CameraLensDirection.external),
      cam('USB Camera', CameraLensDirection.external),
    ];
    expect(switchableCameras(cameras), cameras);
  });
}

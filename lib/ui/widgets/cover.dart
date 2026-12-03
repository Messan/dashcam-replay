import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../recording/native_capture.dart';

// Make camera preview and replay video fill the whole screen, cropping the
// edges instead of showing black bars (like a phone's camera app).
//
// FLUTTER CONCEPT: FittedBox(fit: BoxFit.cover)
// We give the video a box with its *own* proportions, then FittedBox scales
// that box until it covers all the available space; ClipRect cuts off what
// sticks out.

/// Full-screen camera preview.
class CoverCameraPreview extends StatelessWidget {
  const CoverCameraPreview({super.key, required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    if (kIsWeb) {
      // The browser already turns the camera image upright: on a phone held
      // in portrait the stream itself is portrait (e.g. 720×1280), so its
      // size is used as is. (CameraPreview would invert it a second time,
      // which made the preview look very zoomed on iPhone.)
      return _cover(value.aspectRatio, controller.buildPreview());
    }
    // On phones, CameraPreview shows the image rotated to match how the phone
    // is held: in landscape it uses the camera's aspect ratio, in portrait
    // the inverse.
    final orientation =
        value.lockedCaptureOrientation ?? value.deviceOrientation;
    final landscape =
        orientation == DeviceOrientation.landscapeLeft ||
        orientation == DeviceOrientation.landscapeRight;
    final ratio = landscape ? value.aspectRatio : 1 / value.aspectRatio;
    return _cover(ratio, CameraPreview(controller));
  }
}

/// Full-screen preview of the native Android recorder.
///
/// The camera sensor is usually mounted sideways in the phone, so its
/// image must be turned to look upright, and turned again when the phone is
/// rotated. `RotatedBox` turns its child by quarter turns (clockwise).
class CoverNativePreview extends StatelessWidget {
  const CoverNativePreview({
    super.key,
    required this.preview,
    required this.displayRotation,
  });

  final NativePreview preview;

  /// Current screen rotation in degrees (0, 90, 180, 270).
  final int displayRotation;

  @override
  Widget build(BuildContext context) {
    final (image, ratio) = uprightNativePreview(preview, displayRotation);
    return _cover(ratio, image);
  }
}

/// The native preview turned upright, and its width / height ratio as
/// shown. Used full screen ([CoverNativePreview]) and whole, without
/// cropping, to draw the detection zone.
(Widget, double) uprightNativePreview(
  NativePreview preview,
  int displayRotation,
) {
  {
    var w = preview.width.toDouble();
    var h = preview.height.toDouble();
    final sensor = preview.sensorOrientation;
    final int degrees;
    var mirror = false;
    if (preview.handlesRotation) {
      // Android already turned the image upright for a portrait phone (and
      // mirrored it for the front camera); only the screen rotation is left.
      if (sensor % 180 == 90) (w, h) = (h, w);
      degrees = -displayRotation;
    } else if (preview.front) {
      // The front camera looks at you: the phone's rotation turns its image
      // the other way, and a selfie preview is shown mirrored.
      degrees = sensor + displayRotation;
      mirror = true;
    } else {
      degrees = sensor - displayRotation;
    }
    final turns = (degrees % 360 + 360) % 360 ~/ 90;
    final ratio = turns.isOdd ? h / w : w / h;
    Widget image = RotatedBox(
      quarterTurns: turns,
      child: Texture(textureId: preview.textureId),
    );
    if (mirror) {
      image = Transform.flip(flipX: true, child: image);
    }
    return (image, ratio);
  }
}

/// Full-screen video player.
class CoverVideo extends StatelessWidget {
  const CoverVideo({super.key, required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    final ratio = controller.value.aspectRatio;
    return _cover(ratio, VideoPlayer(controller));
  }
}

Widget _cover(double aspectRatio, Widget child) {
  if (!aspectRatio.isFinite || aspectRatio <= 0) return Center(child: child);
  return ClipRect(
    child: SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: 1000 * aspectRatio, height: 1000, child: child),
      ),
    ),
  );
}

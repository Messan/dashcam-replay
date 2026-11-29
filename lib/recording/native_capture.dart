import 'dart:async';

import 'package:flutter/services.dart';

import 'segment.dart';

/// What Flutter needs to show the native camera preview.
class NativePreview {
  const NativePreview({
    required this.textureId,
    required this.width,
    required this.height,
    required this.sensorOrientation,
    required this.handlesRotation,
  });

  /// Identifies the image stream for Flutter's `Texture` widget.
  final int textureId;

  /// Size of the camera image, as the sensor delivers it (usually landscape).
  final int width;
  final int height;

  /// How the camera sensor is mounted in the phone, in degrees (often 90).
  final int sensorOrientation;

  /// True if Android already turns the image to the phone's natural
  /// (portrait) orientation before Flutter draws it.
  final bool handlesRotation;
}

/// Dart side of the gapless Android recorder
/// (`android/app/src/main/kotlin/.../GaplessRecorder.kt`).
///
/// FLUTTER CONCEPT: platform channels
/// Dart can't talk to the Android camera APIs directly. A *MethodChannel*
/// is a named pipe for calls ("start", "stop") answered by Kotlin code; an
/// *EventChannel* is a stream of messages pushed from Kotlin (a new
/// segment, the screen rotated, an error). Values cross the bridge as
/// simple types: numbers, strings, lists, maps.
class NativeCapture {
  static const _methods = MethodChannel('dashcam/recorder');
  static const _events = EventChannel('dashcam/recorder/events');

  StreamSubscription<dynamic>? _subscription;

  /// Opens the camera and starts recording; returns the preview details and
  /// the current screen rotation.
  Future<(NativePreview, int)> start({
    required Duration segmentLength,
    required void Function(Segment segment) onSegment,
    required void Function(int degrees) onRotation,
    required void Function(String message) onError,
  }) async {
    _subscription = _events.receiveBroadcastStream().listen((dynamic e) {
      final event = Map<String, Object?>.from(e as Map);
      switch (event['type']) {
        case 'segment':
          onSegment(Segment(
            path: event['path']! as String,
            start: DateTime.fromMillisecondsSinceEpoch(
                (event['startMs']! as num).toInt()),
            duration:
                Duration(milliseconds: (event['durationMs']! as num).toInt()),
          ));
        case 'rotation':
          onRotation((event['degrees']! as num).toInt());
        case 'error':
          onError(event['message']! as String);
      }
    });

    final info = await _methods.invokeMapMethod<String, Object?>(
      'start',
      {'segmentMs': segmentLength.inMilliseconds},
    );
    if (info == null) throw PlatformException(code: 'camera');
    return (
      NativePreview(
        textureId: (info['textureId']! as num).toInt(),
        width: (info['width']! as num).toInt(),
        height: (info['height']! as num).toInt(),
        sensorOrientation: (info['sensorOrientation']! as num).toInt(),
        handlesRotation: info['handlesRotation']! as bool,
      ),
      (info['displayRotation']! as num).toInt(),
    );
  }

  Future<void> stop() async {
    await _methods.invokeMethod<void>('stop');
    await _subscription?.cancel();
    _subscription = null;
  }
}

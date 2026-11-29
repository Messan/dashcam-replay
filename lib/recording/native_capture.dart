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
    required this.front,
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

  /// True for the front (selfie) camera.
  final bool front;
}

/// What [NativeCapture.start] reports once recording runs.
class NativeStarted {
  const NativeStarted({
    required this.preview,
    required this.displayRotation,
    required this.facings,
    required this.audio,
    required this.zoomMin,
    required this.zoomMax,
  });

  final NativePreview preview;

  /// Current screen rotation in degrees.
  final int displayRotation;

  /// Camera directions this phone has ("back", "front").
  final List<String> facings;

  /// True if the sound is recorded too (false if the microphone was
  /// refused or unavailable).
  final bool audio;

  /// Zoom range of the camera (1.0 = normal).
  final double zoomMin;
  final double zoomMax;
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

  /// Opens the camera ([facing]: "back" or "front") and starts recording,
  /// with the microphone too if [audio].
  Future<NativeStarted> start({
    required Duration segmentLength,
    required String facing,
    required bool audio,
    required int lines,
    required void Function(Segment segment) onSegment,
    required void Function(int degrees) onRotation,
    required void Function(String message) onError,
    required void Function() onStoppedOutside,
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
        case 'stopped':
          // "Stop recording" tapped in the notification.
          onStoppedOutside();
      }
    });

    final info = await _methods.invokeMapMethod<String, Object?>(
      'start',
      {
        'segmentMs': segmentLength.inMilliseconds,
        'facing': facing,
        'audio': audio,
        'lines': lines,
      },
    );
    if (info == null) throw PlatformException(code: 'camera');
    return NativeStarted(
      preview: NativePreview(
        textureId: (info['textureId']! as num).toInt(),
        width: (info['width']! as num).toInt(),
        height: (info['height']! as num).toInt(),
        sensorOrientation: (info['sensorOrientation']! as num).toInt(),
        handlesRotation: info['handlesRotation']! as bool,
        front: info['facing'] == 'front',
      ),
      displayRotation: (info['displayRotation']! as num).toInt(),
      facings: (info['facings']! as List).cast<String>(),
      audio: info['audio']! as bool,
      zoomMin: (info['zoomMin']! as num).toDouble(),
      zoomMax: (info['zoomMax']! as num).toDouble(),
    );
  }

  Future<void> setZoom(double value) =>
      _methods.invokeMethod<void>('zoom', {'value': value});

  /// Stops listening without asking Kotlin to stop (it already did).
  void detach() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<void> stop() async {
    await _methods.invokeMethod<void>('stop');
    await _subscription?.cancel();
    _subscription = null;
  }
}

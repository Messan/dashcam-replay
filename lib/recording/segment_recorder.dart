import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../platform/segment_capture.dart';
import 'native_capture.dart';
import 'ring_buffer.dart';

enum RecorderStatus { idle, starting, recording, error }

/// Records the camera continuously as a series of short files and pushes
/// each finished file into the [RingBuffer].
///
/// How the video is cut into segments depends on the platform:
/// * Android: native gapless recorder (Kotlin, see [NativeCapture]);
/// * browser: two overlapping recorders, no gap
///   (`lib/platform/segment_capture_web.dart`);
/// * iPhone: camera plugin, stop + restart every [segmentLength], a small
///   gap at each switch (a native recorder comes in Phase 4).
class SegmentRecorder extends ChangeNotifier {
  SegmentRecorder({required this.buffer, required this.segmentLength});

  final RingBuffer buffer;
  final Duration segmentLength;

  /// Android uses the native recorder; other platforms the camera plugin.
  static bool get useNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  CameraController? _controller;

  /// Camera plugin preview (browser, iPhone).
  CameraController? get controller => _controller;

  NativeCapture? _native;
  NativePreview? _nativePreview;
  int _displayRotation = 0;

  /// Native preview (Android) and the current screen rotation in degrees.
  NativePreview? get nativePreview => _nativePreview;
  int get displayRotation => _displayRotation;

  RecorderStatus _status = RecorderStatus.idle;
  RecorderStatus get status => _status;

  String? _error;
  String? get error => _error;

  Completer<void>? _stopSignal;
  Future<void>? _loopDone;

  /// DART CONCEPT: `async` / `await` / `Future`
  /// Camera operations take time (opening the camera, writing a file).
  /// A `Future` is a value that arrives later; `await` pauses this function
  /// until it arrives *without freezing the UI*.
  Future<void> start() async {
    if (_status == RecorderStatus.starting ||
        _status == RecorderStatus.recording) {
      return;
    }
    _setStatus(RecorderStatus.starting);
    if (useNative) return _startNative();
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', 'No camera found on this device.');
      }
      // Prefer the back camera (the one facing the road).
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false, // Privacy default: no sound recording.
      );
      await controller.initialize();
      await controller.prepareForVideoRecording();
      _controller = controller;
      _stopSignal = Completer<void>();
      _setStatus(RecorderStatus.recording);
      _loopDone = _recordLoop();
    } on CameraException catch (e) {
      _fail(e.description ?? e.code);
    } catch (e) {
      _fail('$e');
    }
  }

  Future<void> _startNative() async {
    final native = NativeCapture();
    try {
      final (preview, rotation) = await native.start(
        segmentLength: segmentLength,
        onSegment: buffer.add,
        onRotation: (degrees) {
          _displayRotation = degrees;
          notifyListeners();
        },
        onError: _fail,
      );
      _native = native;
      _nativePreview = preview;
      _displayRotation = rotation;
      _setStatus(RecorderStatus.recording);
    } on PlatformException catch (e) {
      await native.stop();
      _fail(e.message ?? e.code);
    }
  }

  Future<void> stop() async {
    final native = _native;
    if (native != null) {
      _native = null;
      _nativePreview = null;
      await native.stop();
    }
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
    await _loopDone;
    _loopDone = null;
    _stopSignal = null;
    await _controller?.dispose();
    _controller = null;
    if (_status != RecorderStatus.error) _setStatus(RecorderStatus.idle);
  }

  Future<void> _recordLoop() async {
    try {
      await recordSegments(
        controller: _controller!,
        segmentLength: segmentLength,
        stopSignal: _stopSignal!.future,
        onSegment: buffer.add,
      );
    } catch (e) {
      _fail('Recording failed: $e');
    }
  }

  void _setStatus(RecorderStatus s) {
    _status = s;
    if (s != RecorderStatus.error) _error = null;
    notifyListeners();
  }

  void _fail(String message) {
    _error = message;
    _setStatus(RecorderStatus.error);
  }
}

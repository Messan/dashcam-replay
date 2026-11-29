import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../platform/segment_capture.dart';
import 'ring_buffer.dart';

enum RecorderStatus { idle, starting, recording, error }

/// Records the camera continuously as a series of short files and pushes
/// each finished file into the [RingBuffer].
///
/// How the video is cut into segments depends on the platform
/// (`lib/platform/segment_capture*.dart`):
/// * browser: two overlapping recorders, no gap;
/// * phones: stop + restart every [segmentLength], a few hundred
///   milliseconds lost at each switch (Phase 2: gapless native recorder).
class SegmentRecorder extends ChangeNotifier {
  SegmentRecorder({required this.buffer, required this.segmentLength});

  final RingBuffer buffer;
  final Duration segmentLength;

  CameraController? _controller;

  /// The camera, used by the live screen to show the preview.
  CameraController? get controller => _controller;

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

  Future<void> stop() async {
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

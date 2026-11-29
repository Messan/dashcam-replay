import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import 'ring_buffer.dart';
import 'segment.dart';

enum RecorderStatus { idle, starting, recording, error }

/// Records the camera continuously as a series of short files and pushes
/// each finished file into the [RingBuffer].
///
/// Phase 1 approach: stop + restart the recorder every [segmentLength].
/// Simple and works everywhere (Android, iOS, browser), but loses a few
/// hundred milliseconds of video at each switch. Phase 2 replaces this
/// class with a gapless native recorder that has the same public API.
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

  bool _running = false;
  Completer<void>? _wakeUp;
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
      _running = true;
      _setStatus(RecorderStatus.recording);
      _loopDone = _recordLoop();
    } on CameraException catch (e) {
      _fail(e.description ?? e.code);
    } catch (e) {
      _fail('$e');
    }
  }

  Future<void> stop() async {
    _running = false;
    _wakeUpNow();
    await _loopDone;
    _loopDone = null;
    await _controller?.dispose();
    _controller = null;
    if (_status != RecorderStatus.error) _setStatus(RecorderStatus.idle);
  }

  Future<void> _recordLoop() async {
    final controller = _controller!;
    while (_running) {
      try {
        await controller.startVideoRecording();
        final start = DateTime.now();

        // Wait one segment length, or less if stop() is called meanwhile.
        _wakeUp = Completer<void>();
        await Future.any([
          Future<void>.delayed(segmentLength),
          _wakeUp!.future,
        ]);

        final file = await controller.stopVideoRecording();
        buffer.add(Segment(
          path: file.path,
          start: start,
          duration: DateTime.now().difference(start),
        ));
      } catch (e) {
        _running = false;
        _fail('Recording failed: $e');
      }
    }
  }

  void _wakeUpNow() {
    final w = _wakeUp;
    if (w != null && !w.isCompleted) w.complete();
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

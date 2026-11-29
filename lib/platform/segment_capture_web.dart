import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:camera/camera.dart';
import 'package:web/web.dart' as web;

import '../recording/capture_zoom.dart';
import '../recording/segment.dart';

/// How long two consecutive recorders run together. It only has to cover
/// the time a new recorder needs to really start; replay skips the
/// duplicated part (it switches to the next segment as soon as it begins).
const Duration segmentOverlap = Duration(milliseconds: 500);

/// Browser: gapless segments with two overlapping MediaRecorders.
///
/// Stopping a recorder and starting a new one leaves a hole in the video.
/// Instead, the next recorder is started *before* the current one stops:
///
/// ```text
/// recorder A  |=====segment 1=====|··|
/// recorder B                   |=====segment 2=====|··|
/// recorder A                                    |=====segment 3=====|
///                              ↑ overlap (0.5s)
/// ```
///
/// The camera plugin keeps showing the preview; we open our own stream of
/// the same camera for recording (browsers share a camera between streams).
///
/// With [audio], the microphone is recorded too (if the browser allows it;
/// [onStarted] tells whether it did).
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
  final label = controller.description.name;
  web.MediaStream stream;
  var withSound = audio;
  try {
    stream = await _openStream(label, audio: audio, lines: lines);
  } catch (_) {
    if (!audio) rethrow;
    // Microphone refused or missing: record the images only.
    stream = await _openStream(label, audio: false, lines: lines);
    withSound = false;
  }
  final mimeType = _pickMimeType(withSound);
  onStarted(withSound, _zoomOf(stream, controller));

  var stopped = false;
  unawaited(stopSignal.then((_) => stopped = true));

  // Segments still being finished, in recording order.
  var lastDelivered = Future<void>.value();
  Object? failure;

  void finishLater(_Take take, Duration delay) {
    final segment = Future<void>.delayed(delay).then((_) => take.finish());
    // Deliver in order, even if a later take finished first.
    lastDelivered = lastDelivered.then((_) async {
      try {
        final s = await segment;
        if (s != null) onSegment(s);
      } catch (e) {
        failure ??= e;
      }
    });
  }

  try {
    while (!stopped && failure == null) {
      final take = _Take(stream, mimeType);
      await Future.any([Future<void>.delayed(segmentLength), stopSignal]);
      // Normally: start the next take now (next loop turn) and stop this
      // one a little later. When stopping: stop this one right away.
      finishLater(take, stopped ? Duration.zero : segmentOverlap);
    }
    await lastDelivered;
    if (failure != null) throw failure!;
  } finally {
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
  }
}

/// One MediaRecorder producing one segment.
class _Take {
  _Take(web.MediaStream stream, String mimeType)
      : _recorder = web.MediaRecorder(
          stream,
          web.MediaRecorderOptions(mimeType: mimeType),
        ) {
    // DART/JS CONCEPT: `.toJS`
    // The browser calls these Dart functions; `.toJS` wraps them so the
    // JavaScript world can hold and call them.
    _recorder.addEventListener(
      'dataavailable',
      ((web.BlobEvent e) {
        if (e.data.size > 0) _chunks.add(e.data);
      }).toJS,
    );
    _recorder.addEventListener(
      'start',
      ((web.Event _) {
        _startedAt = DateTime.now();
      }).toJS,
    );
    _recorder.addEventListener(
      'stop',
      ((web.Event _) {
        if (!_stopped.isCompleted) _stopped.complete();
      }).toJS,
    );
    _recorder.addEventListener(
      'error',
      ((web.Event _) {
        if (!_stopped.isCompleted) {
          _stopped.completeError('The browser recorder failed');
        }
      }).toJS,
    );
    _requestedAt = DateTime.now();
    _recorder.start();
  }

  final web.MediaRecorder _recorder;
  final List<web.Blob> _chunks = [];
  final Completer<void> _stopped = Completer<void>();
  late final DateTime _requestedAt;
  DateTime? _startedAt;

  /// Stops recording and returns the segment (null if nothing was recorded).
  Future<Segment?> finish() async {
    final end = DateTime.now();
    if (_recorder.state != 'inactive') _recorder.stop();
    await _stopped.future;
    if (_chunks.isEmpty) return null;
    final blob = web.Blob(
      _chunks.toJS,
      web.BlobPropertyBag(type: _chunks.first.type),
    );
    final start = _startedAt ?? _requestedAt;
    return Segment(
      path: web.URL.createObjectURL(blob),
      start: start,
      duration: end.difference(start),
    );
  }
}

/// Zoom of the recording stream, if the browser supports it (Safari on
/// iPhone, Chrome on Android; not computer webcams). The preview is a
/// separate stream of the same camera: it is zoomed too.
CaptureZoom? _zoomOf(web.MediaStream stream, CameraController controller) {
  final track = stream.getVideoTracks().toDart.first;
  // DART/JS CONCEPT: js_interop_unsafe
  // `zoom` is too new for the typed browser API of package:web, so it is
  // read by name, like `capabilities.zoom` in JavaScript.
  final range = (track.getCapabilities() as JSObject)['zoom'];
  if (range == null || !range.isA<JSObject>()) return null;
  final min = (range as JSObject)['min'];
  final max = range['max'];
  if (min == null || max == null) return null;
  return CaptureZoom(
    min: (min as JSNumber).toDartDouble,
    max: (max as JSNumber).toDartDouble,
    set: (value) async {
      await track
          .applyConstraints({
            'advanced': [
              {'zoom': value},
            ],
          }.jsify()! as web.MediaTrackConstraints)
          .toDart;
      try {
        await controller.setZoomLevel(value);
      } catch (_) {
        // The preview stream cannot zoom: only the recording is zoomed.
      }
    },
  );
}

/// Opens the camera shown in the preview (matched by its label), in 720p
/// or 1080p ([lines]), with or without the microphone.
Future<web.MediaStream> _openStream(String cameraLabel,
    {required bool audio, required int lines}) async {
  final devices = web.window.navigator.mediaDevices;
  String? deviceId;
  for (final d in (await devices.enumerateDevices().toDart).toDart) {
    if (d.kind == 'videoinput' && d.label == cameraLabel) deviceId = d.deviceId;
  }
  final constraints = {
    'audio': audio,
    'video': {
      'width': {'ideal': lines * 16 ~/ 9},
      'height': {'ideal': lines},
      if (deviceId != null) 'deviceId': {'exact': deviceId},
    },
  }.jsify()! as web.MediaStreamConstraints;
  return devices.getUserMedia(constraints).toDart;
}

/// VP8 WebM first: cheap to encode (two encoders run during the overlap)
/// and plays everywhere Chrome/Edge/Firefox do. Safari (iPhone) records
/// MP4. With sound, WebM carries it as Opus.
String _pickMimeType(bool withSound) {
  final candidates = [
    if (withSound) 'video/webm;codecs=vp8,opus',
    'video/webm;codecs=vp8',
    'video/webm',
    'video/mp4',
  ];
  for (final type in candidates) {
    if (web.MediaRecorder.isTypeSupported(type)) return type;
  }
  throw UnsupportedError('This browser cannot record video.');
}

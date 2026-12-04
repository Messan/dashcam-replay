import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../platform/segment_capture.dart';
import '../settings/app_settings.dart';
import 'capture_zoom.dart';
import 'native_capture.dart';
import 'ring_buffer.dart';

enum RecorderStatus { idle, starting, recording, error }

/// Records the camera continuously as a series of short files and pushes
/// each finished file into the [RingBuffer].
///
/// How the video is cut into segments depends on the platform:
/// * Android: native gapless recorder (Kotlin, see [NativeCapture]);
/// * iPhone: native gapless recorder too (Swift, same channels), unless
///   turned off in the settings or after a failure: then the camera plugin;
/// * browser: two overlapping recorders, no gap
///   (`lib/platform/segment_capture_web.dart`);
/// * camera plugin (iPhone fallback): stop + restart every [segmentLength],
///   a small gap at each switch.
///
/// The camera and the sound come from [settings]; when they change, the
/// recorder restarts by itself (the buffer keeps what was recorded).
class SegmentRecorder extends ChangeNotifier {
  SegmentRecorder({
    required this.buffer,
    required this.segmentLength,
    required this.settings,
  }) {
    settings.addListener(_onSettingsChanged);
  }

  final RingBuffer buffer;
  final Duration segmentLength;
  final AppSettings settings;

  /// The phones use the native recorder (Kotlin on Android, Swift on
  /// iPhone); the browser, and the iPhone fallback, the camera plugin.
  static bool get useNative =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          (defaultTargetPlatform == TargetPlatform.iOS && _iosNative));

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// iPhone: native recorder wanted (setting) and not failed in this run.
  static bool _iosNative = true;
  bool _iosNativeFailed = false;

  /// Motion detection in the image needs the native recorder.
  static bool get supportsMotion => useNative;

  /// Checks, before the app starts, whether the iPhone recorder crashed
  /// the app last time (see [AppSettings.nativeStartPending]); if so it is
  /// turned off. Returns true when that happened (to tell the user).
  static Future<bool> checkNativeCrash(AppSettings settings) async {
    if (!_isIos || !settings.nativeStartPending) return false;
    await settings.setNativeStartPending(false);
    await settings.setIosNativeRecorder(false);
    return true;
  }

  String? _nativeFallback;

  /// iPhone: why the classic recorder is used instead of the native one in
  /// this run (the system's message), or null.
  String? get nativeFallback => _nativeFallback;

  final _motion = StreamController<MotionSample>.broadcast();

  /// Motion analyses (Watch mode, Android), twice per second.
  Stream<MotionSample> get motionSamples => _motion.stream;

  bool _motionOn = false;

  /// True while the image is analysed for motion.
  bool get motionOn => _motionOn;

  bool _motionUnavailable = false;

  /// True when this phone's camera refused the extra image stream needed
  /// for motion detection.
  bool get motionUnavailable => _motionUnavailable;

  bool get _wantsMotion =>
      supportsMotion && settings.detection == DetectionMode.motion;

  MotionConfig get _motionConfig => MotionConfig(
        sensitivity: settings.sensitivity.index,
        zone: settings.zone,
        ignoreWind: settings.ignoreWind,
      );
  MotionConfig? _startedMotionConfig;

  CameraController? _controller;

  /// Camera plugin preview (browser, iPhone).
  CameraController? get controller => _controller;

  NativeCapture? _native;
  NativePreview? _nativePreview;
  int _displayRotation = 0;

  /// Native preview (Android) and the current screen rotation in degrees.
  NativePreview? get nativePreview => _nativePreview;
  int get displayRotation => _displayRotation;

  // Camera choice. Native: the directions the phone has; camera plugin:
  // the cameras one can switch between.
  List<String> _facings = const [];
  List<CameraDescription> _switchable = const [];

  /// True when there is another camera to switch to.
  bool get canSwitchCamera =>
      useNative ? _facings.length > 1 : _switchable.length > 1;

  bool _soundOn = false;

  /// True while the sound is actually recorded (the microphone may have
  /// been refused even though the setting is on).
  bool get soundOn => _soundOn;

  CaptureZoom? _zoomControl;
  double _zoom = 1;

  /// The zoom buttons to show (among 0.5x, 1x, 2x), depending on what the
  /// camera can do. Empty when it cannot zoom.
  List<double> get zoomLevels {
    final z = _zoomControl;
    if (z == null) return const [];
    final levels = [
      for (final level in const [0.5, 1.0, 2.0])
        if (level >= z.min - 0.01 && level <= z.max + 0.01) level,
    ];
    return levels.length > 1 ? levels : const [];
  }

  /// Current zoom (1.0 = normal).
  double get zoom => _zoom;

  Future<void> setZoom(double value) async {
    final z = _zoomControl;
    if (z == null) return;
    _zoom = value;
    notifyListeners();
    try {
      await z.set(value);
    } catch (_) {
      // Ignore: the camera keeps its previous zoom.
    }
  }

  // The settings the current recording was started with.
  bool? _startedSound;
  String? _startedCamera;
  VideoQuality? _startedQuality;
  bool? _startedMotion;
  bool? _startedIosNative;

  bool _stoppedByUser = false;

  /// True after "Stop recording" in the notification (Android): the live
  /// screen then offers to start again instead of starting by itself.
  bool get stoppedByUser => _stoppedByUser;

  RecorderStatus _status = RecorderStatus.idle;
  RecorderStatus get status => _status;

  String? _error;

  /// What went wrong, as the system reported it (English, technical).
  String? get error => _error;

  bool _permissionDenied = false;

  /// The camera permission was refused: the screen then explains how to
  /// allow it (in the user's language) instead of showing [error].
  bool get permissionDenied => _permissionDenied;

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
    _stoppedByUser = false;
    _setStatus(RecorderStatus.starting);
    _startedSound = settings.recordSound;
    _startedCamera = settings.camera;
    _startedQuality = settings.quality;
    _startedMotion = _wantsMotion;
    _startedIosNative = settings.iosNativeRecorder;
    _iosNative = settings.iosNativeRecorder && !_iosNativeFailed;
    if (useNative) return _startNative();
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', 'No camera found on this device.');
      }
      _switchable = switchableCameras(cameras);
      final camera = _switchable.firstWhere(
        (c) => c.name == settings.camera,
        // Otherwise the back camera (the one facing the road).
        orElse: () => _switchable.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => _switchable.first,
        ),
      );
      final preset = settings.quality == VideoQuality.hd1080
          ? ResolutionPreset.veryHigh
          : ResolutionPreset.high;
      var controller = CameraController(
        camera,
        preset,
        // iPhone app: the plugin records the sound itself. (The browser
        // records with its own stream, see segment_capture_web.dart.)
        enableAudio: settings.recordSound && !kIsWeb,
      );
      try {
        await controller.initialize();
      } on CameraException {
        if (!controller.enableAudio) rethrow;
        // Microphone refused: record the images only.
        await controller.dispose();
        controller =
            CameraController(camera, preset, enableAudio: false);
        await controller.initialize();
      }
      await controller.prepareForVideoRecording();
      _controller = controller;
      _stopSignal = Completer<void>();
      _setStatus(RecorderStatus.recording);
      _loopDone = _recordLoop();
    } on CameraException catch (e) {
      _fail(e.description ?? e.code, code: e.code);
    } catch (e) {
      _fail('$e');
    }
  }

  Future<void> _startNative() async {
    final native = NativeCapture();
    // iPhone crash guard: cleared when the first file arrives.
    if (_isIos) await settings.setNativeStartPending(true);
    try {
      final started = await native.start(
        segmentLength: segmentLength,
        facing: settings.camera == 'front' ? 'front' : 'back',
        audio: settings.recordSound,
        lines: settings.quality.lines,
        motion: _wantsMotion ? _motionConfig : null,
        onSegment: (segment) {
          if (_isIos) settings.setNativeStartPending(false);
          buffer.add(segment);
        },
        onMotion: _motion.add,
        onMotionUnavailable: () {
          _motionOn = false;
          _motionUnavailable = true;
          notifyListeners();
        },
        onRotation: (degrees) {
          _displayRotation = degrees;
          notifyListeners();
        },
        onError: _fail,
        onStoppedOutside: _onStoppedOutside,
      );
      _native = native;
      _nativePreview = started.preview;
      _displayRotation = started.displayRotation;
      _facings = started.facings;
      _soundOn = started.audio;
      _motionOn = started.motion;
      _motionUnavailable = _wantsMotion && !started.motion;
      _startedMotionConfig = _motionConfig;
      _zoomControl = CaptureZoom(
        min: started.zoomMin,
        max: started.zoomMax,
        set: native.setZoom,
      );
      _setStatus(RecorderStatus.recording);
    } on PlatformException catch (e) {
      await native.stop();
      if (_isIos) {
        await settings.setNativeStartPending(false);
        final denied = RegExp('permission', caseSensitive: false)
            .hasMatch('${e.code} ${e.message}');
        if (!denied) {
          // The new iPhone recorder failed: use the classic one for now.
          _iosNativeFailed = true;
          _nativeFallback = e.message ?? e.code;
          _setStatus(RecorderStatus.idle);
          return start();
        }
      }
      _fail(e.message ?? e.code, code: e.code);
    }
  }

  /// The native side already stopped (notification): just tidy up here.
  void _onStoppedOutside() {
    final native = _native;
    _native = null;
    _nativePreview = null;
    _soundOn = false;
    _motionOn = false;
    _zoomControl = null;
    _zoom = 1;
    _stoppedByUser = true;
    native?.detach();
    _setStatus(RecorderStatus.idle);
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
    _soundOn = false;
    _motionOn = false;
    _zoomControl = null;
    _zoom = 1;
    if (_status != RecorderStatus.error) _setStatus(RecorderStatus.idle);
  }

  Future<void> _recordLoop() async {
    try {
      await recordSegments(
        controller: _controller!,
        segmentLength: segmentLength,
        stopSignal: _stopSignal!.future,
        audio: settings.recordSound,
        lines: settings.quality.lines,
        onStarted: (withSound, zoom) {
          _soundOn = withSound;
          _zoomControl = zoom;
          notifyListeners();
        },
        onSegment: buffer.add,
      );
    } catch (e) {
      _fail('Recording failed: $e');
    }
  }

  /// Switches to the next camera (back → front → back…). The choice is
  /// saved in the settings, which restarts the recording with it.
  Future<void> switchCamera() async {
    if (!canSwitchCamera) return;
    if (useNative) {
      final front = _nativePreview?.front ?? false;
      await settings.setCamera(front ? 'back' : 'front');
    } else {
      final current = _controller?.description;
      final i = _switchable.indexWhere((c) => c.name == current?.name);
      await settings.setCamera(_switchable[(i + 1) % _switchable.length].name);
    }
  }

  Future<void>? _restarting;

  void _onSettingsChanged() {
    if (_status != RecorderStatus.recording || _restarting != null) return;
    if (settings.recordSound == _startedSound &&
        settings.camera == _startedCamera &&
        settings.quality == _startedQuality &&
        settings.iosNativeRecorder == _startedIosNative &&
        _wantsMotion == _startedMotion) {
      // Sensitivity or zone changed: no restart needed.
      final config = _motionConfig;
      final native = _native;
      if (_motionOn && native != null && config != _startedMotionConfig) {
        _startedMotionConfig = config;
        native.setMotionConfig(config).catchError((_) {});
      }
      return;
    }
    if (settings.iosNativeRecorder && _startedIosNative == false) {
      // Turned back on: give the iPhone recorder another chance.
      _iosNativeFailed = false;
      _nativeFallback = null;
    }
    _restarting = () async {
      await stop();
      await start();
      _restarting = null;
      _onSettingsChanged(); // changed again meanwhile?
    }();
  }

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    _motion.close();
    super.dispose();
  }

  void _setStatus(RecorderStatus s) {
    _status = s;
    if (s != RecorderStatus.error) {
      _error = null;
      _permissionDenied = false;
    }
    notifyListeners();
  }

  /// [code]: the error code, when there is one. Camera permission refusals
  /// are recognized from it (Android: "permission"; camera plugin:
  /// "CameraAccessDenied…") or from the message (browsers: NotAllowedError).
  void _fail(String message, {String? code}) {
    _error = message;
    _permissionDenied = RegExp(r'permission|AccessDenied|NotAllowed',
            caseSensitive: false)
        .hasMatch('${code ?? ''} $message');
    _setStatus(RecorderStatus.error);
  }
}

/// The cameras the switch button cycles through: the simplest camera of
/// each direction (back, front…). Phones often list several back cameras
/// (wide, ultra-wide, telephoto…); the shortest name is the plain one
/// ("Back Camera"). If all cameras face the same way (a computer with two
/// webcams), all of them.
@visibleForTesting
List<CameraDescription> switchableCameras(List<CameraDescription> cameras) {
  final byDirection = <CameraLensDirection, CameraDescription>{};
  for (final c in cameras) {
    final best = byDirection[c.lensDirection];
    if (best == null || c.name.length < best.name.length) {
      byDirection[c.lensDirection] = c;
    }
  }
  return byDirection.length > 1 ? byDirection.values.toList() : cameras;
}

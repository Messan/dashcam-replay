import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../clips/clip.dart';
import '../l10n/app_localizations.dart';
import '../recording/native_capture.dart';
import '../recording/segment_recorder.dart';
import '../settings/app_settings.dart';
import 'detection_log.dart';
import 'event_recorder.dart';

/// Connects the detectors to the [EventRecorder], following the settings.
///
/// ```
///  motion analyses (native, Watch mode) ─┐
///                                         ├─> EventRecorder ─> ClipStore
///  accelerometer (sensors_plus, shocks) ──┘        ↑ tick() every second
/// ```
///
/// Watch mode doesn't start detecting by itself: the user first positions
/// the phone, then taps "Start watching" ([startWatching]); a short
/// countdown lets them step away so their own hand isn't a "visit".
///
/// It also keeps what the live screen shows (motion meter, "visit in
/// progress") and the text of the Android recording notification
/// ("Watching · 3 visits").
class DetectionController extends ChangeNotifier {
  DetectionController({
    required this.settings,
    required this.recorder,
    required this.events,
    DetectionLog? log,
    Future<int?> Function()? freeSpace,
  })  : log = log ?? DetectionLog(),
        _freeSpace = freeSpace ?? NativeCapture.freeSpace {
    settings.addListener(_apply);
    recorder.addListener(_apply);
    events.addListener(_onEvents);
    _motionSub = recorder.motionSamples.listen(_onMotion);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _apply();
  }

  final AppSettings settings;
  final SegmentRecorder recorder;
  final EventRecorder events;

  /// What was detected and ignored, to tune the settings.
  final DetectionLog log;
  final Future<int?> Function() _freeSpace;
  bool _wasActive = false;
  bool _wasLowStorage = false;

  /// Below this free space, no new automatic clip is started.
  static const minFreeBytes = 500 * 1024 * 1024;

  /// Shock thresholds in g (acceleration without gravity), per sensitivity.
  static const shockThresholds = {
    Sensitivity.low: 3.0,
    Sensitivity.medium: 2.0,
    Sensitivity.high: 1.5,
  };

  /// Countdown between "Start watching" and the first detection.
  static const startDelay = 10;

  /// Shocks: fixed window around the shock (a crash needs the run-up).
  static const shockBefore = Duration(seconds: 30);
  static const shockAfter = Duration(seconds: 30);

  StreamSubscription<MotionSample>? _motionSub;
  StreamSubscription<UserAccelerometerEvent>? _shockSub;
  Timer? _ticker;
  bool _hasRoom = true;
  DateTime _lastSpaceCheck = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastStatus;

  MotionSample? _lastMotion;

  bool _armed = false;
  int? _countdown;
  Timer? _countdownTimer;

  /// Watch mode is selected and the image is analysed, whether watching
  /// has been started or not (the meter helps to position the phone).
  bool get watchSelected =>
      settings.detection == DetectionMode.motion &&
      recorder.status == RecorderStatus.recording &&
      recorder.motionOn;

  /// True once "Start watching" was tapped and the countdown is over.
  bool get watching => _armed;

  /// Seconds left before watching starts, or null.
  int? get countdown => _countdown;

  /// "Start watching": detection begins after [startDelay] seconds.
  void startWatching() {
    if (_armed || _countdown != null) return;
    _countdown = startDelay;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = (_countdown ?? 1) - 1;
      if (left > 0) {
        _countdown = left;
      } else {
        t.cancel();
        _countdown = null;
        _armed = true;
        log.watchStarted(DateTime.now(), settings);
        _updateStatus();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  /// "Stop watching" (or cancel the countdown): back to positioning.
  void stopWatching() {
    _disarm();
    _apply();
  }

  void _disarm() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _countdown = null;
    if (_armed) log.watchStopped(DateTime.now());
    _armed = false;
  }

  /// The latest motion analysis (for the motion meter), null when off.
  MotionSample? get lastMotion => _lastMotion;

  double _lastShock = 0;

  /// The latest acceleration in g (shock mode), for a meter.
  double get lastShock => _lastShock;

  /// The mode actually running (motion needs Android and recording).
  DetectionMode get mode {
    if (recorder.status != RecorderStatus.recording) return DetectionMode.off;
    return switch (settings.detection) {
      DetectionMode.motion when recorder.motionOn && _armed =>
        DetectionMode.motion,
      DetectionMode.shock => DetectionMode.shock,
      _ => DetectionMode.off,
    };
  }

  /// True when the phone is too full for automatic clips.
  bool get lowStorage => !_hasRoom;

  EventTiming get _motionTiming => EventTiming(
        before: settings.before,
        after: settings.after,
        maxLength: settings.maxClipLength,
      );

  EventTiming get _shockTiming => EventTiming(
        before: shockBefore,
        after: shockAfter,
        maxLength: settings.maxClipLength,
      );

  void _apply() {
    // Watch mode turned off: next time, positioning first again.
    if (settings.detection != DetectionMode.motion &&
        (_armed || _countdown != null)) {
      _disarm();
    }
    final current = mode;
    if (!watchSelected) _lastMotion = null;
    final wantsShock = current == DetectionMode.shock;
    if (wantsShock && _shockSub == null) {
      _shockSub = userAccelerometerEventStream(
        // ~50 per second: a crash peak lasts about a tenth of a second.
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(_onAcceleration, onError: (_) {});
    } else if (!wantsShock && _shockSub != null) {
      _shockSub?.cancel();
      _shockSub = null;
    }
    // Detection turned off, or recording stopped: close the current event.
    final trigger = events.activeTrigger;
    if (trigger != null &&
        !(trigger == ClipTrigger.motion && current == DetectionMode.motion) &&
        !(trigger == ClipTrigger.shock && current == DetectionMode.shock)) {
      events.flush(DateTime.now());
    }
    _updateStatus();
    notifyListeners();
  }

  void _onMotion(MotionSample sample) {
    _lastMotion = sample;
    if (mode == DetectionMode.motion) {
      final now = DateTime.now();
      final wasActive = events.active;
      if (sample.detected) {
        events.activity(
          now,
          trigger: ClipTrigger.motion,
          timing: _motionTiming,
          thumbnail: sample.jpeg,
          hasRoom: _hasRoom,
        );
      }
      if (!wasActive && events.active) {
        log.eventStarted(
          now,
          shock: false,
          level: sample.level,
          raw: sample.raw,
          threshold: sample.threshold,
        );
      } else {
        log.sample(now, sample, visit: events.active);
      }
    }
    notifyListeners();
  }

  void _onAcceleration(UserAccelerometerEvent e) {
    final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z) / 9.81;
    _lastShock = g;
    final threshold = shockThresholds[settings.sensitivity]!;
    if (g >= threshold && mode == DetectionMode.shock) {
      final starting = !events.active;
      final now = DateTime.now();
      events.activity(
        now,
        trigger: ClipTrigger.shock,
        timing: _shockTiming,
        hasRoom: _hasRoom,
      );
      if (starting && events.active) {
        HapticFeedback.heavyImpact();
        log.eventStarted(now, shock: true, level: g, threshold: threshold);
      } else {
        log.shockLevel(g);
      }
    }
  }

  /// Pretends something was detected now (tests, debug builds).
  void simulate() {
    if (mode == DetectionMode.off) return;
    final shock = settings.detection == DetectionMode.shock;
    final now = DateTime.now();
    final starting = !events.active;
    events.activity(
      now,
      trigger: shock ? ClipTrigger.shock : ClipTrigger.motion,
      timing: shock ? _shockTiming : _motionTiming,
      hasRoom: _hasRoom,
    );
    if (starting && events.active) {
      final threshold = shock
          ? shockThresholds[settings.sensitivity]!
          : _lastMotion?.threshold ?? 0;
      log.eventStarted(now,
          shock: shock, level: threshold, threshold: threshold);
    }
  }

  void _tick() {
    final now = DateTime.now();
    events.tick(now);
    log.tick(now);
    if (mode != DetectionMode.off &&
        now.difference(_lastSpaceCheck) > const Duration(minutes: 1)) {
      _lastSpaceCheck = now;
      _checkSpace();
    }
  }

  Future<void> _checkSpace() async {
    final free = await _freeSpace();
    final hasRoom = free == null || free >= minFreeBytes;
    if (hasRoom != _hasRoom) {
      _hasRoom = hasRoom;
      notifyListeners();
    }
  }

  void _onEvents() {
    final now = DateTime.now();
    if (_wasActive && !events.active) log.eventEnded(now);
    _wasActive = events.active;
    if (!_wasLowStorage && events.lowStorage) log.phoneFull(now);
    _wasLowStorage = events.lowStorage;
    _updateStatus();
    notifyListeners();
  }

  /// The notification text, in the app's language (the live screen isn't
  /// redrawn while the app is in the background, so it is done here).
  void _updateStatus() {
    if (!SegmentRecorder.useNative) return;
    final l = lookupAppLocalizations(_locale());
    final status = switch (mode) {
      DetectionMode.off when watchSelected => l.notificationNotWatching,
      DetectionMode.motion =>
        l.watchingStatus(events.countOf(ClipTrigger.motion)),
      DetectionMode.shock => l.shockStatus(events.countOf(ClipTrigger.shock)),
      DetectionMode.off => null,
    };
    if (status == _lastStatus) return;
    _lastStatus = status;
    NativeCapture.setNotificationStatus(status).catchError((_) {});
  }

  Locale _locale() {
    final code = settings.language.code ??
        PlatformDispatcher.instance.locale.languageCode;
    return AppLocalizations.supportedLocales
            .any((l) => l.languageCode == code)
        ? Locale(code)
        : const Locale('en');
  }

  @override
  void dispose() {
    settings.removeListener(_apply);
    recorder.removeListener(_apply);
    events.removeListener(_onEvents);
    _motionSub?.cancel();
    _shockSub?.cancel();
    _ticker?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }
}

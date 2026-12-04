import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a time button (15s, 30s, 1m, 1m50) does when tapped.
enum TimeButtonAction {
  /// Default: keep the last N seconds as a clip; the live view continues.
  saveClip,

  /// Show the past N seconds on screen (recording continues underneath).
  replay,
}

/// Recording resolution.
enum VideoQuality {
  /// 1280×720: less heat, battery and storage (default).
  hd720(720, 'HD 720p'),

  /// 1920×1080: sharper (licence plates), bigger files, warmer phone.
  hd1080(1080, 'Full HD 1080p');

  const VideoQuality(this.lines, this.label);

  /// Height in pixels of a landscape image.
  final int lines;
  final String label;
}

/// How the screen follows the phone.
enum ScreenOrientation {
  /// Follows the phone (portrait and landscape).
  auto,

  /// Always landscape, for a phone mounted sideways on the windscreen.
  landscape,
}

/// The app's language.
enum AppLanguage {
  /// Follows the phone (or browser) language; English if it is neither
  /// English nor French. Default.
  system(null, ''),
  english('en', 'English'),
  french('fr', 'Français');

  const AppLanguage(this.code, this.nativeName);

  /// Language code ('en', 'fr'), null for [system].
  final String? code;

  /// The language's name in that language (not translated, so people can
  /// find their own language whatever the current one is).
  final String nativeName;
}

/// Automatic detection: what makes the app save a clip by itself.
enum DetectionMode {
  /// No automatic clips (default): only the time buttons save.
  off,

  /// Watch mode: something moving in the image (animals, garden…).
  /// Android only for now.
  motion,

  /// Dashcam mode: a shock or a hard brake felt by the phone (car).
  shock,
}

/// How easily a detection triggers.
enum Sensitivity { low, medium, high }

/// User settings, remembered between launches.
///
/// `shared_preferences` is a small key/value store: Android/iOS preferences
/// on the phone, `localStorage` in the browser.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static const _kTimeButtonAction = 'timeButtonAction';
  static const _kRecordSound = 'recordSound';
  static const _kCamera = 'camera';
  static const _kBufferMinutes = 'bufferMinutes';
  static const _kWatchBufferMinutes = 'watchBufferMinutes';
  static const _kQuality = 'quality';
  static const _kOrientation = 'orientation';
  static const _kKeepScreenOn = 'keepScreenOn';
  static const _kLanguage = 'language';
  static const _kDetection = 'detection';
  static const _kSensitivity = 'sensitivity';
  static const _kBeforeSeconds = 'beforeSeconds';
  static const _kAfterSeconds = 'afterSeconds';
  static const _kMaxClipMinutes = 'maxClipMinutes';
  static const _kZone = 'detectionZone';
  static const _kIgnoreWind = 'ignoreWind';
  static const _kIosNativeRecorder = 'iosNativeRecorder';
  static const _kNativeStartPending = 'iosNativeStartPending';

  /// The buffer lengths offered (minutes). The browser keeps the video in
  /// memory, so it stops at 10 minutes; phones store it as files.
  static const bufferChoices =
      kIsWeb ? [2, 5, 10] : [2, 5, 10, 30, 60];

  // Watch mode timings. The defaults suit slow animals (tortoises): they
  // arrive slowly, and stop often without leaving.

  /// Watch mode: time kept before the detection (seconds).
  static const beforeChoices = [10, 30, 60];

  /// Watch mode: time kept after the last motion (seconds).
  static const afterChoices = [30, 60, 120, 300];

  /// Watch mode: maximum length of one automatic clip (minutes).
  static const maxClipChoices = [5, 10, 20];

  /// Buffer length by default: car / Watch mode (minutes).
  static const defaultBufferMinutes = 2;
  static const defaultWatchBufferMinutes = 5;

  final SharedPreferences? _prefs;
  TimeButtonAction _timeButtonAction = TimeButtonAction.saveClip;
  bool _recordSound = false;
  String? _camera;
  int _bufferMinutes = defaultBufferMinutes;
  int _watchBufferMinutes = defaultWatchBufferMinutes;
  VideoQuality _quality = VideoQuality.hd720;
  ScreenOrientation _orientation = ScreenOrientation.auto;
  bool _keepScreenOn = true;
  AppLanguage _language = AppLanguage.system;
  DetectionMode _detection = DetectionMode.off;
  Sensitivity _sensitivity = Sensitivity.medium;
  int _beforeSeconds = 30;
  int _afterSeconds = 120;
  int _maxClipMinutes = 10;
  List<double>? _zone;
  bool _ignoreWind = true;
  bool _iosNativeRecorder = true;
  bool _nativeStartPending = false;

  TimeButtonAction get timeButtonAction => _timeButtonAction;

  /// Record the microphone too. Off by default: it would also record
  /// what passengers say.
  bool get recordSound => _recordSound;

  /// The camera chosen with the switch button: "back"/"front" on Android,
  /// the camera's name elsewhere. Null: the back camera.
  String? get camera => _camera;

  /// How much history the ring buffer keeps.
  /// Watch mode has its own buffer length (two profiles): switching modes
  /// switches the value, and each mode remembers its own.
  Duration get bufferLength => Duration(
    minutes: _detection == DetectionMode.motion
        ? _watchBufferMinutes
        : _bufferMinutes,
  );

  VideoQuality get quality => _quality;

  ScreenOrientation get orientation => _orientation;

  /// Keep the screen from turning off while the live view is shown.
  bool get keepScreenOn => _keepScreenOn;

  AppLanguage get language => _language;

  DetectionMode get detection => _detection;

  Sensitivity get sensitivity => _sensitivity;

  /// Watch mode: video kept before the detection.
  Duration get before => Duration(seconds: _beforeSeconds);

  /// Watch mode: video kept after the last motion.
  Duration get after => Duration(seconds: _afterSeconds);

  /// A longer visit is split into clips of this length.
  Duration get maxClipLength => Duration(minutes: _maxClipMinutes);

  /// Watched area in the upright image: left, top, right, bottom (0..1).
  /// Null: the whole image.
  List<double>? get zone => _zone;

  /// Watch mode: ignore leaves and grass moving in the wind (flickering,
  /// scattered changes). On by default.
  bool get ignoreWind => _ignoreWind;

  /// iPhone: use the gapless native recorder (Phase 4) rather than the
  /// camera plugin. On by default; turned off by itself if it crashed.
  bool get iosNativeRecorder => _iosNativeRecorder;

  /// iPhone crash guard: true from the start of the native recorder until
  /// its first file arrives. Still true at the next launch means the app
  /// died while starting it.
  bool get nativeStartPending => _nativeStartPending;

  static Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      T byName<T extends Enum>(List<T> values, String key, T fallback) {
        final stored = prefs.getString(key);
        return values.firstWhere((v) => v.name == stored,
            orElse: () => fallback);
      }

      final minutes = prefs.getInt(_kBufferMinutes);
      int choice(String key, List<int> choices, int fallback) {
        final v = prefs.getInt(key);
        return choices.contains(v) ? v! : fallback;
      }

      return AppSettings._(prefs)
        .._timeButtonAction = byName(TimeButtonAction.values,
            _kTimeButtonAction, TimeButtonAction.saveClip)
        .._recordSound = prefs.getBool(_kRecordSound) ?? false
        .._camera = prefs.getString(_kCamera)
        .._bufferMinutes =
            bufferChoices.contains(minutes) ? minutes! : defaultBufferMinutes
        .._watchBufferMinutes = choice(
            _kWatchBufferMinutes, bufferChoices, defaultWatchBufferMinutes)
        .._quality =
            byName(VideoQuality.values, _kQuality, VideoQuality.hd720)
        .._orientation = byName(
            ScreenOrientation.values, _kOrientation, ScreenOrientation.auto)
        .._keepScreenOn = prefs.getBool(_kKeepScreenOn) ?? true
        .._language =
            byName(AppLanguage.values, _kLanguage, AppLanguage.system)
        .._detection =
            byName(DetectionMode.values, _kDetection, DetectionMode.off)
        .._sensitivity =
            byName(Sensitivity.values, _kSensitivity, Sensitivity.medium)
        .._beforeSeconds = choice(_kBeforeSeconds, beforeChoices, 30)
        .._afterSeconds = choice(_kAfterSeconds, afterChoices, 120)
        .._maxClipMinutes = choice(_kMaxClipMinutes, maxClipChoices, 10)
        .._zone = _parseZone(prefs.getString(_kZone))
        .._ignoreWind = prefs.getBool(_kIgnoreWind) ?? true
        .._iosNativeRecorder = prefs.getBool(_kIosNativeRecorder) ?? true
        .._nativeStartPending = prefs.getBool(_kNativeStartPending) ?? false;
    } catch (_) {
      // Storage unavailable (e.g. private browsing): use defaults.
      return AppSettings._(null);
    }
  }

  Future<void> setTimeButtonAction(TimeButtonAction value) async {
    _timeButtonAction = value;
    notifyListeners();
    await _prefs?.setString(_kTimeButtonAction, value.name);
  }

  Future<void> setRecordSound(bool value) async {
    _recordSound = value;
    notifyListeners();
    await _prefs?.setBool(_kRecordSound, value);
  }

  Future<void> setCamera(String value) async {
    _camera = value;
    notifyListeners();
    await _prefs?.setString(_kCamera, value);
  }

  /// Sets the buffer length of the current mode (car or Watch mode).
  Future<void> setBufferMinutes(int value) async {
    final watch = _detection == DetectionMode.motion;
    if (watch) {
      _watchBufferMinutes = value;
    } else {
      _bufferMinutes = value;
    }
    notifyListeners();
    await _prefs?.setInt(watch ? _kWatchBufferMinutes : _kBufferMinutes, value);
  }

  Future<void> setQuality(VideoQuality value) async {
    _quality = value;
    notifyListeners();
    await _prefs?.setString(_kQuality, value.name);
  }

  Future<void> setOrientation(ScreenOrientation value) async {
    _orientation = value;
    notifyListeners();
    await _prefs?.setString(_kOrientation, value.name);
  }

  Future<void> setKeepScreenOn(bool value) async {
    _keepScreenOn = value;
    notifyListeners();
    await _prefs?.setBool(_kKeepScreenOn, value);
  }

  Future<void> setLanguage(AppLanguage value) async {
    _language = value;
    notifyListeners();
    await _prefs?.setString(_kLanguage, value.name);
  }

  Future<void> setDetection(DetectionMode value) async {
    _detection = value;
    notifyListeners();
    await _prefs?.setString(_kDetection, value.name);
  }

  Future<void> setSensitivity(Sensitivity value) async {
    _sensitivity = value;
    notifyListeners();
    await _prefs?.setString(_kSensitivity, value.name);
  }

  Future<void> setBeforeSeconds(int value) async {
    _beforeSeconds = value;
    notifyListeners();
    await _prefs?.setInt(_kBeforeSeconds, value);
  }

  Future<void> setAfterSeconds(int value) async {
    _afterSeconds = value;
    notifyListeners();
    await _prefs?.setInt(_kAfterSeconds, value);
  }

  Future<void> setMaxClipMinutes(int value) async {
    _maxClipMinutes = value;
    notifyListeners();
    await _prefs?.setInt(_kMaxClipMinutes, value);
  }

  Future<void> setIgnoreWind(bool value) async {
    _ignoreWind = value;
    notifyListeners();
    await _prefs?.setBool(_kIgnoreWind, value);
  }

  Future<void> setIosNativeRecorder(bool value) async {
    _iosNativeRecorder = value;
    notifyListeners();
    await _prefs?.setBool(_kIosNativeRecorder, value);
  }

  /// No [notifyListeners]: nothing on screen depends on it.
  Future<void> setNativeStartPending(bool value) async {
    if (value == _nativeStartPending) return;
    _nativeStartPending = value;
    await _prefs?.setBool(_kNativeStartPending, value);
  }

  /// [value]: left, top, right, bottom (0..1), or null for the whole image.
  Future<void> setZone(List<double>? value) async {
    _zone = value;
    notifyListeners();
    if (value == null) {
      await _prefs?.remove(_kZone);
    } else {
      await _prefs?.setString(_kZone, value.join(','));
    }
  }

  static List<double>? _parseZone(String? stored) {
    final parts = stored?.split(',').map(double.tryParse).toList();
    if (parts == null || parts.length != 4 || parts.contains(null)) {
      return null;
    }
    return parts.cast<double>();
  }
}

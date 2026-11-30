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
  static const _kQuality = 'quality';
  static const _kOrientation = 'orientation';
  static const _kKeepScreenOn = 'keepScreenOn';
  static const _kLanguage = 'language';

  /// The buffer lengths offered (minutes).
  static const bufferChoices = [2, 5, 10];

  final SharedPreferences? _prefs;
  TimeButtonAction _timeButtonAction = TimeButtonAction.saveClip;
  bool _recordSound = false;
  String? _camera;
  int _bufferMinutes = 2;
  VideoQuality _quality = VideoQuality.hd720;
  ScreenOrientation _orientation = ScreenOrientation.auto;
  bool _keepScreenOn = true;
  AppLanguage _language = AppLanguage.system;

  TimeButtonAction get timeButtonAction => _timeButtonAction;

  /// Record the microphone too. Off by default: it would also record
  /// what passengers say.
  bool get recordSound => _recordSound;

  /// The camera chosen with the switch button: "back"/"front" on Android,
  /// the camera's name elsewhere. Null: the back camera.
  String? get camera => _camera;

  /// How much history the ring buffer keeps.
  Duration get bufferLength => Duration(minutes: _bufferMinutes);

  VideoQuality get quality => _quality;

  ScreenOrientation get orientation => _orientation;

  /// Keep the screen from turning off while the live view is shown.
  bool get keepScreenOn => _keepScreenOn;

  AppLanguage get language => _language;

  static Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      T byName<T extends Enum>(List<T> values, String key, T fallback) {
        final stored = prefs.getString(key);
        return values.firstWhere((v) => v.name == stored,
            orElse: () => fallback);
      }

      final minutes = prefs.getInt(_kBufferMinutes);
      return AppSettings._(prefs)
        .._timeButtonAction = byName(TimeButtonAction.values,
            _kTimeButtonAction, TimeButtonAction.saveClip)
        .._recordSound = prefs.getBool(_kRecordSound) ?? false
        .._camera = prefs.getString(_kCamera)
        .._bufferMinutes = bufferChoices.contains(minutes) ? minutes! : 2
        .._quality =
            byName(VideoQuality.values, _kQuality, VideoQuality.hd720)
        .._orientation = byName(
            ScreenOrientation.values, _kOrientation, ScreenOrientation.auto)
        .._keepScreenOn = prefs.getBool(_kKeepScreenOn) ?? true
        .._language =
            byName(AppLanguage.values, _kLanguage, AppLanguage.system);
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

  Future<void> setBufferMinutes(int value) async {
    _bufferMinutes = value;
    notifyListeners();
    await _prefs?.setInt(_kBufferMinutes, value);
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
}

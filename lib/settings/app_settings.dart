import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a time button (15s, 30s, 1m, 1m50) does when tapped.
enum TimeButtonAction {
  /// Default: keep the last N seconds as a clip; the live view continues.
  saveClip,

  /// Show the past N seconds on screen (recording continues underneath).
  replay,
}

/// User settings, remembered between launches.
///
/// `shared_preferences` is a small key/value store: Android/iOS preferences
/// on the phone, `localStorage` in the browser.
class AppSettings extends ChangeNotifier {
  AppSettings._(
      this._prefs, this._timeButtonAction, this._recordSound, this._camera);

  static const _kTimeButtonAction = 'timeButtonAction';
  static const _kRecordSound = 'recordSound';
  static const _kCamera = 'camera';

  final SharedPreferences? _prefs;
  TimeButtonAction _timeButtonAction;
  bool _recordSound;
  String? _camera;

  TimeButtonAction get timeButtonAction => _timeButtonAction;

  /// Record the microphone too. Off by default: it would also record
  /// what passengers say.
  bool get recordSound => _recordSound;

  /// The camera chosen with the switch button: "back"/"front" on Android,
  /// the camera's name elsewhere. Null: the back camera.
  String? get camera => _camera;

  static Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_kTimeButtonAction);
      final action = TimeButtonAction.values.firstWhere(
        (a) => a.name == stored,
        orElse: () => TimeButtonAction.saveClip,
      );
      return AppSettings._(
        prefs,
        action,
        prefs.getBool(_kRecordSound) ?? false,
        prefs.getString(_kCamera),
      );
    } catch (_) {
      // Storage unavailable (e.g. private browsing): use defaults.
      return AppSettings._(null, TimeButtonAction.saveClip, false, null);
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
}

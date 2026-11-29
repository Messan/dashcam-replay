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
  AppSettings._(this._prefs, this._timeButtonAction);

  static const _kTimeButtonAction = 'timeButtonAction';

  final SharedPreferences? _prefs;
  TimeButtonAction _timeButtonAction;

  TimeButtonAction get timeButtonAction => _timeButtonAction;

  static Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_kTimeButtonAction);
      final action = TimeButtonAction.values.firstWhere(
        (a) => a.name == stored,
        orElse: () => TimeButtonAction.saveClip,
      );
      return AppSettings._(prefs, action);
    } catch (_) {
      // Storage unavailable (e.g. private browsing): use defaults.
      return AppSettings._(null, TimeButtonAction.saveClip);
    }
  }

  Future<void> setTimeButtonAction(TimeButtonAction value) async {
    _timeButtonAction = value;
    notifyListeners();
    await _prefs?.setString(_kTimeButtonAction, value.name);
  }
}

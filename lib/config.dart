/// Central place for the app's tunable values.
///
/// User-adjustable values (buffer length, quality...) live in
/// `lib/settings/app_settings.dart`.
class AppConfig {
  AppConfig._(); // Not meant to be instantiated.

  /// Length of each recorded file. Shorter = finer rewind steps but more
  /// small gaps between files (Phase 1 limitation, fixed in Phase 2).
  static const Duration segmentLength = Duration(seconds: 5);

  /// The rewind buttons shown on the live screen.
  static const List<Duration> rewindOptions = [
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(seconds: 110), // 1m50
  ];
}

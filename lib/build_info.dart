/// Which build of the app this is, shown in Settings > About.
///
/// FLUTTER CONCEPT: `--dart-define`
/// Values given on the build command line, e.g.
/// `flutter build web --dart-define=GIT_COMMIT=abc1234`, become constants
/// the code reads with `String.fromEnvironment`. The GitHub deployment
/// passes them (see .github/workflows/deploy-web.yml); a build without
/// them shows "dev build".
abstract final class BuildInfo {
  /// App version from pubspec.yaml, e.g. "1.0.0+1".
  static const version = String.fromEnvironment('APP_VERSION');

  /// Full git commit hash the app was built from.
  static const commit = String.fromEnvironment('GIT_COMMIT');

  /// Build date, e.g. "2026-11-29".
  static const date = String.fromEnvironment('BUILD_DATE');

  static bool get isDevBuild => commit.isEmpty;

  /// First 7 characters, as GitHub shows commits.
  static String get shortCommit =>
      commit.length > 7 ? commit.substring(0, 7) : commit;

  /// "1.0.0 (build 1)" from "1.0.0+1".
  static String get versionLabel {
    if (version.isEmpty) return 'dev build';
    final parts = version.split('+');
    return parts.length == 2 ? '${parts[0]} (build ${parts[1]})' : version;
  }

  /// The commit on GitHub.
  static Uri get commitUrl => Uri.parse(
      'https://github.com/Messan/dashcam-replay/commit/$commit');
}

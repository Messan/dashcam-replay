// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get clipSaveFailed => 'Could not save the clip';

  @override
  String clipSaved(String duration) {
    return '✓ Clip saved: last $duration';
  }

  @override
  String bufferPill(String available, String max) {
    return 'Buffer $available / $max';
  }

  @override
  String get savingClip => 'Saving clip…';

  @override
  String get savedClips => 'Saved clips';

  @override
  String get settings => 'Settings';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get recordingStopped => 'Recording stopped';

  @override
  String get startRecording => 'Start recording';

  @override
  String get cameraError => 'Camera error';

  @override
  String get cameraPermissionDenied =>
      'Camera access was refused. Allow it in the phone or browser settings, then tap Retry.';

  @override
  String get retry => 'Retry';

  @override
  String get startingCamera => 'Starting camera…';

  @override
  String get sectionTimeButtons => 'Time buttons (15s, 30s, 1m, 1m50)';

  @override
  String get saveClipTitle => 'Save clip (default)';

  @override
  String get saveClipSubtitle =>
      'Keeps the last seconds as a clip. The live view continues; watch clips later from the clips screen.';

  @override
  String get openReplayTitle => 'Open replay';

  @override
  String get openReplaySubtitle =>
      'Shows the past seconds on screen right away. Recording continues in the background.';

  @override
  String get sectionRecording => 'Recording';

  @override
  String get bufferLengthTitle => 'Buffer length';

  @override
  String get bufferLengthSubtitle =>
      'How far back you can go. Longer uses more storage (memory in the browser: about 20 MB per minute).';

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String get videoQualityTitle => 'Video quality';

  @override
  String get videoQualitySubtitle =>
      '1080p is sharper (licence plates) but makes bigger files and a warmer phone.';

  @override
  String get recordSoundTitle => 'Record sound';

  @override
  String get recordSoundSubtitle =>
      'Also records what is said in the car. The microphone permission is asked the first time.';

  @override
  String get sectionDisplay => 'Display';

  @override
  String get alwaysLandscapeTitle => 'Always landscape';

  @override
  String get alwaysLandscapeSubtitle =>
      'For a phone mounted sideways. Phone app only.';

  @override
  String get keepScreenOnTitle => 'Keep screen on';

  @override
  String get keepScreenOnSubtitle =>
      'The screen stays on while the live view is shown.';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'Phone language';

  @override
  String get sectionAbout => 'About';

  @override
  String get taglineStart => 'Can\'t rewind a bad haircut. Go straight to ';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get builtLocally => 'Built locally';

  @override
  String get deleteClipQuestion => 'Delete this clip?';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get browserVersionTitle => 'Browser version';

  @override
  String get browserVersionSubtitle =>
      'Clips are kept only until you close or reload this tab.';

  @override
  String get noClips =>
      'No clips yet.\nTap a time button (15s, 30s, …) on the live screen to save the last seconds.';

  @override
  String get exportVideo => 'Export video';

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get preparingVideo => 'Preparing the video…';

  @override
  String savedInGallery(String where) {
    return 'Saved in the gallery:\n$where';
  }

  @override
  String videoReady(String size) {
    return 'Video ready ($size MB).';
  }

  @override
  String get shareOrSaveVideo => 'Share / Save video';

  @override
  String get download => 'Download';

  @override
  String get ok => 'OK';

  @override
  String get close => 'Close';

  @override
  String get recContinues => 'REC continues';

  @override
  String get replayAgain => 'Replay';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get live => 'LIVE';

  @override
  String get cannotPlay => 'Cannot play this video';
}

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

  @override
  String watchingStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Watching · $count visits',
      one: 'Watching · 1 visit',
      zero: 'Watching · no visit yet',
    );
    return '$_temp0';
  }

  @override
  String shockStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Shock detection on · $count incidents',
      one: 'Shock detection on · 1 incident',
      zero: 'Shock detection on',
    );
    return '$_temp0';
  }

  @override
  String get watching => 'Watching';

  @override
  String get shockWatch => 'Shock detection';

  @override
  String get visitInProgress => 'Visit in progress';

  @override
  String get shockInProgress => 'Shock detected · saving';

  @override
  String get motionUnavailable =>
      'This phone\'s camera can\'t do motion detection while recording.';

  @override
  String get lowStorageDetection =>
      'Phone almost full: no new automatic clips.';

  @override
  String get sectionDetection => 'Automatic detection';

  @override
  String get detectionTitle => 'Save a clip automatically';

  @override
  String get detectionOff => 'Off';

  @override
  String get detectionMotion => 'When something moves';

  @override
  String get detectionShock => 'On a shock (car)';

  @override
  String get detectionSubtitleOff => 'Only the time buttons save clips.';

  @override
  String get detectionSubtitleMotion =>
      'Watch mode: for animals, a garden… Put the phone on a stand, plugged in, then tap Start watching on the live screen: each visit is saved.';

  @override
  String get detectionSubtitleShock =>
      'In the car: a shock or a hard brake saves 30 s before and 30 s after.';

  @override
  String get detectionMotionAndroidOnly =>
      'Motion detection needs the Android app for now.';

  @override
  String get sensitivityTitle => 'Sensitivity';

  @override
  String get sensitivitySubtitleMotion =>
      'Higher catches smaller or slower visitors, with more false alarms (wind, shadows).';

  @override
  String get sensitivitySubtitleShock =>
      'Higher catches lighter shocks, but also potholes and speed bumps.';

  @override
  String get sensitivityLow => 'Low';

  @override
  String get sensitivityMedium => 'Medium';

  @override
  String get sensitivityHigh => 'High';

  @override
  String get beforeTitle => 'Kept before the detection';

  @override
  String get beforeSubtitle =>
      'Taken from the buffer: the clip starts before the visitor was seen.';

  @override
  String get afterTitle => 'Kept after the last motion';

  @override
  String get afterSubtitle =>
      'Recording goes on while it moves, then stops after this time without motion.';

  @override
  String get maxClipTitle => 'Maximum clip length';

  @override
  String get maxClipSubtitle => 'A longer visit is split into several clips.';

  @override
  String seconds(int count) {
    return '$count s';
  }

  @override
  String hours(int count) {
    return '$count h';
  }

  @override
  String get zoneTitle => 'Detection zone';

  @override
  String get zoneWhole => 'Whole image';

  @override
  String get zonePart => 'Part of the image';

  @override
  String get zoneEditTitle => 'Zone to watch';

  @override
  String get zoneEditHint =>
      'Drag on the image to draw the area to watch. Motion elsewhere is ignored.';

  @override
  String get zoneNeedsCamera => 'Start recording to see the image.';

  @override
  String get save => 'Save';

  @override
  String get clipMotion => 'Motion detected';

  @override
  String get clipShock => 'Shock detected';

  @override
  String get autoClipsKept =>
      'Automatic clips: only the latest 50 are kept. Clips saved with the time buttons are never deleted.';

  @override
  String get bufferLongHint => '1 h at 720p uses about 1.8 GB.';

  @override
  String get notWatching => 'Not watching yet';

  @override
  String get startWatching => 'Start watching';

  @override
  String get stopWatching => 'Stop watching';

  @override
  String startingIn(int seconds) {
    return 'Starting in $seconds s · step back';
  }

  @override
  String get notificationNotWatching => 'Ready · tap Start watching in the app';

  @override
  String get windTitle => 'Ignore wind';

  @override
  String get windSubtitle =>
      'Leaves and grass that flicker, and small scattered movements, don\'t count. An animal is one moving blob.';

  @override
  String get detectionLogTitle => 'Detection log';

  @override
  String get detectionLogSubtitle =>
      'What triggered each clip, and what was ignored: useful to adjust the settings.';

  @override
  String get detectionLogEmpty =>
      'Nothing yet. Once watching has started, visits and the movements that were ignored show up here.';

  @override
  String get logWatchStarted => 'Watching started';

  @override
  String get logWatchStopped => 'Watching stopped';

  @override
  String logVisit(String duration) {
    return 'Visit · moved for $duration';
  }

  @override
  String get logShock => 'Shock';

  @override
  String logWind(int count) {
    return 'Ignored as wind ($count×)';
  }

  @override
  String logNearMiss(int count) {
    return 'Small movement, below the threshold ($count×)';
  }

  @override
  String logLighting(int count) {
    return 'Light change ignored ($count×)';
  }

  @override
  String get logPhoneFull => 'Not saved: phone almost full';

  @override
  String logPeak(String peak, String threshold) {
    return 'Peak $peak · threshold $threshold';
  }

  @override
  String logPeakRaw(String peak, String raw, String threshold) {
    return 'Peak $peak ($raw without the wind filter) · threshold $threshold';
  }

  @override
  String logSettings(String sensitivity, String wind, String zone) {
    return 'Sensitivity: $sensitivity · wind filter: $wind · zone: $zone';
  }

  @override
  String get logOn => 'on';

  @override
  String get logOff => 'off';

  @override
  String get logCopy => 'Copy the log';

  @override
  String get logCopied => 'Log copied: paste it in a message.';

  @override
  String get logClear => 'Clear the log';

  @override
  String get logClearQuestion => 'Clear the detection log?';

  @override
  String get clear => 'Clear';

  @override
  String get iosRecorderTitle => 'New iPhone recorder';

  @override
  String get iosRecorderSubtitle =>
      'No gaps between files, and Watch mode. Turn it off to go back to the classic recorder if recording has problems.';

  @override
  String get iosRecorderCrashed =>
      'The new iPhone recorder stopped unexpectedly last time: the classic recorder is used. You can turn it back on in Settings.';

  @override
  String iosRecorderFailed(String message) {
    return 'The new iPhone recorder could not start ($message): the classic recorder is used for now.';
  }

  @override
  String get detectionMotionNeedsNative =>
      'Needs the new iPhone recorder (Settings > Recording).';
}

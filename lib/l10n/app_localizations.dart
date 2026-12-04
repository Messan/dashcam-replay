import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @clipSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the clip'**
  String get clipSaveFailed;

  /// Confirmation after a time button saved a clip.
  ///
  /// In en, this message translates to:
  /// **'✓ Clip saved: last {duration}'**
  String clipSaved(String duration);

  /// Live screen: how much video the ring buffer holds.
  ///
  /// In en, this message translates to:
  /// **'Buffer {available} / {max}'**
  String bufferPill(String available, String max);

  /// No description provided for @savingClip.
  ///
  /// In en, this message translates to:
  /// **'Saving clip…'**
  String get savingClip;

  /// No description provided for @savedClips.
  ///
  /// In en, this message translates to:
  /// **'Saved clips'**
  String get savedClips;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @recordingStopped.
  ///
  /// In en, this message translates to:
  /// **'Recording stopped'**
  String get recordingStopped;

  /// No description provided for @startRecording.
  ///
  /// In en, this message translates to:
  /// **'Start recording'**
  String get startRecording;

  /// No description provided for @cameraError.
  ///
  /// In en, this message translates to:
  /// **'Camera error'**
  String get cameraError;

  /// No description provided for @cameraPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access was refused. Allow it in the phone or browser settings, then tap Retry.'**
  String get cameraPermissionDenied;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @startingCamera.
  ///
  /// In en, this message translates to:
  /// **'Starting camera…'**
  String get startingCamera;

  /// No description provided for @sectionTimeButtons.
  ///
  /// In en, this message translates to:
  /// **'Time buttons (15s, 30s, 1m, 1m50)'**
  String get sectionTimeButtons;

  /// No description provided for @saveClipTitle.
  ///
  /// In en, this message translates to:
  /// **'Save clip (default)'**
  String get saveClipTitle;

  /// No description provided for @saveClipSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keeps the last seconds as a clip. The live view continues; watch clips later from the clips screen.'**
  String get saveClipSubtitle;

  /// No description provided for @openReplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Open replay'**
  String get openReplayTitle;

  /// No description provided for @openReplaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows the past seconds on screen right away. Recording continues in the background.'**
  String get openReplaySubtitle;

  /// No description provided for @sectionRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get sectionRecording;

  /// No description provided for @bufferLengthTitle.
  ///
  /// In en, this message translates to:
  /// **'Buffer length'**
  String get bufferLengthTitle;

  /// No description provided for @bufferLengthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How far back you can go. Longer uses more storage (memory in the browser: about 20 MB per minute).'**
  String get bufferLengthSubtitle;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String minutes(int count);

  /// No description provided for @videoQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Video quality'**
  String get videoQualityTitle;

  /// No description provided for @videoQualitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'1080p is sharper (licence plates) but makes bigger files and a warmer phone.'**
  String get videoQualitySubtitle;

  /// No description provided for @recordSoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Record sound'**
  String get recordSoundTitle;

  /// No description provided for @recordSoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Also records what is said in the car. The microphone permission is asked the first time.'**
  String get recordSoundSubtitle;

  /// No description provided for @sectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get sectionDisplay;

  /// No description provided for @alwaysLandscapeTitle.
  ///
  /// In en, this message translates to:
  /// **'Always landscape'**
  String get alwaysLandscapeTitle;

  /// No description provided for @alwaysLandscapeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For a phone mounted sideways. Phone app only.'**
  String get alwaysLandscapeSubtitle;

  /// No description provided for @keepScreenOnTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get keepScreenOnTitle;

  /// No description provided for @keepScreenOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The screen stays on while the live view is shown.'**
  String get keepScreenOnSubtitle;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// Language choice that follows the phone / browser language.
  ///
  /// In en, this message translates to:
  /// **'Phone language'**
  String get languageSystem;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// Salon tagline, before the salon's name (a link). Keep the trailing space.
  ///
  /// In en, this message translates to:
  /// **'Can\'t rewind a bad haircut. Go straight to '**
  String get taglineStart;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @builtLocally.
  ///
  /// In en, this message translates to:
  /// **'Built locally'**
  String get builtLocally;

  /// No description provided for @deleteClipQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this clip?'**
  String get deleteClipQuestion;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @browserVersionTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser version'**
  String get browserVersionTitle;

  /// No description provided for @browserVersionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clips are kept only until you close or reload this tab.'**
  String get browserVersionSubtitle;

  /// No description provided for @noClips.
  ///
  /// In en, this message translates to:
  /// **'No clips yet.\nTap a time button (15s, 30s, …) on the live screen to save the last seconds.'**
  String get noClips;

  /// No description provided for @exportVideo.
  ///
  /// In en, this message translates to:
  /// **'Export video'**
  String get exportVideo;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @preparingVideo.
  ///
  /// In en, this message translates to:
  /// **'Preparing the video…'**
  String get preparingVideo;

  /// No description provided for @savedInGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved in the gallery:\n{where}'**
  String savedInGallery(String where);

  /// No description provided for @videoReady.
  ///
  /// In en, this message translates to:
  /// **'Video ready ({size} MB).'**
  String videoReady(String size);

  /// No description provided for @shareOrSaveVideo.
  ///
  /// In en, this message translates to:
  /// **'Share / Save video'**
  String get shareOrSaveVideo;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @recContinues.
  ///
  /// In en, this message translates to:
  /// **'REC continues'**
  String get recContinues;

  /// Button at the end of a clip: play it again from the start.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replayAgain;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Button that leaves replay and goes back to the live camera.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get live;

  /// No description provided for @cannotPlay.
  ///
  /// In en, this message translates to:
  /// **'Cannot play this video'**
  String get cannotPlay;

  /// Android recording notification text in Watch mode.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Watching · no visit yet} =1{Watching · 1 visit} other{Watching · {count} visits}}'**
  String watchingStatus(int count);

  /// Android recording notification text in shock mode.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Shock detection on} =1{Shock detection on · 1 incident} other{Shock detection on · {count} incidents}}'**
  String shockStatus(int count);

  /// Live screen: label of the motion meter (Watch mode on).
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get watching;

  /// No description provided for @shockWatch.
  ///
  /// In en, this message translates to:
  /// **'Shock detection'**
  String get shockWatch;

  /// Live screen banner while motion is being recorded.
  ///
  /// In en, this message translates to:
  /// **'Visit in progress'**
  String get visitInProgress;

  /// No description provided for @shockInProgress.
  ///
  /// In en, this message translates to:
  /// **'Shock detected · saving'**
  String get shockInProgress;

  /// No description provided for @motionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s camera can\'t do motion detection while recording.'**
  String get motionUnavailable;

  /// No description provided for @lowStorageDetection.
  ///
  /// In en, this message translates to:
  /// **'Phone almost full: no new automatic clips.'**
  String get lowStorageDetection;

  /// No description provided for @sectionDetection.
  ///
  /// In en, this message translates to:
  /// **'Automatic detection'**
  String get sectionDetection;

  /// No description provided for @detectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Save a clip automatically'**
  String get detectionTitle;

  /// No description provided for @detectionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get detectionOff;

  /// No description provided for @detectionMotion.
  ///
  /// In en, this message translates to:
  /// **'When something moves'**
  String get detectionMotion;

  /// No description provided for @detectionShock.
  ///
  /// In en, this message translates to:
  /// **'On a shock (car)'**
  String get detectionShock;

  /// No description provided for @detectionSubtitleOff.
  ///
  /// In en, this message translates to:
  /// **'Only the time buttons save clips.'**
  String get detectionSubtitleOff;

  /// No description provided for @detectionSubtitleMotion.
  ///
  /// In en, this message translates to:
  /// **'Watch mode: for animals, a garden… Put the phone on a stand, plugged in, then tap Start watching on the live screen: each visit is saved.'**
  String get detectionSubtitleMotion;

  /// No description provided for @detectionSubtitleShock.
  ///
  /// In en, this message translates to:
  /// **'In the car: a shock or a hard brake saves 30 s before and 30 s after.'**
  String get detectionSubtitleShock;

  /// No description provided for @detectionMotionAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Motion detection needs the Android app for now.'**
  String get detectionMotionAndroidOnly;

  /// No description provided for @sensitivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Sensitivity'**
  String get sensitivityTitle;

  /// No description provided for @sensitivitySubtitleMotion.
  ///
  /// In en, this message translates to:
  /// **'Higher catches smaller or slower visitors, with more false alarms (wind, shadows).'**
  String get sensitivitySubtitleMotion;

  /// No description provided for @sensitivitySubtitleShock.
  ///
  /// In en, this message translates to:
  /// **'Higher catches lighter shocks, but also potholes and speed bumps.'**
  String get sensitivitySubtitleShock;

  /// No description provided for @sensitivityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get sensitivityLow;

  /// No description provided for @sensitivityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sensitivityMedium;

  /// No description provided for @sensitivityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get sensitivityHigh;

  /// No description provided for @beforeTitle.
  ///
  /// In en, this message translates to:
  /// **'Kept before the detection'**
  String get beforeTitle;

  /// No description provided for @beforeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Taken from the buffer: the clip starts before the visitor was seen.'**
  String get beforeSubtitle;

  /// No description provided for @afterTitle.
  ///
  /// In en, this message translates to:
  /// **'Kept after the last motion'**
  String get afterTitle;

  /// No description provided for @afterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recording goes on while it moves, then stops after this time without motion.'**
  String get afterSubtitle;

  /// No description provided for @maxClipTitle.
  ///
  /// In en, this message translates to:
  /// **'Maximum clip length'**
  String get maxClipTitle;

  /// No description provided for @maxClipSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A longer visit is split into several clips.'**
  String get maxClipSubtitle;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String seconds(int count);

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String hours(int count);

  /// No description provided for @zoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Detection zone'**
  String get zoneTitle;

  /// No description provided for @zoneWhole.
  ///
  /// In en, this message translates to:
  /// **'Whole image'**
  String get zoneWhole;

  /// No description provided for @zonePart.
  ///
  /// In en, this message translates to:
  /// **'Part of the image'**
  String get zonePart;

  /// No description provided for @zoneEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Zone to watch'**
  String get zoneEditTitle;

  /// No description provided for @zoneEditHint.
  ///
  /// In en, this message translates to:
  /// **'Drag on the image to draw the area to watch. Motion elsewhere is ignored.'**
  String get zoneEditHint;

  /// No description provided for @zoneNeedsCamera.
  ///
  /// In en, this message translates to:
  /// **'Start recording to see the image.'**
  String get zoneNeedsCamera;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @clipMotion.
  ///
  /// In en, this message translates to:
  /// **'Motion detected'**
  String get clipMotion;

  /// No description provided for @clipShock.
  ///
  /// In en, this message translates to:
  /// **'Shock detected'**
  String get clipShock;

  /// No description provided for @autoClipsKept.
  ///
  /// In en, this message translates to:
  /// **'Automatic clips: only the latest 50 are kept. Clips saved with the time buttons are never deleted.'**
  String get autoClipsKept;

  /// No description provided for @bufferLongHint.
  ///
  /// In en, this message translates to:
  /// **'1 h at 720p uses about 1.8 GB.'**
  String get bufferLongHint;

  /// Live screen, Watch mode selected but not started: the user positions the phone.
  ///
  /// In en, this message translates to:
  /// **'Not watching yet'**
  String get notWatching;

  /// No description provided for @startWatching.
  ///
  /// In en, this message translates to:
  /// **'Start watching'**
  String get startWatching;

  /// No description provided for @stopWatching.
  ///
  /// In en, this message translates to:
  /// **'Stop watching'**
  String get stopWatching;

  /// Countdown after Start watching, so the user's hand is not detected.
  ///
  /// In en, this message translates to:
  /// **'Starting in {seconds} s · step back'**
  String startingIn(int seconds);

  /// No description provided for @notificationNotWatching.
  ///
  /// In en, this message translates to:
  /// **'Ready · tap Start watching in the app'**
  String get notificationNotWatching;

  /// No description provided for @windTitle.
  ///
  /// In en, this message translates to:
  /// **'Ignore wind'**
  String get windTitle;

  /// No description provided for @windSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Leaves and grass that flicker, and small scattered movements, don\'t count. An animal is one moving blob.'**
  String get windSubtitle;

  /// No description provided for @detectionLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Detection log'**
  String get detectionLogTitle;

  /// No description provided for @detectionLogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What triggered each clip, and what was ignored: useful to adjust the settings.'**
  String get detectionLogSubtitle;

  /// No description provided for @detectionLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet. Once watching has started, visits and the movements that were ignored show up here.'**
  String get detectionLogEmpty;

  /// No description provided for @logWatchStarted.
  ///
  /// In en, this message translates to:
  /// **'Watching started'**
  String get logWatchStarted;

  /// No description provided for @logWatchStopped.
  ///
  /// In en, this message translates to:
  /// **'Watching stopped'**
  String get logWatchStopped;

  /// Detection log line: a visit; duration like 1:35
  ///
  /// In en, this message translates to:
  /// **'Visit · moved for {duration}'**
  String logVisit(String duration);

  /// No description provided for @logShock.
  ///
  /// In en, this message translates to:
  /// **'Shock'**
  String get logShock;

  /// No description provided for @logWind.
  ///
  /// In en, this message translates to:
  /// **'Ignored as wind ({count}×)'**
  String logWind(int count);

  /// No description provided for @logNearMiss.
  ///
  /// In en, this message translates to:
  /// **'Small movement, below the threshold ({count}×)'**
  String logNearMiss(int count);

  /// No description provided for @logLighting.
  ///
  /// In en, this message translates to:
  /// **'Light change ignored ({count}×)'**
  String logLighting(int count);

  /// No description provided for @logPhoneFull.
  ///
  /// In en, this message translates to:
  /// **'Not saved: phone almost full'**
  String get logPhoneFull;

  /// Peak level of a detection and the threshold, e.g. 3.2 % / 1 %, or 2.4 g
  ///
  /// In en, this message translates to:
  /// **'Peak {peak} · threshold {threshold}'**
  String logPeak(String peak, String threshold);

  /// No description provided for @logPeakRaw.
  ///
  /// In en, this message translates to:
  /// **'Peak {peak} ({raw} without the wind filter) · threshold {threshold}'**
  String logPeakRaw(String peak, String raw, String threshold);

  /// No description provided for @logSettings.
  ///
  /// In en, this message translates to:
  /// **'Sensitivity: {sensitivity} · wind filter: {wind} · zone: {zone}'**
  String logSettings(String sensitivity, String wind, String zone);

  /// No description provided for @logOn.
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get logOn;

  /// No description provided for @logOff.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get logOff;

  /// No description provided for @logCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the log'**
  String get logCopy;

  /// No description provided for @logCopied.
  ///
  /// In en, this message translates to:
  /// **'Log copied: paste it in a message.'**
  String get logCopied;

  /// No description provided for @logClear.
  ///
  /// In en, this message translates to:
  /// **'Clear the log'**
  String get logClear;

  /// No description provided for @logClearQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear the detection log?'**
  String get logClearQuestion;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @iosRecorderTitle.
  ///
  /// In en, this message translates to:
  /// **'New iPhone recorder'**
  String get iosRecorderTitle;

  /// No description provided for @iosRecorderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No gaps between files, and Watch mode. Turn it off to go back to the classic recorder if recording has problems.'**
  String get iosRecorderSubtitle;

  /// No description provided for @iosRecorderCrashed.
  ///
  /// In en, this message translates to:
  /// **'The new iPhone recorder stopped unexpectedly last time: the classic recorder is used. You can turn it back on in Settings.'**
  String get iosRecorderCrashed;

  /// No description provided for @iosRecorderFailed.
  ///
  /// In en, this message translates to:
  /// **'The new iPhone recorder could not start ({message}): the classic recorder is used for now.'**
  String iosRecorderFailed(String message);

  /// No description provided for @detectionMotionNeedsNative.
  ///
  /// In en, this message translates to:
  /// **'Needs the new iPhone recorder (Settings > Recording).'**
  String get detectionMotionNeedsNative;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

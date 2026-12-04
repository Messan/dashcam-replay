import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../build_info.dart';
import '../detection/detection_log.dart';
import '../l10n/app_localizations.dart';
import '../recording/segment_recorder.dart';
import '../settings/app_settings.dart';
import 'app_colors.dart';
import 'detection_log_screen.dart';
import 'widgets/okatana_mark.dart';
import 'zone_screen.dart';

/// Settings: time buttons, detection, recording, display, about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    this.recorder,
    this.log,
  });

  final AppSettings settings;

  /// Needed to draw the detection zone on the live image.
  final SegmentRecorder? recorder;

  /// The detection log (opened from the Detection section).
  final DetectionLog? log;

  @override
  Widget build(BuildContext context) {
    // FLUTTER CONCEPT: AppLocalizations
    // The texts of the current language, generated from lib/l10n/*.arb.
    // `l.settings` is "Settings" in English, "Réglages" in French.
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListenableBuilder(
        // The recorder too: whether Watch mode is possible depends on which
        // recorder runs (iPhone).
        listenable: Listenable.merge([settings, ?recorder]),
        builder: (context, _) => ListView(
          children: [
            _Section(l.sectionTimeButtons),
            // FLUTTER CONCEPT: RadioGroup
            // Wraps several radio buttons so only one can be selected; it
            // holds the current value and reports changes.
            RadioGroup<TimeButtonAction>(
              groupValue: settings.timeButtonAction,
              onChanged: (value) {
                if (value != null) settings.setTimeButtonAction(value);
              },
              child: Column(
                children: [
                  RadioListTile<TimeButtonAction>(
                    value: TimeButtonAction.saveClip,
                    secondary: const Icon(Icons.save_alt),
                    title: Text(l.saveClipTitle),
                    subtitle: Text(l.saveClipSubtitle),
                  ),
                  RadioListTile<TimeButtonAction>(
                    value: TimeButtonAction.replay,
                    secondary: const Icon(Icons.replay),
                    title: Text(l.openReplayTitle),
                    subtitle: Text(l.openReplaySubtitle),
                  ),
                ],
              ),
            ),
            ..._detection(context, l),
            _Section(l.sectionRecording),
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(l.bufferLengthTitle),
              subtitle: Text(l.bufferLengthSubtitle),
              trailing: _Choice<int>(
                value: settings.bufferLength.inMinutes,
                values: AppSettings.bufferChoices,
                label: (m) => m >= 60 ? l.hours(m ~/ 60) : l.minutes(m),
                onChanged: settings.setBufferMinutes,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.high_quality_outlined),
              title: Text(l.videoQualityTitle),
              subtitle: Text(l.videoQualitySubtitle),
              trailing: _Choice<VideoQuality>(
                value: settings.quality,
                values: VideoQuality.values,
                label: (q) => '${q.lines}p',
                onChanged: settings.setQuality,
              ),
            ),
            SwitchListTile(
              secondary: Icon(settings.recordSound ? Icons.mic : Icons.mic_off),
              title: Text(l.recordSoundTitle),
              subtitle: Text(l.recordSoundSubtitle),
              value: settings.recordSound,
              onChanged: settings.setRecordSound,
            ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
              SwitchListTile(
                secondary: const Icon(Icons.videocam_outlined),
                title: Text(l.iosRecorderTitle),
                subtitle: Text(l.iosRecorderSubtitle),
                value: settings.iosNativeRecorder,
                onChanged: settings.setIosNativeRecorder,
              ),
            _Section(l.sectionDisplay),
            SwitchListTile(
              secondary: const Icon(Icons.screen_lock_landscape_outlined),
              title: Text(l.alwaysLandscapeTitle),
              subtitle: Text(l.alwaysLandscapeSubtitle),
              value: settings.orientation == ScreenOrientation.landscape,
              onChanged: (on) => settings.setOrientation(
                on ? ScreenOrientation.landscape : ScreenOrientation.auto,
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.light_mode_outlined),
              title: Text(l.keepScreenOnTitle),
              subtitle: Text(l.keepScreenOnSubtitle),
              value: settings.keepScreenOn,
              onChanged: settings.setKeepScreenOn,
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(l.languageTitle),
              trailing: _Choice<AppLanguage>(
                value: settings.language,
                values: AppLanguage.values,
                label: (lang) => lang == AppLanguage.system
                    ? l.languageSystem
                    : lang.nativeName,
                onChanged: settings.setLanguage,
              ),
            ),
            _Section(l.sectionAbout),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  OKatanaMark(size: 56),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dashcam Replay',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        _Tagline(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('@contours_o_katana'),
              subtitle: const Text('Instagram'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              // FLUTTER CONCEPT: url_launcher
              // Asks the system to open a link: the Instagram app if it is
              // installed, otherwise the browser (a new tab on the web).
              onTap: _openInstagram,
            ),
            // FLUTTER CONCEPT: SelectionArea
            // Flutter paints text itself (on the web: on a canvas), so the
            // browser cannot select it like HTML. Texts inside a
            // SelectionArea can be selected and copied (mouse drag + Ctrl+C,
            // right-click, long-press on phones). Testers copy the version
            // and commit into their bug reports.
            SelectionArea(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                // One text with a line break (not title + subtitle): two
                // separate texts would be copied glued together.
                title: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: l.version(BuildInfo.versionLabel)),
                      TextSpan(
                        text: BuildInfo.isDevBuild
                            ? '\n${l.builtLocally}'
                            : '\nCommit ${BuildInfo.shortCommit}'
                                  '${BuildInfo.date.isEmpty ? '' : ' · ${BuildInfo.date}'}',
                        // Same look as a ListTile subtitle.
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: BuildInfo.isDevBuild
                    ? null
                    : const Icon(Icons.open_in_new, size: 18),
                // Opens the commit on GitHub, to see exactly what this
                // build contains.
                onTap: BuildInfo.isDevBuild
                    ? null
                    : () => launchUrl(
                        BuildInfo.commitUrl,
                        mode: LaunchMode.externalApplication,
                      ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

extension on SettingsScreen {
  /// Automatic detection: mode, then the options of that mode.
  List<Widget> _detection(BuildContext context, AppLocalizations l) {
    final mode = settings.detection;
    final motionHere = SegmentRecorder.supportsMotion;
    // Shocks: the phone apps (the browser's motion sensor is unreliable).
    const shockHere = !kIsWeb;
    return [
      _Section(l.sectionDetection),
      RadioGroup<DetectionMode>(
        groupValue: mode,
        onChanged: (value) {
          if (value != null) settings.setDetection(value);
        },
        child: Column(
          children: [
            RadioListTile<DetectionMode>(
              value: DetectionMode.off,
              secondary: const Icon(Icons.do_not_disturb_on_outlined),
              title: Text(l.detectionOff),
              subtitle: Text(l.detectionSubtitleOff),
            ),
            RadioListTile<DetectionMode>(
              value: DetectionMode.motion,
              enabled: motionHere,
              secondary: const Icon(Icons.pets),
              title: Text(l.detectionMotion),
              subtitle: Text(motionHere
                  ? l.detectionSubtitleMotion
                  : !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                      ? l.detectionMotionNeedsNative
                      : l.detectionMotionAndroidOnly),
            ),
            if (shockHere)
              RadioListTile<DetectionMode>(
                value: DetectionMode.shock,
                secondary: const Icon(Icons.car_crash_outlined),
                title: Text(l.detectionShock),
                subtitle: Text(l.detectionSubtitleShock),
              ),
          ],
        ),
      ),
      if (mode != DetectionMode.off)
        ListTile(
          leading: const Icon(Icons.tune),
          title: Text(l.sensitivityTitle),
          subtitle: Text(mode == DetectionMode.motion
              ? l.sensitivitySubtitleMotion
              : l.sensitivitySubtitleShock),
          trailing: _Choice<Sensitivity>(
            value: settings.sensitivity,
            values: Sensitivity.values,
            label: (s) => switch (s) {
              Sensitivity.low => l.sensitivityLow,
              Sensitivity.medium => l.sensitivityMedium,
              Sensitivity.high => l.sensitivityHigh,
            },
            onChanged: settings.setSensitivity,
          ),
        ),
      if (mode == DetectionMode.motion) ...[
        ListTile(
          leading: const Icon(Icons.fast_rewind_outlined),
          title: Text(l.beforeTitle),
          subtitle: Text(l.beforeSubtitle),
          trailing: _Choice<int>(
            value: settings.before.inSeconds,
            values: AppSettings.beforeChoices,
            label: l.seconds,
            onChanged: settings.setBeforeSeconds,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: Text(l.afterTitle),
          subtitle: Text(l.afterSubtitle),
          trailing: _Choice<int>(
            value: settings.after.inSeconds,
            values: AppSettings.afterChoices,
            label: l.seconds,
            onChanged: settings.setAfterSeconds,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.content_cut),
          title: Text(l.maxClipTitle),
          subtitle: Text(l.maxClipSubtitle),
          trailing: _Choice<int>(
            value: settings.maxClipLength.inMinutes,
            values: AppSettings.maxClipChoices,
            label: l.minutes,
            onChanged: settings.setMaxClipMinutes,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.crop_free),
          title: Text(l.zoneTitle),
          subtitle: Text(settings.zone == null ? l.zoneWhole : l.zonePart),
          trailing: const Icon(Icons.chevron_right),
          onTap: recorder == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ZoneScreen(
                        settings: settings,
                        recorder: recorder!,
                      ),
                    ),
                  ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.air),
          title: Text(l.windTitle),
          subtitle: Text(l.windSubtitle),
          value: settings.ignoreWind,
          onChanged: settings.setIgnoreWind,
        ),
      ],
      if (mode != DetectionMode.off && log != null)
        ListTile(
          leading: const Icon(Icons.list_alt),
          title: Text(l.detectionLogTitle),
          subtitle: Text(l.detectionLogSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DetectionLogScreen(log: log!),
            ),
          ),
        ),
    ];
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        letterSpacing: 1,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

Future<void> _openInstagram() => launchUrl(
  Uri.parse('https://www.instagram.com/contours_o_katana/'),
  mode: LaunchMode.externalApplication,
);

/// The salon's tagline; the salon's name is a link to its Instagram.
/// The sentence before the name is translated (`taglineStart`); the name
/// stays the same in every language.
///
/// FLUTTER CONCEPT: `Text.rich` and `TextSpan`
/// One text made of pieces with their own style. A piece can react to taps
/// with a *gesture recognizer*. A recognizer must be disposed when no longer
/// used, so this widget is stateful: it creates it in initState and
/// disposes it in dispose.
class _Tagline extends StatefulWidget {
  const _Tagline();

  @override
  State<_Tagline> createState() => _TaglineState();
}

class _TaglineState extends State<_Tagline> {
  late final TapGestureRecognizer _tap = TapGestureRecognizer()
    ..onTap = _openInstagram;

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: AppColors.brand,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w600,
        ),
        children: [
          TextSpan(text: AppLocalizations.of(context).taglineStart),
          TextSpan(
            text: 'Contours O Katana',
            style: const TextStyle(
              decoration: TextDecoration.underline,
              decorationColor: AppColors.brand,
            ),
            recognizer: _tap,
            mouseCursor: SystemMouseCursors.click,
          ),
          const TextSpan(text: '. '),
          // The scissors, upright (not italic) like in the old About line.
          const TextSpan(
            text: '✂',
            style: TextStyle(fontStyle: FontStyle.normal),
          ),
        ],
      ),
    );
  }
}

/// A small drop-down button showing the current choice (e.g. "2 min").
///
/// FLUTTER CONCEPT: generic widget (`<T>`)
/// The same widget works for numbers (minutes) and enums (quality): `T` is
/// the type of the values, chosen where it is used.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    super.key,
    required this.value,
    required this.values,
    required this.label,
    required this.onChanged,
  });

  final T value;
  final List<T> values;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<T>(
      value: value,
      underline: const SizedBox(),
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(label(v))),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

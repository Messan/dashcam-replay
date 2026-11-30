import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../build_info.dart';
import '../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'app_colors.dart';
import 'widgets/okatana_mark.dart';

/// Settings: time buttons, recording, display, about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    // FLUTTER CONCEPT: AppLocalizations
    // The texts of the current language, generated from lib/l10n/*.arb.
    // `l.settings` is "Settings" in English, "Réglages" in French.
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListenableBuilder(
        listenable: settings,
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
            _Section(l.sectionRecording),
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(l.bufferLengthTitle),
              subtitle: Text(l.bufferLengthSubtitle),
              trailing: _Choice<int>(
                value: settings.bufferLength.inMinutes,
                values: AppSettings.bufferChoices,
                label: l.minutes,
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

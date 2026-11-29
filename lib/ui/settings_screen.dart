import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../build_info.dart';
import '../settings/app_settings.dart';
import 'app_colors.dart';
import 'widgets/okatana_mark.dart';

/// Settings: time buttons, recording, display, about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            const _Section('Time buttons (15s, 30s, 1m, 1m50)'),
            // FLUTTER CONCEPT: RadioGroup
            // Wraps several radio buttons so only one can be selected; it
            // holds the current value and reports changes.
            RadioGroup<TimeButtonAction>(
              groupValue: settings.timeButtonAction,
              onChanged: (value) {
                if (value != null) settings.setTimeButtonAction(value);
              },
              child: const Column(
                children: [
                  RadioListTile<TimeButtonAction>(
                    value: TimeButtonAction.saveClip,
                    secondary: Icon(Icons.save_alt),
                    title: Text('Save clip (default)'),
                    subtitle: Text(
                      'Keeps the last seconds as a clip. The live view '
                      'continues; watch clips later from the clips screen.',
                    ),
                  ),
                  RadioListTile<TimeButtonAction>(
                    value: TimeButtonAction.replay,
                    secondary: Icon(Icons.replay),
                    title: Text('Open replay'),
                    subtitle: Text(
                      'Shows the past seconds on screen right away. '
                      'Recording continues in the background.',
                    ),
                  ),
                ],
              ),
            ),
            const _Section('Recording'),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Buffer length'),
              subtitle: const Text(
                'How far back you can go. Longer uses more storage '
                '(memory in the browser: about 20 MB per minute).',
              ),
              trailing: _Choice<int>(
                value: settings.bufferLength.inMinutes,
                values: AppSettings.bufferChoices,
                label: (m) => '$m min',
                onChanged: settings.setBufferMinutes,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.high_quality_outlined),
              title: const Text('Video quality'),
              subtitle: const Text(
                '1080p is sharper (licence plates) but makes bigger files '
                'and a warmer phone.',
              ),
              trailing: _Choice<VideoQuality>(
                value: settings.quality,
                values: VideoQuality.values,
                label: (q) => '${q.lines}p',
                onChanged: settings.setQuality,
              ),
            ),
            SwitchListTile(
              secondary: Icon(
                  settings.recordSound ? Icons.mic : Icons.mic_off),
              title: const Text('Record sound'),
              subtitle: const Text(
                'Also records what is said in the car. The microphone '
                'permission is asked the first time.',
              ),
              value: settings.recordSound,
              onChanged: settings.setRecordSound,
            ),
            const _Section('Display'),
            SwitchListTile(
              secondary: const Icon(Icons.screen_lock_landscape_outlined),
              title: const Text('Always landscape'),
              subtitle: const Text(
                'For a phone mounted sideways. Phone app only.',
              ),
              value: settings.orientation == ScreenOrientation.landscape,
              onChanged: (on) => settings.setOrientation(
                  on ? ScreenOrientation.landscape : ScreenOrientation.auto),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.light_mode_outlined),
              title: const Text('Keep screen on'),
              subtitle: const Text(
                'The screen stays on while the live view is shown.',
              ),
              value: settings.keepScreenOn,
              onChanged: settings.setKeepScreenOn,
            ),
            const _Section('About'),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(children: [
                OKatanaMark(size: 56),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dashcam Replay',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      _Tagline(),
                    ],
                  ),
                ),
              ]),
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
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('Version ${BuildInfo.versionLabel}'),
              subtitle: Text(
                BuildInfo.isDevBuild
                    ? 'Built locally'
                    : 'Commit ${BuildInfo.shortCommit}'
                        '${BuildInfo.date.isEmpty ? '' : ' · ${BuildInfo.date}'}',
              ),
              trailing: BuildInfo.isDevBuild
                  ? null
                  : const Icon(Icons.open_in_new, size: 18),
              // Opens the commit on GitHub, to see exactly what this
              // build contains.
              onTap: BuildInfo.isDevBuild
                  ? null
                  : () => launchUrl(BuildInfo.commitUrl,
                      mode: LaunchMode.externalApplication),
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
///
/// French version, kept for the translation:
/// « Une coupe ratée, ça ne se rembobine pas. Passez direct chez
/// Contours O Katana. »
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
          const TextSpan(text: "Can't rewind a bad haircut. Go straight to "),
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

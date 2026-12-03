import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../detection/detection_log.dart';
import '../l10n/app_localizations.dart';
import '../settings/app_settings.dart';
import 'format.dart';

/// The detection log: one line per visit, shock, or group of ignored
/// movements, newest first. "Copy" puts it all as text in the clipboard,
/// so a tester can paste it in a message.
class DetectionLogScreen extends StatelessWidget {
  const DetectionLogScreen({super.key, required this.log});

  final DetectionLog log;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = _LogText(l, Localizations.localeOf(context).toString());
    return Scaffold(
      appBar: AppBar(
        title: Text(l.detectionLogTitle),
        actions: [
          IconButton(
            tooltip: l.logCopy,
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text.all(log)));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l.logCopied)));
              }
            },
          ),
          IconButton(
            tooltip: l.logClear,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmClear(context, l),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: log,
        builder: (context, _) {
          final entries = log.entries.reversed.toList();
          if (entries.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l.detectionLogEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          // SelectionArea: the text can be selected and copied (web too).
          return SelectionArea(
            child: ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final e = entries[i];
                final details = text.details(e);
                return ListTile(
                  leading: Icon(_icon(e.kind), color: _color(e.kind)),
                  title: Text(text.title(e)),
                  subtitle: Text(
                    [text.when(e.time), ?details].join('\n'),
                  ),
                  isThreeLine: details != null,
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, AppLocalizations l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.logClearQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.clear),
          ),
        ],
      ),
    );
    if (ok == true) log.clear();
  }

  static IconData _icon(LogKind kind) => switch (kind) {
        LogKind.watchStarted => Icons.play_circle_outline,
        LogKind.watchStopped => Icons.stop_circle_outlined,
        LogKind.visit => Icons.pets,
        LogKind.shock => Icons.car_crash_outlined,
        LogKind.wind => Icons.air,
        LogKind.nearMiss => Icons.blur_on,
        LogKind.lighting => Icons.wb_sunny_outlined,
        LogKind.phoneFull => Icons.sd_card_alert_outlined,
      };

  static Color? _color(LogKind kind) => switch (kind) {
        LogKind.visit || LogKind.shock => const Color(0xFFE5383B),
        LogKind.phoneFull => Colors.orange,
        _ => null,
      };
}

/// The texts of the log, shared by the screen and the copied text.
class _LogText {
  _LogText(this.l, this.locale);

  final AppLocalizations l;
  final String locale;

  String when(DateTime t) =>
      '${DateFormat.MMMd(locale).format(t)} ${formatTimeOfDaySeconds(t)}';

  String title(LogEntry e) => switch (e.kind) {
        LogKind.watchStarted => l.logWatchStarted,
        LogKind.watchStopped => l.logWatchStopped,
        LogKind.visit => l.logVisit(formatClock(e.duration ?? Duration.zero)),
        LogKind.shock => l.logShock,
        LogKind.wind => l.logWind(e.count),
        LogKind.nearMiss => l.logNearMiss(e.count),
        LogKind.lighting => l.logLighting(e.count),
        LogKind.phoneFull => l.logPhoneFull,
      };

  /// The numbers of the line, or null.
  String? details(LogEntry e) {
    if (e.kind == LogKind.watchStarted) {
      final s = e.sensitivity;
      return l.logSettings(
        switch (s) {
          Sensitivity.low => l.sensitivityLow,
          Sensitivity.high => l.sensitivityHigh,
          _ => l.sensitivityMedium,
        },
        e.ignoreWind == false ? l.logOff : l.logOn,
        e.zone == true ? l.zonePart : l.zoneWhole,
      );
    }
    final level = e.level;
    final threshold = e.threshold;
    if (level == null || threshold == null) return null;
    String fmt(double v) => e.kind == LogKind.shock ? _g(v) : _percent(v);
    final raw = e.raw;
    return raw == null
        ? l.logPeak(fmt(level), fmt(threshold))
        : l.logPeakRaw(fmt(level), fmt(raw), fmt(threshold));
  }

  /// 0.0123 -> "1.2 %" ("1,2 %" in French).
  String _percent(double share) =>
      '${NumberFormat('0.0#', locale).format(share * 100)} %';

  String _g(double g) => '${NumberFormat('0.0', locale).format(g)} g';

  /// The whole log as text, oldest first.
  String all(DetectionLog log) => [
        l.detectionLogTitle,
        for (final e in log.entries)
          [
            '${when(e.time)}  ${title(e)}',
            ?details(e),
          ].join('\n    '),
      ].join('\n');
}

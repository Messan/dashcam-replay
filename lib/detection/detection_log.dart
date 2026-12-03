import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../recording/native_capture.dart';
import '../settings/app_settings.dart';

/// What a detection log line is about.
enum LogKind {
  /// "Start watching" countdown over: detection begins.
  watchStarted,

  /// "Stop watching" (or Watch mode / recording stopped).
  watchStopped,

  /// Something moved: a clip was saved.
  visit,

  /// A shock (car): a clip was saved.
  shock,

  /// Movement the wind filter ignored (flickering or scattered).
  wind,

  /// Movement seen, but too small or too short to count.
  nearMiss,

  /// Most of the image changed at once (cloud, light): ignored.
  lighting,

  /// A detection not saved because the phone is almost full.
  phoneFull,
}

/// One line of the detection log.
class LogEntry {
  const LogEntry({
    required this.time,
    required this.kind,
    this.level,
    this.raw,
    this.threshold,
    this.duration,
    this.count = 1,
    this.sensitivity,
    this.ignoreWind,
    this.zone,
  });

  final DateTime time;
  final LogKind kind;

  /// Highest level seen (share of the watched area, or g for a shock).
  final double? level;

  /// Highest level without the wind filter (Watch mode).
  final double? raw;

  /// The level that counts as a detection.
  final double? threshold;

  /// Visit: how long it moved (first to last motion).
  final Duration? duration;

  /// Wind / near miss / lighting: how many analyses in this minute.
  final int count;

  /// Watch started: the settings in use.
  final Sensitivity? sensitivity;
  final bool? ignoreWind;
  final bool? zone;

  Map<String, Object?> toJson() => {
        't': time.millisecondsSinceEpoch,
        'k': kind.name,
        if (level != null) 'l': level,
        if (raw != null) 'r': raw,
        if (threshold != null) 'th': threshold,
        if (duration != null) 'd': duration!.inMilliseconds,
        if (count != 1) 'n': count,
        if (sensitivity != null) 's': sensitivity!.name,
        if (ignoreWind != null) 'w': ignoreWind,
        if (zone != null) 'z': zone,
      };

  static LogEntry? fromJson(Map<String, Object?> j) {
    final kind = LogKind.values.where((k) => k.name == j['k']).firstOrNull;
    final t = j['t'];
    if (kind == null || t is! int) return null;
    double? number(String key) => (j[key] as num?)?.toDouble();
    final d = j['d'] as int?;
    return LogEntry(
      time: DateTime.fromMillisecondsSinceEpoch(t),
      kind: kind,
      level: number('l'),
      raw: number('r'),
      threshold: number('th'),
      duration: d == null ? null : Duration(milliseconds: d),
      count: j['n'] as int? ?? 1,
      sensitivity:
          Sensitivity.values.where((s) => s.name == j['s']).firstOrNull,
      ignoreWind: j['w'] as bool?,
      zone: j['z'] as bool?,
    );
  }
}

/// The detection log: what triggered each automatic clip, and what was
/// *ignored* (wind, small movements, light changes). It is there to tune
/// the settings with real numbers: "the tortoise peaked at 0.8 % with a
/// 1 % threshold" says exactly what to change (sensitivity High).
///
/// Ignored movements happen many times per minute, so they are grouped:
/// at most one line per kind and per minute ("Ignored as wind, 23×").
///
/// Like [EventRecorder], time is passed in explicitly so tests can replay
/// a whole afternoon in a few lines. Kept in shared_preferences (the last
/// [maxEntries] lines), so it survives restarts.
class DetectionLog extends ChangeNotifier {
  DetectionLog([this._prefs]);

  static const _key = 'detectionLog';

  /// Lines kept (the oldest are dropped).
  static const maxEntries = 300;

  /// Ignored movements are grouped over this period.
  static const groupPeriod = Duration(minutes: 1);

  /// "Near miss": a level at least this share of the threshold.
  static const nearMissShare = 0.5;

  final SharedPreferences? _prefs;
  final List<LogEntry> _entries = [];
  final Map<LogKind, _Group> _groups = {};
  _Visit? _visit;

  /// Loads the saved log (empty if storage is unavailable).
  static Future<DetectionLog> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final log = DetectionLog(prefs);
      for (final line in prefs.getStringList(_key) ?? const <String>[]) {
        try {
          final e = LogEntry.fromJson(
              Map<String, Object?>.from(jsonDecode(line) as Map));
          if (e != null) log._entries.add(e);
        } catch (_) {}
      }
      return log;
    } catch (_) {
      return DetectionLog();
    }
  }

  /// Oldest first.
  List<LogEntry> get entries => List.unmodifiable(_entries);

  void clear() {
    _entries.clear();
    _groups.clear();
    _save();
    notifyListeners();
  }

  /// Watching begins, with these settings.
  void watchStarted(DateTime at, AppSettings settings) => _add(LogEntry(
        time: at,
        kind: LogKind.watchStarted,
        sensitivity: settings.sensitivity,
        ignoreWind: settings.ignoreWind,
        zone: settings.zone != null,
      ));

  void watchStopped(DateTime at) {
    _flushGroups(at, force: true);
    _add(LogEntry(time: at, kind: LogKind.watchStopped));
  }

  /// A motion analysis while watching. [visit]: a visit is being recorded
  /// (its peak is followed; nothing counts as "ignored" meanwhile).
  void sample(DateTime at, MotionSample s, {required bool visit}) {
    if (visit) {
      final v = _visit;
      if (v != null) {
        if (s.level > v.peak) v.peak = s.level;
        if (s.raw > v.peakRaw) v.peakRaw = s.raw;
        if (s.detected) v.lastMotion = at;
      }
      return;
    }
    if (s.lighting) {
      _group(at, LogKind.lighting, s);
    } else if (!s.detected && s.raw >= s.threshold && s.level < s.threshold) {
      _group(at, LogKind.wind, s);
    } else if (!s.detected && s.level >= s.threshold * nearMissShare) {
      _group(at, LogKind.nearMiss, s);
    }
  }

  /// A visit (or shock) starts: an automatic clip is being recorded.
  /// [level]: the level that triggered it (share, or g for a shock).
  void eventStarted(
    DateTime at, {
    required bool shock,
    required double level,
    double? raw,
    required double threshold,
  }) {
    _visit = _Visit(
      start: at,
      shock: shock,
      peak: level,
      peakRaw: raw ?? level,
      threshold: threshold,
    );
  }

  /// A stronger shock during the current shock event.
  void shockLevel(double g) {
    final v = _visit;
    if (v != null && g > v.peak) v.peak = g;
  }

  /// The visit (or shock) clip is saved.
  void eventEnded(DateTime at) {
    final v = _visit;
    if (v == null) return;
    _visit = null;
    _add(LogEntry(
      time: v.start,
      kind: v.shock ? LogKind.shock : LogKind.visit,
      level: v.peak,
      raw: v.shock || v.peakRaw <= v.peak ? null : v.peakRaw,
      threshold: v.threshold,
      duration: v.shock ? null : v.lastMotion.difference(v.start),
    ));
  }

  /// A detection was not saved: the phone is almost full.
  void phoneFull(DateTime at) =>
      _add(LogEntry(time: at, kind: LogKind.phoneFull));

  /// Writes the groups of ignored movements whose minute is over.
  void tick(DateTime now) => _flushGroups(now);

  void _group(DateTime at, LogKind kind, MotionSample s) {
    final g = _groups.putIfAbsent(
        kind, () => _Group(start: at, threshold: s.threshold));
    g.count++;
    if (s.level > g.peak) g.peak = s.level;
    if (s.raw > g.peakRaw) g.peakRaw = s.raw;
  }

  void _flushGroups(DateTime now, {bool force = false}) {
    final done = _groups.entries
        .where((e) => force || now.difference(e.value.start) >= groupPeriod)
        .toList();
    for (final e in done) {
      _groups.remove(e.key);
      final g = e.value;
      _add(LogEntry(
        time: g.start,
        kind: e.key,
        level: g.peak,
        raw: g.peakRaw > g.peak ? g.peakRaw : null,
        threshold: g.threshold,
        count: g.count,
      ));
    }
  }

  void _add(LogEntry e) {
    // Grouped lines are written a minute late: keep the list in time order.
    var i = _entries.length;
    while (i > 0 && _entries[i - 1].time.isAfter(e.time)) {
      i--;
    }
    _entries.insert(i, e);
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
    _save();
    notifyListeners();
  }

  void _save() {
    _prefs
        ?.setStringList(
            _key, [for (final e in _entries) jsonEncode(e.toJson())])
        .catchError((_) => false);
  }
}

class _Group {
  _Group({required this.start, required this.threshold});

  final DateTime start;
  final double threshold;
  int count = 0;
  double peak = 0;
  double peakRaw = 0;
}

class _Visit {
  _Visit({
    required this.start,
    required this.shock,
    required this.peak,
    required this.peakRaw,
    required this.threshold,
  }) : lastMotion = start;

  final DateTime start;
  final bool shock;
  final double threshold;
  double peak;
  double peakRaw;
  DateTime lastMotion;
}

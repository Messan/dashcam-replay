import 'package:dashcam_replay/detection/detection_log.dart';
import 'package:dashcam_replay/recording/native_capture.dart';
import 'package:dashcam_replay/settings/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final t0 = DateTime(2026, 12, 4, 14);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));
  MotionSample sample(double level,
          {double? raw, bool detected = false, bool lighting = false}) =>
      MotionSample(
        level: level,
        raw: raw,
        threshold: 0.01,
        detected: detected,
        lighting: lighting,
      );

  test('a visit is logged with its peak and how long it moved', () {
    final log = DetectionLog();
    log.eventStarted(at(0), shock: false, level: 0.02, threshold: 0.01);
    log.sample(at(10), sample(0.05, raw: 0.07, detected: true), visit: true);
    log.sample(at(40), sample(0.015, detected: true), visit: true);
    log.sample(at(60), sample(0.002), visit: true); // still, then gone
    log.eventEnded(at(160));

    final e = log.entries.single;
    expect(e.kind, LogKind.visit);
    expect(e.time, at(0));
    expect(e.level, 0.05);
    expect(e.raw, 0.07);
    expect(e.duration, const Duration(seconds: 40));
  });

  test('ignored movements are grouped per minute', () {
    final log = DetectionLog();
    for (var s = 0; s < 30; s++) {
      // Wind: lots of change, but the filter keeps it under the threshold.
      log.sample(at(s), sample(0.003, raw: 0.04), visit: false);
    }
    log.sample(at(5), sample(0.006), visit: false); // near miss
    log.sample(at(6), sample(0.001), visit: false); // nothing
    log.sample(at(7), sample(0.6, lighting: true), visit: false);
    log.tick(at(59));
    expect(log.entries, isEmpty);

    log.tick(at(68));
    final kinds = {for (final e in log.entries) e.kind: e};
    expect(kinds.keys,
        unorderedEquals([LogKind.wind, LogKind.nearMiss, LogKind.lighting]));
    expect(kinds[LogKind.wind]!.count, 30);
    expect(kinds[LogKind.wind]!.raw, 0.04);
    expect(kinds[LogKind.nearMiss]!.count, 1);
  });

  test('nothing counts as ignored during a visit', () {
    final log = DetectionLog();
    log.eventStarted(at(0), shock: false, level: 0.02, threshold: 0.01);
    log.sample(at(1), sample(0.003, raw: 0.04), visit: true);
    log.watchStopped(at(2));
    expect(log.entries.map((e) => e.kind), [LogKind.watchStopped]);
  });

  test('lines stay in time order, and the log is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final log = await DetectionLog.load();
    final settings = await AppSettings.load();
    log.watchStarted(at(0), settings);
    log.sample(at(10), sample(0.006), visit: false);
    log.phoneFull(at(20));
    log.tick(at(75)); // the near-miss group (from 0:10) is written late
    expect(log.entries.map((e) => e.kind),
        [LogKind.watchStarted, LogKind.nearMiss, LogKind.phoneFull]);

    final again = await DetectionLog.load();
    expect(again.entries.map((e) => e.kind), log.entries.map((e) => e.kind));
    expect(again.entries.first.ignoreWind, true);
    expect(again.entries.first.sensitivity, Sensitivity.medium);
  });

  test('keeps only the latest lines', () {
    final log = DetectionLog();
    for (var i = 0; i < DetectionLog.maxEntries + 5; i++) {
      log.phoneFull(at(i));
    }
    expect(log.entries.length, DetectionLog.maxEntries);
    expect(log.entries.first.time, at(5));
  });
}

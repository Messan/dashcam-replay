// Unit tests for the settings: the car and Watch mode profiles.
// Run with: flutter test

import 'package:dashcam_replay/settings/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Watch mode defaults suit slow animals', () async {
    final s = await AppSettings.load();
    expect(s.before, const Duration(seconds: 30));
    expect(s.after, const Duration(minutes: 2));
    expect(s.maxClipLength, const Duration(minutes: 10));
  });

  test('car and Watch mode each keep their own buffer length', () async {
    final s = await AppSettings.load();
    expect(s.bufferLength, const Duration(minutes: 2)); // car
    await s.setDetection(DetectionMode.motion);
    expect(s.bufferLength, const Duration(minutes: 5)); // Watch mode
    await s.setBufferMinutes(30);
    await s.setDetection(DetectionMode.off);
    expect(s.bufferLength, const Duration(minutes: 2)); // car unchanged
    await s.setDetection(DetectionMode.motion);
    expect(s.bufferLength, const Duration(minutes: 30)); // remembered

    final reloaded = await AppSettings.load();
    expect(reloaded.bufferLength, const Duration(minutes: 30));
  });
}

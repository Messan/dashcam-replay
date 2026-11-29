// Generates the app icons from the O'Katana mark (lib/ui/widgets/okatana_mark.dart).
//
//   flutter test tool/generate_icons_test.dart
//
// It is written as a "test" only because `flutter test` gives us a Flutter
// engine able to draw to an image without a phone or browser. Re-run it
// after changing the mark; the PNGs are committed.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dashcam_replay/ui/widgets/okatana_mark.dart';
import 'package:dashcam_replay/ui/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _icon(String path, int px, {double markScale = 0.74}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final s = px.toDouble();

  // Black background with two layers of mountains, a nod to the salon's logo.
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, s, s), ui.Paint()..color = const ui.Color(0xFF0B0B0D));
  final far = ui.Path()
    ..moveTo(0, s * 0.70)
    ..lineTo(s * 0.22, s * 0.52)
    ..lineTo(s * 0.38, s * 0.62)
    ..lineTo(s * 0.62, s * 0.45)
    ..lineTo(s * 0.82, s * 0.60)
    ..lineTo(s, s * 0.50)
    ..lineTo(s, s)
    ..lineTo(0, s)
    ..close();
  canvas.drawPath(far, ui.Paint()..color = const ui.Color(0xFF1C1D21));
  final near = ui.Path()
    ..moveTo(0, s * 0.82)
    ..lineTo(s * 0.30, s * 0.68)
    ..lineTo(s * 0.55, s * 0.80)
    ..lineTo(s * 0.78, s * 0.70)
    ..lineTo(s, s * 0.78)
    ..lineTo(s, s)
    ..lineTo(0, s)
    ..close();
  canvas.drawPath(near, ui.Paint()..color = const ui.Color(0xFF141518));

  final m = s * markScale;
  canvas.save();
  canvas.translate((s - m) / 2, (s - m) / 2);
  OKatanaPainter(color: AppColors.brand).paint(canvas, ui.Size(m, m));
  canvas.restore();

  final image = await recorder.endRecording().toImage(px, px);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  test('generate icons', () async {
    // Web (PWA) icons. Maskable ones keep the mark inside the safe zone.
    await _icon('web/favicon.png', 32, markScale: 0.95);
    await _icon('web/icons/Icon-192.png', 192);
    await _icon('web/icons/Icon-512.png', 512);
    await _icon('web/icons/Icon-maskable-192.png', 192, markScale: 0.58);
    await _icon('web/icons/Icon-maskable-512.png', 512, markScale: 0.58);
    // Android launcher icons.
    const android = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in android.entries) {
      await _icon('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png', e.value);
    }
  });
}

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';

/// The O'Katana wink: a big "O" with two crossed katanas, in neon pink
/// (like the "Contours O Katana" neon sign in the salon).
///
/// FLUTTER CONCEPT: `CustomPaint` + `CustomPainter`
/// When no ready-made widget draws what you want, you get a blank canvas and
/// draw shapes yourself (lines, circles, paths), a bit like an HTML <canvas>.
/// `CustomPaint` is the widget; the `CustomPainter` holds the drawing code
/// in its `paint` method. Everything here is vector, so it is sharp at any
/// size (a 36px watermark or a 512px app icon).
class OKatanaMark extends StatelessWidget {
  const OKatanaMark({
    super.key,
    this.size = 40,
    this.color = AppColors.brand,
    this.glow = true,
  });

  final double size;
  final Color color;

  /// Soft neon halo behind the strokes.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: OKatanaPainter(color: color, glow: glow),
    );
  }
}

class OKatanaPainter extends CustomPainter {
  OKatanaPainter({required this.color, this.glow = true});

  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final bounds = Offset.zero & size;

    if (glow) {
      // Same drawing, blurred and semi-transparent: the neon halo.
      canvas.saveLayer(
        bounds.inflate(s * 0.2),
        Paint()
          ..imageFilter = ImageFilter.blur(sigmaX: s * 0.05, sigmaY: s * 0.05)
          ..color = const Color(0x99000000),
      );
      _drawMark(canvas, size, s);
      canvas.restore();
    }
    _drawMark(canvas, size, s);
  }

  /// Draws in a unit square centred on (0, 0): -0.5 … 0.5 on both axes.
  void _drawMark(Canvas canvas, Size size, double s) {
    // A layer of its own, so `BlendMode.clear` below only erases our own
    // strokes (cutting a thin gap where shapes cross), not what is behind.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(s);

    final fill = Paint()..color = color;
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.06;

    // The "O": a tall oval, like the condensed O of the salon's logo.
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 0.30, height: 0.46),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.065,
    );

    // Two katanas crossing in an X, blades up, each one cut out of what is
    // under it before being drawn.
    for (final angle in [-35.0, 35.0]) {
      canvas.save();
      canvas.rotate(angle * math.pi / 180);
      if (angle > 0) canvas.scale(-1, 1); // mirror so both curve outwards
      final sword = _katana();
      canvas.drawPath(sword, cut);
      canvas.drawPath(sword, fill);
      canvas.restore();
    }
    canvas.restore();
  }

  /// One katana along the vertical axis, tip up: a slightly curved blade
  /// (the "sori"), a guard (tsuba) and a handle (tsuka).
  Path _katana() {
    const w = 0.06; // blade width
    const c = 0.05; // curvature towards the tip
    final blade = Path()
      ..moveTo(-w / 2, 0.23)
      ..quadraticBezierTo(-w / 2, -0.20, -w / 2 + c, -0.50) // back
      ..lineTo(w / 2 + c * 0.55, -0.41) // angled tip
      ..quadraticBezierTo(w / 2, -0.18, w / 2, 0.23) // cutting edge
      ..close();
    final guard = Path()
      ..addOval(
        Rect.fromCenter(
          center: const Offset(0, 0.262),
          width: 0.17,
          height: 0.05,
        ),
      );
    final handle = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-0.033, 0.29, 0.033, 0.50),
          const Radius.circular(0.02),
        ),
      );
    return Path()
      ..addPath(blade, Offset.zero)
      ..addPath(guard, Offset.zero)
      ..addPath(handle, Offset.zero);
  }

  @override
  bool shouldRepaint(OKatanaPainter old) =>
      old.color != color || old.glow != glow;
}

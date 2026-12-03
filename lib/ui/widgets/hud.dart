import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';

// FLUTTER CONCEPT: `StatelessWidget`
// A widget that just draws itself from its inputs and never changes on its
// own. Its whole job is the `build` method, which returns other widgets.
// These small HUD (heads-up display) pieces are all stateless.

/// Rounded translucent label, e.g. "REC" or "Buffer 1:20 / 2:00".
class HudPill extends StatelessWidget {
  const HudPill({
    super.key,
    required this.child,
    this.color = AppColors.hudBackground,
    this.foreground = Colors.white,
  });

  final Widget child;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        child: child,
      ),
    );
  }
}

/// The red "recording" dot.
class RecDot extends StatelessWidget {
  const RecDot({super.key, this.size = 9});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.rec,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Round icon button (settings, clips) with an optional number badge.
class HudIconButton extends StatelessWidget {
  const HudIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.badge,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final int? badge;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: AppColors.hudBackground,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
    return Tooltip(
      message: tooltip ?? '',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          if (badge != null && badge! > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Big touch-friendly button. Pass `onPressed: null` to show it disabled.
class HudButton extends StatelessWidget {
  const HudButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Filled background color; when null, a translucent outlined style.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: color ?? AppColors.hudBackground,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: color == null
              ? const BorderSide(color: Colors.white38, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: Colors.white),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Zoom choices stacked in a pill (0.5x, 1x, 2x), the current one
/// highlighted, like a phone camera app.
class ZoomButtons extends StatelessWidget {
  const ZoomButtons({
    super.key,
    required this.levels,
    required this.current,
    required this.onSelected,
  });

  final List<double> levels;
  final double current;
  final ValueChanged<double> onSelected;

  static String label(double level) =>
      '${level == level.roundToDouble() ? level.toInt() : level}×';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.hudBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // Largest zoom on top.
        children: [
          for (final level in levels.reversed)
            GestureDetector(
              onTap: () => onSelected(level),
              child: Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.symmetric(vertical: 1),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: level == current ? Colors.white : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  label(level),
                  style: TextStyle(
                    color: level == current ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Watch mode: how much of the image changes right now. The tick marks the
/// detection threshold; past it, the bar turns red.
class MotionMeter extends StatelessWidget {
  const MotionMeter({
    super.key,
    required this.level,
    required this.threshold,
    double? raw,
  }) : raw = raw ?? level;

  /// Share of the watched area that changed (0..1).
  final double level;

  /// Same without the wind filter: drawn as a faint bar behind, so the
  /// user sees what the filter ignores.
  final double raw;

  /// The level that counts as motion.
  final double threshold;

  @override
  Widget build(BuildContext context) {
    // The threshold sits at a third of the bar, so small changes show.
    final scale = threshold * 3;
    double part(double v) => scale <= 0 ? 0.0 : (v / scale).clamp(0.0, 1.0);
    final fill = part(level);
    final over = level >= threshold;
    return SizedBox(
      width: 48,
      height: 8,
      child: CustomPaint(
        painter: _MeterPainter(fill: fill, rawFill: part(raw), over: over),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  _MeterPainter({
    required this.fill,
    required this.rawFill,
    required this.over,
  });

  final double fill;
  final double rawFill;
  final bool over;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = Colors.white24,
    );
    if (rawFill > fill) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width * rawFill, size.height), r),
        Paint()..color = Colors.white38,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * fill, size.height), r),
      Paint()..color = over ? const Color(0xFFE5383B) : const Color(0xFF2BB673),
    );
    final x = size.width / 3;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.fill != fill || old.rawFill != rawFill || old.over != over;
}

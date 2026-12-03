import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../recording/native_capture.dart';
import '../recording/segment_recorder.dart';
import '../settings/app_settings.dart';
import 'app_colors.dart';
import 'widgets/cover.dart';

/// Watch mode: draw the area to watch on the live image.
///
/// The whole camera image is shown (not cropped like the live screen), so
/// the rectangle drawn matches what the detector sees. The zone is saved as
/// fractions of the image (0..1), so it doesn't depend on the screen size.
///
/// FLUTTER CONCEPT: GestureDetector "pan"
/// A pan is a finger dragging. `onPanStart` gives where it touched down,
/// `onPanUpdate` each move: here, the two corners of the rectangle.
class ZoneScreen extends StatefulWidget {
  const ZoneScreen({super.key, required this.settings, required this.recorder});

  final AppSettings settings;
  final SegmentRecorder recorder;

  @override
  State<ZoneScreen> createState() => _ZoneScreenState();
}

class _ZoneScreenState extends State<ZoneScreen> {
  /// left, top, right, bottom (0..1), or null = whole image.
  late List<double>? _zone = widget.settings.zone;
  Offset? _start;

  void _drag(Offset a, Offset b) {
    double clamp(double v) => v.clamp(0.0, 1.0);
    setState(() {
      _zone = [
        clamp(a.dx < b.dx ? a.dx : b.dx),
        clamp(a.dy < b.dy ? a.dy : b.dy),
        clamp(a.dx < b.dx ? b.dx : a.dx),
        clamp(a.dy < b.dy ? b.dy : a.dy),
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final zone = _zone;
    // Too small to be useful (a tap): treat as "whole image".
    final valid = zone != null &&
        zone[2] - zone[0] > 0.05 &&
        zone[3] - zone[1] > 0.05;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(l.zoneEditTitle)),
      body: ListenableBuilder(
        listenable: widget.recorder,
        builder: (context, _) {
          final preview = widget.recorder.nativePreview;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  preview == null ? l.zoneNeedsCamera : l.zoneEditHint,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              Expanded(
                child: preview == null
                    ? const SizedBox()
                    : Center(child: _editor(preview, zone)),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        widget.settings.setZone(null);
                        Navigator.pop(context);
                      },
                      child: Text(l.zoneWhole),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        widget.settings.setZone(valid ? zone : null);
                        Navigator.pop(context);
                      },
                      child: Text(l.save),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _editor(NativePreview preview, List<double>? zone) {
    final (image, ratio) =
        uprightNativePreview(preview, widget.recorder.displayRotation);
    return AspectRatio(
      aspectRatio: ratio,
      child: LayoutBuilder(
        builder: (context, box) {
          Offset rel(Offset p) =>
              Offset(p.dx / box.maxWidth, p.dy / box.maxHeight);
          return GestureDetector(
            onPanStart: (d) => _start = rel(d.localPosition),
            onPanUpdate: (d) {
              final start = _start;
              if (start != null) _drag(start, rel(d.localPosition));
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                image,
                CustomPaint(painter: _ZonePainter(zone)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Darkens what is outside the zone and outlines it.
class _ZonePainter extends CustomPainter {
  _ZonePainter(this.zone);

  final List<double>? zone;

  @override
  void paint(Canvas canvas, Size size) {
    final z = zone;
    if (z == null) return;
    final rect = Rect.fromLTRB(
      z[0] * size.width,
      z[1] * size.height,
      z[2] * size.width,
      z[3] * size.height,
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside, Paint()..color = Colors.black54);
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.live,
    );
  }

  @override
  bool shouldRepaint(_ZonePainter old) => old.zone != zone;
}

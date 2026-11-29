import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../format.dart';

/// Horizontal bar covering the whole buffer, from the oldest footage (left)
/// to LIVE (right). Tap anywhere to jump there.
class ReplayTimeline extends StatelessWidget {
  const ReplayTimeline({
    super.key,
    required this.oldest,
    required this.now,
    required this.playhead,
    required this.onSeek,
  });

  final DateTime oldest;
  final DateTime now;
  final DateTime playhead;
  final ValueChanged<DateTime> onSeek;

  @override
  Widget build(BuildContext context) {
    final spanMs = now.difference(oldest).inMilliseconds;
    final fraction = spanMs <= 0
        ? 1.0
        : (playhead.difference(oldest).inMilliseconds / spanMs).clamp(0.0, 1.0);

    // FLUTTER CONCEPT: LayoutBuilder
    // Gives us the actual width available, so we can turn a tap position
    // (in pixels) into a time on the timeline.
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      void seekAt(double dx) {
        final f = (dx / width).clamp(0.0, 1.0);
        onSeek(oldest.add(Duration(milliseconds: (spanMs * f).round())));
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => seekAt(d.localPosition.dx),
        child: SizedBox(
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Track
              Positioned(
                left: 0,
                right: 0,
                top: 12,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              // Played part
              Positioned(
                left: 0,
                top: 12,
                width: width * fraction,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.replay,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              // Playhead
              Positioned(
                left: width * fraction - 9,
                top: 6,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.replay.withValues(alpha: 0.6),
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
              // Labels
              Positioned(
                left: 0,
                right: 0,
                top: 26,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final f in [1.0, 0.75, 0.5, 0.25])
                      _label('−${formatClock(Duration(milliseconds: (spanMs * f).round()))}'),
                    _label('LIVE', color: AppColors.live),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _label(String text, {Color color = Colors.white70}) => Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      );
}

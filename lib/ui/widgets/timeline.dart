import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../format.dart';

/// Horizontal bar from [start] (left) to [end] (right). Tap to jump.
///
/// Live mode labels: −2:00 … LIVE. Clip mode labels: 0:00 … 0:30.
class ReplayTimeline extends StatelessWidget {
  const ReplayTimeline({
    super.key,
    required this.start,
    required this.end,
    required this.playhead,
    required this.onSeek,
    this.live = true,
  });

  final DateTime start;
  final DateTime end;
  final DateTime playhead;
  final ValueChanged<DateTime> onSeek;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final spanMs = end.difference(start).inMilliseconds;
    final fraction = spanMs <= 0
        ? 1.0
        : (playhead.difference(start).inMilliseconds / spanMs).clamp(0.0, 1.0);

    String at(double f) =>
        formatClock(Duration(milliseconds: (spanMs * f).round()));

    // FLUTTER CONCEPT: LayoutBuilder
    // Gives us the actual width available, so we can turn a tap position
    // (in pixels) into a time on the timeline.
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      void seekAt(double dx) {
        final f = (dx / width).clamp(0.0, 1.0);
        onSeek(start.add(Duration(milliseconds: (spanMs * f).round())));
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
                    color: live ? AppColors.replay : AppColors.accent,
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
                        color: (live ? AppColors.replay : AppColors.accent)
                            .withValues(alpha: 0.6),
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
                  children: live
                      ? [
                          for (final f in [1.0, 0.75, 0.5, 0.25])
                            _label('−${at(f)}'),
                          _label('LIVE', color: AppColors.live),
                        ]
                      : [
                          for (final f in [0.0, 0.25, 0.5, 0.75, 1.0])
                            _label(at(f)),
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
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      );
}

import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../format.dart';

/// Horizontal bar from [start] (left) to [end] (right). Tap to jump, or
/// drag the playhead and let go to jump there.
///
/// Live mode labels: −2:00 … LIVE. Clip mode labels: 0:00 … 0:30.
class ReplayTimeline extends StatefulWidget {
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
  State<ReplayTimeline> createState() => _ReplayTimelineState();
}

class _ReplayTimelineState extends State<ReplayTimeline> {
  /// While dragging: where the finger is (0..1). The video only jumps when
  /// the finger is lifted (loading a video at every move would be slow).
  double? _dragFraction;

  int get _spanMs => widget.end.difference(widget.start).inMilliseconds;

  DateTime _timeAt(double f) =>
      widget.start.add(Duration(milliseconds: (_spanMs * f).round()));

  @override
  Widget build(BuildContext context) {
    final spanMs = _spanMs;
    final live = widget.live;
    final playFraction = spanMs <= 0
        ? 1.0
        : (widget.playhead.difference(widget.start).inMilliseconds / spanMs)
              .clamp(0.0, 1.0);
    final fraction = _dragFraction ?? playFraction;

    String at(double f) =>
        formatClock(Duration(milliseconds: (spanMs * f).round()));

    // FLUTTER CONCEPT: LayoutBuilder
    // Gives us the actual width available, so we can turn a tap position
    // (in pixels) into a time on the timeline.
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        double fractionAt(double dx) => (dx / width).clamp(0.0, 1.0);

        // FLUTTER CONCEPT: GestureDetector
        // Reports taps and drags on its child. A horizontal drag gives a
        // start, many updates (finger position) and an end.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) =>
              widget.onSeek(_timeAt(fractionAt(d.localPosition.dx))),
          onHorizontalDragStart: (d) =>
              setState(() => _dragFraction = fractionAt(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) =>
              setState(() => _dragFraction = fractionAt(d.localPosition.dx)),
          onHorizontalDragEnd: (_) {
            final f = _dragFraction;
            setState(() => _dragFraction = null);
            if (f != null) widget.onSeek(_timeAt(f));
          },
          onHorizontalDragCancel: () => setState(() => _dragFraction = null),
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
                // Playhead (bigger while dragged)
                Positioned(
                  left: width * fraction - (_dragFraction == null ? 9 : 12),
                  top: _dragFraction == null ? 6 : 3,
                  child: Container(
                    width: _dragFraction == null ? 18 : 24,
                    height: _dragFraction == null ? 18 : 24,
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
                // Time under the finger while dragging
                if (_dragFraction != null)
                  Positioned(
                    left: (width * fraction - 30).clamp(0.0, width - 60),
                    top: -26,
                    width: 60,
                    child: Center(
                      child: _label(
                        live ? '−${at(1 - fraction)}' : at(fraction),
                        color: Colors.white,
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
      },
    );
  }

  Widget _label(String text, {Color color = Colors.white70}) => Text(
    text,
    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
  );
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../clips/clip.dart';
import '../l10n/app_localizations.dart';
import '../recording/segment_timeline.dart';
import '../replay/replay_controller.dart';
import 'app_colors.dart';
import 'format.dart';
import 'widgets/cover.dart';
import 'widgets/hud.dart';
import 'widgets/timeline.dart';

/// Plays video from [timeline], starting at [target].
///
/// Two uses:
/// * live replay (`clip == null`): timeline = the ring buffer, amber frame,
///   "REPLAY · −0:30", LIVE button. Recording continues underneath.
/// * saved clip (`clip != null`): blue frame, "CLIP · 0:12 / 0:30", Close.
class ReplayScreen extends StatefulWidget {
  const ReplayScreen({
    super.key,
    required this.timeline,
    required this.target,
    this.clip,
  });

  final SegmentTimeline timeline;
  final DateTime target;
  final Clip? clip;

  bool get isClip => clip != null;

  @override
  State<ReplayScreen> createState() => _ReplayScreenState();
}

class _ReplayScreenState extends State<ReplayScreen> {
  late final ReplayController _replay;
  Timer? _clock;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _replay = ReplayController(widget.timeline, endAt: widget.clip?.to);
    _replay.addListener(_onReplayChanged);
    _replay.begin(widget.target);
    // Keep "−0:31" and the timeline moving even while the video is paused.
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  /// Live replay caught up with the present: go back to live.
  /// (A clip instead stays paused on its last frame, with a Replay button.)
  void _onReplayChanged() {
    if (_replay.reachedEnd && !widget.isClip) _close();
  }

  void _close() {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _replay.removeListener(_onReplayChanged);
    _replay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frameColor = widget.isClip ? AppColors.accent : AppColors.replay;

    return ListenableBuilder(
      listenable: _replay,
      builder: (context, _) {
        final l = AppLocalizations.of(context);
        final now = DateTime.now();
        final video = _replay.video;
        final playhead = _replay.playheadTime;
        final clip = widget.clip;
        final start = clip?.from ?? widget.timeline.oldestStart;
        final end = clip?.to ?? now;

        final String badge;
        if (playhead == null) {
          badge = widget.isClip ? 'CLIP' : 'REPLAY';
        } else if (clip != null) {
          var pos = playhead.difference(clip.from);
          if (pos.isNegative) pos = Duration.zero;
          if (pos > clip.duration) pos = clip.duration;
          badge = 'CLIP · ${formatClock(pos)} / ${formatClock(clip.duration)}';
        } else {
          badge = 'REPLAY · −${formatClock(now.difference(playhead))}';
        }

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              // Video, filling the screen
              Positioned.fill(
                child: video != null && video.value.isInitialized
                    ? CoverVideo(controller: video)
                    : Center(
                        child: _replay.error != null
                            // Selectable, so testers can copy the detail.
                            ? SelectionArea(
                                child: Text(
                                  // Translated title + technical detail.
                                  '${l.cannotPlay}\n${_replay.error!}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              )
                            : CircularProgressIndicator(color: frameColor),
                      ),
              ),
              // Colored frame: "you are NOT looking at live video"
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: frameColor, width: 4),
                    ),
                  ),
                ),
              ),
              // Top row
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: SafeArea(
                  child: Row(
                    children: [
                      if (!widget.isClip)
                        HudPill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const RecDot(size: 7),
                              const SizedBox(width: 6),
                              Text(l.recContinues),
                            ],
                          ),
                        ),
                      const Spacer(),
                      HudPill(
                        color: frameColor,
                        foreground: widget.isClip
                            ? Colors.white
                            : const Color(0xFF1B1D22),
                        child: Text(
                          '${_replay.paused ? '⏸' : (widget.isClip ? '▶' : '⏪')} $badge',
                        ),
                      ),
                      const Spacer(),
                      HudPill(
                        child: Text(
                          playhead == null
                              ? '--:--:--'
                              : formatTimeOfDaySeconds(playhead),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Timeline + controls
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (start != null && playhead != null)
                        ReplayTimeline(
                          start: start,
                          end: end,
                          playhead: playhead,
                          live: !widget.isClip,
                          onSeek: _replay.jumpTo,
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              HudButton(
                                icon: Icons.replay_5,
                                label: '5s',
                                onPressed: () =>
                                    _replay.skip(const Duration(seconds: -5)),
                              ),
                              HudButton(
                                icon: _replay.reachedEnd
                                    ? Icons.replay
                                    : _replay.paused
                                    ? Icons.play_arrow
                                    : Icons.pause,
                                label: _replay.reachedEnd
                                    ? l.replayAgain
                                    : _replay.paused
                                    ? l.play
                                    : l.pause,
                                onPressed: _replay.togglePause,
                              ),
                              HudButton(
                                icon: Icons.forward_5,
                                label: '5s',
                                onPressed: () =>
                                    _replay.skip(const Duration(seconds: 5)),
                              ),
                              HudButton(
                                icon: Icons.speed,
                                label: '${_formatSpeed(_replay.speed)}×',
                                onPressed: _replay.cycleSpeed,
                              ),
                            ],
                          ),
                          widget.isClip
                              ? HudButton(
                                  icon: Icons.close,
                                  label: l.close,
                                  onPressed: _close,
                                )
                              : HudButton(
                                  icon: Icons.circle,
                                  label: l.live,
                                  color: AppColors.live,
                                  onPressed: _close,
                                ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatSpeed(double s) =>
      s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString();
}

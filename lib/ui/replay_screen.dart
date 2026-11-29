import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../recording/ring_buffer.dart';
import '../replay/replay_controller.dart';
import 'app_colors.dart';
import 'format.dart';
import 'widgets/hud.dart';
import 'widgets/timeline.dart';

/// Screen 2 of the mockup: plays back the buffer from [target].
///
/// Recording continues in the background (the live screen and recorder are
/// still alive underneath this screen in the Navigator stack).
class ReplayScreen extends StatefulWidget {
  const ReplayScreen({super.key, required this.buffer, required this.target});

  final RingBuffer buffer;
  final DateTime target;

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
    _replay = ReplayController(widget.buffer);
    _replay.addListener(_onReplayChanged);
    _replay.begin(widget.target);
    // Keep "−0:31" and the timeline moving even while the video is paused.
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  /// When replay catches up with the present, return to live automatically.
  void _onReplayChanged() {
    if (_replay.reachedLive) _goLive();
  }

  void _goLive() {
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
    return ListenableBuilder(
      listenable: _replay,
      builder: (context, _) {
        final now = DateTime.now();
        final video = _replay.video;
        final playhead = _replay.playheadTime;
        final oldest = widget.buffer.oldestStart;
        final behind = playhead == null ? null : now.difference(playhead);

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              // Video
              Positioned.fill(
                child: Center(
                  child: video != null && video.value.isInitialized
                      ? AspectRatio(
                          aspectRatio: video.value.aspectRatio,
                          child: VideoPlayer(video),
                        )
                      : _replay.error != null
                          ? Text(
                              _replay.error!,
                              style: const TextStyle(color: Colors.white70),
                            )
                          : const CircularProgressIndicator(
                              color: AppColors.replay,
                            ),
                ),
              ),
              // Amber frame: "you are NOT looking at live video"
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.replay, width: 4),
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
                      const HudPill(
                        child: Row(children: [
                          RecDot(size: 7),
                          SizedBox(width: 6),
                          Text('REC continues'),
                        ]),
                      ),
                      const Spacer(),
                      HudPill(
                        color: AppColors.replay,
                        foreground: const Color(0xFF1B1D22),
                        child: Text(
                          '${_replay.paused ? '⏸' : '⏪'} REPLAY · '
                          '${behind == null ? '…' : '−${formatClock(behind)}'}',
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
                      if (oldest != null && playhead != null)
                        ReplayTimeline(
                          oldest: oldest,
                          now: now,
                          playhead: playhead,
                          onSeek: _replay.jumpTo,
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(spacing: 8, children: [
                            HudButton(
                              icon: Icons.replay_5,
                              label: '5s',
                              onPressed: () =>
                                  _replay.skip(const Duration(seconds: -5)),
                            ),
                            HudButton(
                              icon: _replay.paused
                                  ? Icons.play_arrow
                                  : Icons.pause,
                              label: _replay.paused ? 'Play' : 'Pause',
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
                          ]),
                          HudButton(
                            icon: Icons.circle,
                            label: 'LIVE',
                            color: AppColors.live,
                            onPressed: _goLive,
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

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../recording/ring_buffer.dart';
import '../recording/segment_recorder.dart';
import 'app_colors.dart';
import 'format.dart';
import 'replay_screen.dart';
import 'widgets/hud.dart';

/// Screen 1 of the mockup: camera preview + rewind buttons.
///
/// FLUTTER CONCEPT: `StatefulWidget`
/// Unlike a StatelessWidget, this one owns a `State` object that survives
/// redraws. We need it to start the camera once (`initState`), run a
/// 1-second clock, and clean up when the screen goes away (`dispose`).
class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key, required this.recorder, required this.buffer});

  final SegmentRecorder recorder;
  final RingBuffer buffer;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    widget.recorder.start();
    // Redraw every second so the clock and buffer counter tick.
    // `setState` tells Flutter "my data changed, call build() again".
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _openReplay(Duration back) {
    // FLUTTER CONCEPT: Navigator
    // Screens are stacked like cards. `push` puts the replay screen on top;
    // the replay screen calls `pop` to come back here. This screen (and the
    // recorder) keep running underneath, so recording never stops.
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ReplayScreen(
        buffer: widget.buffer,
        target: DateTime.now().subtract(back),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    // ListenableBuilder rebuilds its `builder` whenever the recorder or
    // the buffer calls notifyListeners().
    return ListenableBuilder(
      listenable: Listenable.merge([widget.recorder, widget.buffer]),
      builder: (context, _) {
        final now = DateTime.now();
        var available = widget.buffer.available(now);
        if (available > AppConfig.maxBuffer) available = AppConfig.maxBuffer;
        final fill =
            available.inMilliseconds / AppConfig.maxBuffer.inMilliseconds;
        final recording = widget.recorder.status == RecorderStatus.recording;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(child: _buildPreview()),
              // Top-left: REC + buffer
              Positioned(
                top: 12,
                left: 12,
                child: SafeArea(
                  child: Row(children: [
                    if (recording) ...[
                      const HudPill(
                        child: Row(children: [
                          RecDot(),
                          SizedBox(width: 6),
                          Text('REC'),
                        ]),
                      ),
                      const SizedBox(width: 8),
                    ],
                    HudPill(
                      child: Text(
                        'Buffer ${formatClock(available)} / '
                        '${formatClock(AppConfig.maxBuffer)}',
                      ),
                    ),
                  ]),
                ),
              ),
              // Top-right: clock
              Positioned(
                top: 12,
                right: 12,
                child: SafeArea(
                  child: HudPill(child: Text(formatTimeOfDay(now))),
                ),
              ),
              // Bottom-left: rewind buttons
              Positioned(
                left: 12,
                right: 12,
                bottom: 18,
                child: SafeArea(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final back in AppConfig.rewindOptions)
                        HudButton(
                          icon: Icons.replay,
                          label: formatRewind(back),
                          // Disabled until the buffer holds that much video.
                          onPressed: available >= back && !widget.buffer.isEmpty
                              ? () => _openReplay(back)
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
              // Bottom edge: buffer fill bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  value: fill.clamp(0.0, 1.0),
                  minHeight: 4,
                  color: AppColors.rec,
                  backgroundColor: Colors.white12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreview() {
    final recorder = widget.recorder;
    final controller = recorder.controller;

    if (recorder.status == RecorderStatus.recording &&
        controller != null &&
        controller.value.isInitialized) {
      return Center(child: CameraPreview(controller));
    }

    if (recorder.status == RecorderStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, color: Colors.white54, size: 48),
              const SizedBox(height: 12),
              Text(
                recorder.error ?? 'Camera error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: recorder.start,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 12),
          Text('Starting camera…', style: TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../clips/clip_store.dart';
import '../config.dart';
import '../detection/detection_controller.dart';
import '../l10n/app_localizations.dart';
import '../recording/ring_buffer.dart';
import '../recording/segment_recorder.dart';
import '../settings/app_settings.dart';
import 'app_colors.dart';
import 'clips_screen.dart';
import 'format.dart';
import 'replay_screen.dart';
import 'settings_screen.dart';
import 'widgets/cover.dart';
import 'widgets/hud.dart';
import 'widgets/okatana_mark.dart';

/// Screen 1 of the mockup: full-screen camera + time buttons.
///
/// FLUTTER CONCEPT: `StatefulWidget`
/// Unlike a StatelessWidget, this one owns a `State` object that survives
/// redraws. We need it to start the camera once (`initState`), run a
/// 1-second clock, and clean up when the screen goes away (`dispose`).
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.recorder,
    required this.buffer,
    required this.clips,
    required this.settings,
    required this.detection,
    this.nativeCrashed = false,
  });

  final DetectionController detection;

  /// iPhone: the new recorder crashed the app last time and was turned off
  /// (told once, at start).
  final bool nativeCrashed;
  final SegmentRecorder recorder;
  final RingBuffer buffer;
  final ClipStore clips;
  final AppSettings settings;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  Timer? _clock;

  /// FLUTTER CONCEPT: AppLifecycleListener
  /// Tells when the app comes back on screen (resume) or leaves it.
  /// When the camera was taken away meanwhile (another app, a phone call,
  /// the browser tab hidden), recording restarts by itself.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      if (widget.recorder.status == RecorderStatus.error) {
        widget.recorder.start();
      }
    },
  );

  @override
  void initState() {
    super.initState();
    widget.recorder.start();
    _lifecycle; // create it (late fields are created on first use)
    widget.recorder.addListener(_updateWakelock);
    widget.settings.addListener(_updateWakelock);
    widget.recorder.addListener(_tellNativeFallback);
    if (widget.nativeCrashed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _snack(AppLocalizations.of(context).iosRecorderCrashed);
      });
    }
    // Redraw every second so the clock and buffer counter tick.
    // `setState` tells Flutter "my data changed, call build() again".
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  /// Keeps the screen on while recording, if the setting asks for it
  /// (a dashcam is watched without touching the phone).
  bool _wakelockOn = false;
  void _updateWakelock() {
    final on =
        widget.settings.keepScreenOn &&
        widget.recorder.status == RecorderStatus.recording;
    if (on == _wakelockOn) return;
    _wakelockOn = on;
    // Not available everywhere (old browsers): just ignore.
    WakelockPlus.toggle(enable: on).catchError((_) {});
  }

  /// iPhone: the new recorder couldn't start, the classic one is used.
  String? _toldFallback;
  void _tellNativeFallback() {
    final reason = widget.recorder.nativeFallback;
    if (reason == null || reason == _toldFallback || !mounted) return;
    _toldFallback = reason;
    _snack(AppLocalizations.of(context).iosRecorderFailed(reason));
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 8)),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.recorder.removeListener(_tellNativeFallback);
    widget.recorder.removeListener(_updateWakelock);
    widget.settings.removeListener(_updateWakelock);
    if (_wakelockOn) WakelockPlus.disable().catchError((_) {});
    _clock?.cancel();
    _noticeTimer?.cancel();
    super.dispose();
  }

  /// A time button was tapped: save a clip or open replay, per settings.
  void _onTimeButton(Duration back) {
    switch (widget.settings.timeButtonAction) {
      case TimeButtonAction.saveClip:
        _saveClip(back);
      case TimeButtonAction.replay:
        _openReplay(back);
    }
  }

  /// Short confirmation shown at the top for a few seconds after a save.
  String? _notice;
  bool _noticeIsError = false;
  Timer? _noticeTimer;

  Future<void> _saveClip(Duration back) async {
    final clip = await widget.clips.saveLast(back);
    if (!mounted) return;
    _noticeTimer?.cancel();
    final l = AppLocalizations.of(context);
    setState(() {
      _noticeIsError = clip == null;
      _notice = clip == null
          ? l.clipSaveFailed
          : l.clipSaved(formatRewind(back));
    });
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _openReplay(Duration back) {
    // FLUTTER CONCEPT: Navigator
    // Screens are stacked like cards. `push` puts the replay screen on top;
    // the replay screen calls `pop` to come back here. This screen (and the
    // recorder) keep running underneath, so recording never stops.
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReplayScreen(
          timeline: widget.buffer,
          target: DateTime.now().subtract(back),
        ),
      ),
    );
  }

  void _openClips() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ClipsScreen(store: widget.clips)),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          settings: widget.settings,
          recorder: widget.recorder,
          log: widget.detection.log,
        ),
      ),
    );
  }

  /// Watch mode / shock detection: what it is doing right now.
  List<Widget> _detectionPills(AppLocalizations l) {
    final detection = widget.detection;
    final events = detection.events;
    final pills = <Widget>[];
    if (widget.settings.detection == DetectionMode.motion &&
        widget.recorder.motionUnavailable) {
      pills.add(
        HudPill(color: AppColors.replay, child: Text(l.motionUnavailable)),
      );
    }
    final mode = detection.mode;
    final motion = detection.lastMotion;
    Widget pill(IconData icon, String text, {Color? color, bool meter = false}) =>
        HudPill(
          color: color ?? AppColors.hudBackground,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: Colors.white),
              const SizedBox(width: 6),
              // Flexible: a long text wraps instead of overflowing.
              Flexible(child: Text(text)),
              if (meter && motion != null) ...[
                const SizedBox(width: 8),
                MotionMeter(
                  level: motion.level,
                  threshold: motion.threshold,
                  raw: motion.raw,
                ),
              ],
            ],
          ),
        );

    if (mode == DetectionMode.off && detection.watchSelected) {
      // Watch mode chosen, not started: the user positions the phone. The
      // meter already shows what would count as motion.
      final countdown = detection.countdown;
      pills.add(countdown == null
          ? pill(Icons.visibility_off_outlined, l.notWatching, meter: true)
          : pill(Icons.timer_outlined, l.startingIn(countdown),
              color: AppColors.accent, meter: true));
    } else if (mode != DetectionMode.off) {
      final watch = mode == DetectionMode.motion;
      final Widget current = events.active
          ? pill(
              watch ? Icons.pets : Icons.warning_amber_rounded,
              watch ? l.visitInProgress : l.shockInProgress,
              color: AppColors.rec,
            )
          : pill(
              watch ? Icons.visibility_outlined : Icons.sensors,
              watch ? l.watching : l.shockWatch,
              meter: watch,
            );
      // Long press: pretend something was detected, to try auto-save.
      pills.add(GestureDetector(onLongPress: detection.simulate, child: current));
    }
    if (mode != DetectionMode.off && detection.lowStorage) {
      pills.add(
        HudPill(color: AppColors.rec, child: Text(l.lowStorageDetection)),
      );
    }
    return pills;
  }

  /// Watch mode: "Start watching" (big, centred) until it is started, then
  /// a smaller "Stop watching" to move the phone again.
  Widget? _watchButton(AppLocalizations l) {
    final detection = widget.detection;
    if (!detection.watchSelected) return null;
    if (detection.watching) {
      return HudButton(
        icon: Icons.stop_circle_outlined,
        label: l.stopWatching,
        onPressed: detection.stopWatching,
      );
    }
    if (detection.countdown != null) {
      return HudButton(
        icon: Icons.close,
        label: l.cancel,
        onPressed: detection.stopWatching,
      );
    }
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.live,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      icon: const Icon(Icons.play_arrow),
      label: Text(l.startWatching),
      onPressed: detection.startWatching,
    );
  }

  @override
  Widget build(BuildContext context) {
    // ListenableBuilder rebuilds its `builder` whenever one of these objects
    // calls notifyListeners().
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.recorder,
        widget.buffer,
        widget.clips,
        widget.settings,
        widget.detection,
      ]),
      builder: (context, _) {
        final l = AppLocalizations.of(context);
        final now = DateTime.now();
        final maxBuffer = widget.buffer.maxDuration;
        var available = widget.buffer.available(now);
        if (available > maxBuffer) available = maxBuffer;
        final fill = available.inMilliseconds / maxBuffer.inMilliseconds;
        final recording = widget.recorder.status == RecorderStatus.recording;
        final saving = widget.clips.pendingCount > 0;
        final saveMode =
            widget.settings.timeButtonAction == TimeButtonAction.saveClip;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(child: _buildPreview()),
              // Top-left: REC + buffer (+ "Saving clip…")
              Positioned(
                top: 12,
                left: 12,
                right: 150,
                child: SafeArea(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (recording)
                        HudPill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const RecDot(),
                              const SizedBox(width: 6),
                              const Text('REC'),
                              // Microphone icon: the sound is recorded too.
                              if (widget.recorder.soundOn) ...const [
                                SizedBox(width: 6),
                                Icon(Icons.mic, size: 14, color: Colors.white),
                              ],
                            ],
                          ),
                        ),
                      HudPill(
                        child: Text(
                          l.bufferPill(
                            formatClock(available),
                            formatClock(maxBuffer),
                          ),
                        ),
                      ),
                      ..._detectionPills(l),
                      if (saving)
                        HudPill(
                          color: AppColors.accent,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(l.savingClip),
                            ],
                          ),
                        ),
                      if (_notice != null && !saving)
                        GestureDetector(
                          onTap: _noticeIsError ? null : _openClips,
                          child: HudPill(
                            color: _noticeIsError
                                ? AppColors.rec
                                : AppColors.live,
                            child: Text(_notice!),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Top-right: clock, clips, settings
              Positioned(
                top: 12,
                right: 12,
                child: SafeArea(
                  child: Row(
                    children: [
                      HudPill(child: Text(formatTimeOfDay(now))),
                      const SizedBox(width: 8),
                      HudIconButton(
                        icon: Icons.video_library_outlined,
                        tooltip: l.savedClips,
                        badge: widget.clips.clips.length,
                        onPressed: _openClips,
                      ),
                      const SizedBox(width: 8),
                      HudIconButton(
                        icon: Icons.settings,
                        tooltip: l.settings,
                        onPressed: _openSettings,
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom-right: the O'Katana mark, like a TV channel logo.
              // IgnorePointer: taps go through it to what is underneath.
              // Hidden on the loading screen, which shows a big one.
              if (recording)
                const Positioned(
                  right: 12,
                  bottom: 18,
                  child: SafeArea(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.hudBackground,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(5),
                          child: OKatanaMark(size: 36),
                        ),
                      ),
                    ),
                  ),
                ),
              // Right side, above the camera switch: zoom (0.5x, 1x, 2x).
              if (recording && widget.recorder.zoomLevels.isNotEmpty)
                Positioned(
                  right: 12,
                  bottom: 134,
                  child: SafeArea(
                    child: ZoomButtons(
                      levels: widget.recorder.zoomLevels,
                      current: widget.recorder.zoom,
                      onSelected: widget.recorder.setZoom,
                    ),
                  ),
                ),
              // Bottom-right, above the mark: switch camera (back ↔ front).
              if (recording && widget.recorder.canSwitchCamera)
                Positioned(
                  right: 12,
                  bottom: 76,
                  child: SafeArea(
                    child: HudIconButton(
                      icon: Icons.cameraswitch_outlined,
                      tooltip: l.switchCamera,
                      onPressed: widget.recorder.switchCamera,
                    ),
                  ),
                ),
              // Watch mode: start / stop watching, above the time buttons.
              if (_watchButton(l) case final button?)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 150,
                  child: SafeArea(child: Center(child: button)),
                ),
              // Bottom-left: time buttons
              Positioned(
                left: 12,
                right: 70, // leave room for the mark

                bottom: 18,
                child: SafeArea(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final back in AppConfig.rewindOptions)
                        HudButton(
                          icon: saveMode ? Icons.save_alt : Icons.replay,
                          label: formatRewind(back),
                          // Disabled until the buffer holds that much video.
                          onPressed: available >= back && !widget.buffer.isEmpty
                              ? () => _onTimeButton(back)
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
    final l = AppLocalizations.of(context);
    final recorder = widget.recorder;
    final controller = recorder.controller;
    final native = recorder.nativePreview;

    if (recorder.status == RecorderStatus.recording) {
      if (native != null) {
        return CoverNativePreview(
          preview: native,
          displayRotation: recorder.displayRotation,
        );
      }
      if (controller != null && controller.value.isInitialized) {
        return CoverCameraPreview(controller: controller);
      }
    }

    if (recorder.status == RecorderStatus.idle && recorder.stoppedByUser) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.stop_circle_outlined,
              color: Colors.white54,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              l.recordingStopped,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: recorder.start,
              icon: const Icon(Icons.fiber_manual_record),
              label: Text(l.startRecording),
            ),
          ],
        ),
      );
    }

    if (recorder.status == RecorderStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          // Selectable, so testers can copy the technical detail.
          child: SelectionArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off, color: Colors.white54, size: 48),
                const SizedBox(height: 12),
                Text(
                  recorder.permissionDenied
                      ? l.cameraPermissionDenied
                      : l.cameraError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                // The technical detail, as the system gave it (English).
                if (!recorder.permissionDenied && recorder.error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    recorder.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(onPressed: recorder.start, child: Text(l.retry)),
              ],
            ),
          ),
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const OKatanaMark(size: 120),
          const SizedBox(height: 16),
          const Text(
            'DASHCAM REPLAY',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 20),
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white54,
            ),
          ),
          const SizedBox(height: 8),
          Text(l.startingCamera, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

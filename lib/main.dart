import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'clips/clip_store.dart';
import 'config.dart';
import 'platform/segment_files.dart';
import 'recording/ring_buffer.dart';
import 'recording/segment_recorder.dart';
import 'settings/app_settings.dart';
import 'ui/live_screen.dart';

/// Entry point: Flutter starts here.
///
/// The screen follows the phone's orientation (portrait or landscape);
/// that's Flutter's default, so there's nothing to configure.
Future<void> main() async {
  // Needed before using plugins (here: settings storage) in main().
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  runApp(DashcamApp(settings: settings));
}

/// The root widget. It creates the long-lived objects of the app (ring
/// buffer, recorder, clip store) and hands them to the live screen.
class DashcamApp extends StatefulWidget {
  const DashcamApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<DashcamApp> createState() => _DashcamAppState();
}

class _DashcamAppState extends State<DashcamApp> {
  late final RingBuffer _buffer = RingBuffer(
    maxDuration: widget.settings.bufferLength,
    // When a segment falls out of the buffer, free its file / memory.
    onEvict: (segment) => deleteSegmentFile(segment.path),
  );

  late final SegmentRecorder _recorder = SegmentRecorder(
    buffer: _buffer,
    segmentLength: AppConfig.segmentLength,
    settings: widget.settings,
  );

  late final ClipStore _clips = ClipStore(
    buffer: _buffer,
    storage: createClipStorage(),
    segmentLength: AppConfig.segmentLength,
  )..load();

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_applySettings);
    _applySettings();
  }

  /// Settings that act outside the recorder (which follows them itself).
  void _applySettings() {
    final settings = widget.settings;
    _buffer.maxDuration = settings.bufferLength;
    // FLUTTER CONCEPT: SystemChrome
    // Talks to the phone's system UI. An empty list means "any
    // orientation"; browsers ignore it.
    SystemChrome.setPreferredOrientations(
      settings.orientation == ScreenOrientation.landscape
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [],
    );
  }

  @override
  void dispose() {
    widget.settings.removeListener(_applySettings);
    _recorder.stop();
    _clips.dispose();
    _buffer.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dashcam Replay',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3A86FF),
          brightness: Brightness.dark,
        ),
      ),
      home: LiveScreen(
        recorder: _recorder,
        buffer: _buffer,
        clips: _clips,
        settings: widget.settings,
      ),
    );
  }
}

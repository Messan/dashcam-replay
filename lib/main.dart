import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'config.dart';
import 'platform/segment_files.dart';
import 'recording/ring_buffer.dart';
import 'recording/segment_recorder.dart';
import 'ui/live_screen.dart';

/// Entry point: Flutter starts here.
void main() {
  // Needed before calling platform services (like orientation) in main().
  WidgetsFlutterBinding.ensureInitialized();

  // Dashcam = phone in a landscape car mount. (Ignored in the browser.)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const DashcamApp());
}

/// The root widget. It creates the two long-lived objects of the app:
/// the ring buffer and the recorder, and hands them to the live screen.
class DashcamApp extends StatefulWidget {
  const DashcamApp({super.key});

  @override
  State<DashcamApp> createState() => _DashcamAppState();
}

class _DashcamAppState extends State<DashcamApp> {
  late final RingBuffer _buffer = RingBuffer(
    maxDuration: AppConfig.maxBuffer,
    // When a segment falls out of the buffer, free its file / memory.
    onEvict: (segment) => deleteSegmentFile(segment.path),
  );

  late final SegmentRecorder _recorder = SegmentRecorder(
    buffer: _buffer,
    segmentLength: AppConfig.segmentLength,
  );

  @override
  void dispose() {
    _recorder.stop();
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
      home: LiveScreen(recorder: _recorder, buffer: _buffer),
    );
  }
}

import '../recording/segment.dart';

/// What made a clip: a time button, or an automatic detection.
enum ClipTrigger {
  /// The user tapped a time button (15s, 30s, 1m, 1m50).
  manual,

  /// Something moved in the image (Watch mode: animals, garden…).
  motion,

  /// The phone felt a shock or a hard brake (car).
  shock;

  bool get automatic => this != manual;
}

/// A saved piece of the buffer ("the last 30 seconds at 14:31").
///
/// A clip is made of whole segments, so it may contain a few seconds more
/// than requested. [from] / [to] are what the user asked for; playback
/// starts at [from].
class Clip {
  const Clip({
    required this.id,
    required this.from,
    required this.to,
    required this.segments,
    this.trigger = ClipTrigger.manual,
    this.thumbnail,
  });

  final String id;
  final DateTime from;
  final DateTime to;
  final List<Segment> segments;

  final ClipTrigger trigger;

  /// A small picture of the moment of the detection (motion clips), as a
  /// file path (phone) or a `blob:` URL (browser). Null when there is none.
  final String? thumbnail;

  Duration get duration => to.difference(from);

  /// [mapPath] lets storage save file names instead of absolute paths
  /// (on iOS the app folder path changes after an update).
  Map<String, Object?> toJson({String Function(String path)? mapPath}) => {
        'id': id,
        'from': from.millisecondsSinceEpoch,
        'to': to.millisecondsSinceEpoch,
        'trigger': trigger.name,
        if (thumbnail != null)
          'thumbnail': mapPath == null ? thumbnail : mapPath(thumbnail!),
        'segments': [
          for (final s in segments)
            {
              'path': mapPath == null ? s.path : mapPath(s.path),
              'start': s.start.millisecondsSinceEpoch,
              'durationMs': s.duration.inMilliseconds,
            },
        ],
      };

  factory Clip.fromJson(
    Map<String, Object?> json, {
    String Function(String stored)? resolvePath,
  }) {
    DateTime time(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch((ms as num).toInt());
    return Clip(
      id: json['id'] as String,
      from: time(json['from']),
      to: time(json['to']),
      // Clips saved before 0.5.0 have no trigger: they were manual.
      trigger: ClipTrigger.values.firstWhere(
        (t) => t.name == json['trigger'],
        orElse: () => ClipTrigger.manual,
      ),
      thumbnail: switch (json['thumbnail']) {
        final String stored =>
          resolvePath == null ? stored : resolvePath(stored),
        _ => null,
      },
      segments: [
        for (final s in (json['segments'] as List).cast<Map<String, Object?>>())
          Segment(
            path: resolvePath == null
                ? s['path'] as String
                : resolvePath(s['path'] as String),
            start: time(s['start']),
            duration: Duration(milliseconds: (s['durationMs'] as num).toInt()),
          ),
      ],
    );
  }
}

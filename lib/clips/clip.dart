import '../recording/segment.dart';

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
  });

  final String id;
  final DateTime from;
  final DateTime to;
  final List<Segment> segments;

  Duration get duration => to.difference(from);

  /// [mapPath] lets storage save file names instead of absolute paths
  /// (on iOS the app folder path changes after an update).
  Map<String, Object?> toJson({String Function(String path)? mapPath}) => {
        'id': id,
        'from': from.millisecondsSinceEpoch,
        'to': to.millisecondsSinceEpoch,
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

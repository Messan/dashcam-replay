/// One recorded chunk of video (about [AppConfig.segmentLength] long).
///
/// [path] is a file path on Android/iOS, and a `blob:` URL in the browser
/// (the browser keeps the video in memory instead of on disk).
class Segment {
  const Segment({
    required this.path,
    required this.start,
    required this.duration,
  });

  final String path;

  /// Wall-clock time when this segment started recording.
  final DateTime start;

  final Duration duration;

  DateTime get end => start.add(duration);

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

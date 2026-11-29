import 'dart:typed_data';

/// One recorded file to put into an exported video.
class ExportPart {
  const ExportPart({
    required this.bytes,
    required this.offset,
    this.keepUntil,
  });

  /// The whole file.
  final Uint8List bytes;

  /// Where this file starts in the exported video.
  final Duration offset;

  /// Keep only what was recorded before this time (counted from the start
  /// of this file): the overlap with the next file, or the end of the clip.
  /// Null: keep everything.
  final Duration? keepUntil;
}

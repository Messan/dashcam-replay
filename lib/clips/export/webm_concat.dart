import 'dart:typed_data';

import 'export_part.dart';

/// Joins WebM files recorded by the browser (Chrome, Edge, Firefox) into
/// one WebM file, without re-encoding.
///
/// WebM (a Matroska variant) is a tree of "elements": an ID, a size, then
/// the content. A recording looks like:
///
/// ```text
/// EBML header | Segment [ Info | Tracks | Cluster | Cluster | ... ]
///                                         └ Timecode + frames (SimpleBlock)
/// ```
///
/// Each frame's time = its cluster's Timecode + a small offset stored in the
/// frame. To join files we keep the header, Info and Tracks of the first
/// one, then copy every cluster with its Timecode shifted to where the part
/// belongs in the clip. Frames past [ExportPart.keepUntil] (the overlap with
/// the next part, or the end of the clip) are left out.
///
/// Parts whose tracks differ from the first one (recorded with other
/// settings) are skipped. Throws [FormatException] if a file isn't WebM.
Uint8List concatWebm(List<ExportPart> parts) {
  if (parts.isEmpty) throw const FormatException('Nothing to export');
  final out = BytesBuilder(copy: false);
  _TrackSignature? signature;
  var timecodeScale = 1000000; // nanoseconds per tick (1 ms by default)

  for (final part in parts) {
    final file = _parse(part.bytes);
    if (signature == null) {
      signature = file.signature;
      timecodeScale = file.timecodeScale;
      out
        ..add(file.ebmlHeader)
        // Segment of unknown size: players read until the end of the file.
        ..add(const [0x18, 0x53, 0x80, 0x67])
        ..add(const [0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
        ..add(file.info)
        ..add(file.tracks);
    } else if (file.signature != signature ||
        file.timecodeScale != timecodeScale) {
      continue; // Other camera or settings: can't be in the same file.
    }

    final ticksPerMs = 1000000 / timecodeScale;
    final shift = (part.offset.inMicroseconds / 1000 * ticksPerMs).round();
    final limit = part.keepUntil == null
        ? null
        : (part.keepUntil!.inMicroseconds / 1000 * ticksPerMs).round();

    for (final cluster in file.clusters) {
      final kept = <Uint8List>[
        for (final block in cluster.blocks)
          if (limit == null || cluster.timecode + block.time < limit)
            block.bytes,
      ];
      if (kept.isEmpty) continue;
      final payload = BytesBuilder(copy: false)
        ..add(_element(const [0xE7], _uint(cluster.timecode + shift)));
      kept.forEach(payload.add);
      out
        ..add(const [0x1F, 0x43, 0xB6, 0x75])
        ..add(_size8(payload.length))
        ..add(payload.takeBytes());
    }
  }
  return out.takeBytes();
}

// --------------------------------------------------------------- parsing

const _idEbml = 0x1A45DFA3;
const _idSegment = 0x18538067;
const _idInfo = 0x1549A966;
const _idTracks = 0x1654AE6B;
const _idCluster = 0x1F43B675;
const _idTimecodeScale = 0x2AD7B1;
const _idDuration = 0x4489;
const _idTrackEntry = 0xAE;
const _idTrackNumber = 0xD7;
const _idTrackType = 0x83;
const _idCodecId = 0x86;
const _idVideo = 0xE0;
const _idPixelWidth = 0xB0;
const _idPixelHeight = 0xBA;
const _idTimecode = 0xE7;
const _idSimpleBlock = 0xA3;
const _idBlockGroup = 0xA0;
const _idBlock = 0xA1;

/// Elements that end a Cluster of unknown size (they live next to it).
const _segmentLevel = {
  _idCluster, _idInfo, _idTracks, 0x1C53BB6B, 0x1254C367, 0x114D9B74, //
  0x1043A770, 0x1941A469,
};

class _Element {
  _Element(this.id, this.start, this.dataStart, this.end);

  final int id;
  final int start; // first byte of the ID
  final int dataStart; // first byte of the content
  final int end; // one past the content
}

class _Block {
  _Block(this.time, this.bytes);

  /// Time relative to the cluster's Timecode, in ticks.
  final int time;

  /// The whole element (ID + size + content), copied as is.
  final Uint8List bytes;
}

class _Cluster {
  _Cluster(this.timecode, this.blocks);

  final int timecode;
  final List<_Block> blocks;
}

class _WebmFile {
  _WebmFile({
    required this.ebmlHeader,
    required this.info,
    required this.tracks,
    required this.timecodeScale,
    required this.signature,
    required this.clusters,
  });

  final Uint8List ebmlHeader;
  final Uint8List info;
  final Uint8List tracks;
  final int timecodeScale;
  final _TrackSignature signature;
  final List<_Cluster> clusters;
}

/// What must be equal for two recordings to share one file.
class _TrackSignature {
  _TrackSignature(this.text);

  final String text;

  @override
  bool operator ==(Object other) =>
      other is _TrackSignature && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

class _Reader {
  _Reader(this.b);

  final Uint8List b;

  /// Reads an element header at [pos]. The size is null when "unknown"
  /// (the browser writes that while it doesn't know the final size yet).
  (_Element, bool unknownSize)? header(int pos, int limit) {
    if (pos >= limit) return null;
    final first = b[pos];
    final idLen = _vintLength(first);
    if (idLen > 4 || pos + idLen > limit) return null;
    var id = 0;
    for (var i = 0; i < idLen; i++) {
      id = (id << 8) | b[pos + i];
    }
    final sizePos = pos + idLen;
    if (sizePos >= limit) return null;
    final sizeLen = _vintLength(b[sizePos]);
    if (sizeLen > 8 || sizePos + sizeLen > limit) return null;
    var size = b[sizePos] & (0xFF >> sizeLen);
    var allOnes = size == (0xFF >> sizeLen);
    for (var i = 1; i < sizeLen; i++) {
      size = size * 256 + b[sizePos + i];
      allOnes = allOnes && b[sizePos + i] == 0xFF;
    }
    final dataStart = sizePos + sizeLen;
    if (allOnes) return (_Element(id, pos, dataStart, limit), true);
    final end = dataStart + size;
    return (_Element(id, pos, dataStart, end > limit ? limit : end), false);
  }

  /// Children of [parent] (known size).
  List<_Element> children(_Element parent) {
    final list = <_Element>[];
    var pos = parent.dataStart;
    while (true) {
      final h = header(pos, parent.end);
      if (h == null) break;
      list.add(h.$1);
      pos = h.$1.end;
    }
    return list;
  }

  int uint(_Element e) {
    var v = 0;
    for (var i = e.dataStart; i < e.end; i++) {
      v = v * 256 + b[i];
    }
    return v;
  }

  String string(_Element e) =>
      String.fromCharCodes(b.sublist(e.dataStart, e.end)).replaceAll('\x00', '');

  Uint8List bytes(_Element e) => Uint8List.sublistView(b, e.start, e.end);
}

int _vintLength(int first) {
  for (var i = 0; i < 8; i++) {
    if (first & (0x80 >> i) != 0) return i + 1;
  }
  return 9; // invalid
}

_WebmFile _parse(Uint8List bytes) {
  final r = _Reader(bytes);
  final ebml = r.header(0, bytes.length);
  if (ebml == null || ebml.$1.id != _idEbml) {
    throw const FormatException('Not a WebM file');
  }
  final seg = r.header(ebml.$1.end, bytes.length);
  if (seg == null || seg.$1.id != _idSegment) {
    throw const FormatException('WebM file without a Segment');
  }

  Uint8List? info;
  Uint8List? tracks;
  var scale = 1000000;
  var signature = '';
  final clusters = <_Cluster>[];

  var pos = seg.$1.dataStart;
  final segEnd = seg.$1.end;
  while (true) {
    final h = r.header(pos, segEnd);
    if (h == null) break;
    final (e, unknown) = h;
    switch (e.id) {
      case _idInfo:
        final kept = BytesBuilder(copy: false);
        for (final c in r.children(e)) {
          if (c.id == _idTimecodeScale) scale = r.uint(c);
          // The duration of one part would be wrong for the whole clip.
          if (c.id != _idDuration) kept.add(r.bytes(c));
        }
        info = _element(const [0x15, 0x49, 0xA9, 0x66], kept.takeBytes());
        pos = e.end;
      case _idTracks:
        tracks = Uint8List.fromList(r.bytes(e));
        signature = _signature(r, e);
        pos = e.end;
      case _idCluster:
        final (cluster, next) = _readCluster(r, e, unknown, segEnd);
        clusters.add(cluster);
        pos = next;
      default:
        pos = e.end;
    }
  }
  if (info == null || tracks == null) {
    throw const FormatException('WebM file without Info or Tracks');
  }
  return _WebmFile(
    ebmlHeader: Uint8List.fromList(r.bytes(ebml.$1)),
    info: info,
    tracks: tracks,
    timecodeScale: scale,
    signature: _TrackSignature(signature),
    clusters: clusters,
  );
}

/// Reads a cluster; returns it and where the next element starts.
(_Cluster, int) _readCluster(
    _Reader r, _Element cluster, bool unknownSize, int segEnd) {
  final limit = unknownSize ? segEnd : cluster.end;
  var timecode = 0;
  final blocks = <_Block>[];
  var pos = cluster.dataStart;
  while (true) {
    final h = r.header(pos, limit);
    if (h == null) break;
    final e = h.$1;
    if (unknownSize && _segmentLevel.contains(e.id)) break; // next cluster
    switch (e.id) {
      case _idTimecode:
        timecode = r.uint(e);
      case _idSimpleBlock:
        blocks.add(_Block(_blockTime(r.b, e.dataStart), r.bytes(e)));
      case _idBlockGroup:
        for (final c in r.children(e)) {
          if (c.id == _idBlock) {
            blocks.add(_Block(_blockTime(r.b, c.dataStart), r.bytes(e)));
            break;
          }
        }
    }
    pos = e.end;
  }
  return (_Cluster(timecode, blocks), unknownSize ? pos : cluster.end);
}

/// A block starts with the track number (variable length) then a signed
/// 16-bit time relative to the cluster.
int _blockTime(Uint8List b, int start) {
  final trackLen = _vintLength(b[start]);
  final t = (b[start + trackLen] << 8) | b[start + trackLen + 1];
  return t >= 0x8000 ? t - 0x10000 : t;
}

String _signature(_Reader r, _Element tracks) {
  final parts = <String>[];
  for (final entry in r.children(tracks)) {
    if (entry.id != _idTrackEntry) continue;
    final fields = <String>[];
    for (final c in r.children(entry)) {
      switch (c.id) {
        case _idTrackNumber:
          fields.add('n${r.uint(c)}');
        case _idTrackType:
          fields.add('t${r.uint(c)}');
        case _idCodecId:
          fields.add(r.string(c));
        case _idVideo:
          for (final v in r.children(c)) {
            if (v.id == _idPixelWidth) fields.add('w${r.uint(v)}');
            if (v.id == _idPixelHeight) fields.add('h${r.uint(v)}');
          }
      }
    }
    parts.add(fields.join(','));
  }
  return parts.join(';');
}

// --------------------------------------------------------------- writing

Uint8List _element(List<int> id, Uint8List payload) {
  final b = BytesBuilder(copy: false)
    ..add(id)
    ..add(_size8(payload.length))
    ..add(payload);
  return b.takeBytes();
}

/// An element size written on 8 bytes (simple, always big enough).
List<int> _size8(int size) {
  final bytes = List<int>.filled(8, 0);
  var v = size;
  for (var i = 7; i >= 1; i--) {
    bytes[i] = v & 0xFF;
    v >>= 8;
  }
  bytes[0] = 0x01;
  return bytes;
}

Uint8List _uint(int value) {
  final bytes = <int>[];
  var v = value < 0 ? 0 : value;
  do {
    bytes.insert(0, v & 0xFF);
    v >>= 8;
  } while (v > 0);
  return Uint8List.fromList(bytes);
}

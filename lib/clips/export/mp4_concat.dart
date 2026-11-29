import 'dart:typed_data';

import 'export_part.dart';

/// Joins *fragmented* MP4 files (what Safari's recorder produces) into one
/// file, without re-encoding.
///
/// An MP4 file is a list of "boxes" (4-byte size, 4-letter type, content).
/// A fragmented one looks like:
///
/// ```text
/// ftyp | moov (track descriptions) | moof + mdat | moof + mdat | ...
///                                     │      └ the compressed frames
///                                     └ for each track (traf): start time
///                                       (tfdt) and the list of frames (trun)
/// ```
///
/// We keep `ftyp` and `moov` of the first file, then copy every `moof` +
/// `mdat` pair, with the start time shifted to where the part belongs and
/// the frames after [ExportPart.keepUntil] removed from the list (their
/// bytes stay in `mdat`, unused, which is allowed).
///
/// Throws [FormatException] for a non-fragmented or unexpected file.
Uint8List concatFragmentedMp4(List<ExportPart> parts) {
  if (parts.isEmpty) throw const FormatException('Nothing to export');
  final out = BytesBuilder(copy: false);
  Map<int, _TrackInfo>? tracks;
  var sequence = 1;

  for (final part in parts) {
    final b = part.bytes;
    final top = _children(b, 0, b.length);
    final moov = top.where((x) => x.type == 'moov').firstOrNull;
    if (moov == null) throw const FormatException('MP4 without moov');
    final fileTracks = _readTracks(b, moov);
    if (!top.any((x) => x.type == 'moof')) {
      throw const FormatException('MP4 file is not fragmented');
    }

    if (tracks == null) {
      tracks = fileTracks;
      for (final box in top) {
        if (box.type == 'ftyp' || box.type == 'moov') out.add(_bytes(b, box));
      }
    } else if (!_sameTracks(tracks, fileTracks)) {
      continue; // Recorded with other settings: skip.
    }

    // First decode time of each track in this file = its start.
    final origin = <int, int>{};

    for (var i = 0; i < top.length; i++) {
      final moof = top[i];
      if (moof.type != 'moof') continue;
      final mdat = i + 1 < top.length && top[i + 1].type == 'mdat'
          ? top[i + 1]
          : null;
      if (mdat == null) continue;

      final rebuilt = _rebuildMoof(
        b,
        moof,
        fileTracks,
        origin,
        part,
        sequence,
        moofOutPos: out.length,
      );
      if (rebuilt == null) continue; // every frame is past keepUntil
      sequence++;
      out
        ..add(rebuilt)
        ..add(_bytes(b, mdat));
    }
  }
  if (tracks == null) throw const FormatException('Nothing to export');
  return out.takeBytes();
}

// ------------------------------------------------------------------ boxes

class _Box {
  _Box(this.type, this.start, this.dataStart, this.end);

  final String type;
  final int start;
  final int dataStart;
  final int end;
}

List<_Box> _children(Uint8List b, int start, int end) {
  final list = <_Box>[];
  var pos = start;
  while (pos + 8 <= end) {
    var size = _u32(b, pos);
    final type = String.fromCharCodes(b.sublist(pos + 4, pos + 8));
    var header = 8;
    if (size == 1) {
      size = _u64(b, pos + 8);
      header = 16;
    } else if (size == 0) {
      size = end - pos;
    }
    if (size < header || pos + size > end) break;
    list.add(_Box(type, pos, pos + header, pos + size));
    pos += size;
  }
  return list;
}

_Box? _child(Uint8List b, _Box parent, String type) =>
    _children(b, parent.dataStart, parent.end)
        .where((x) => x.type == type)
        .firstOrNull;

Uint8List _bytes(Uint8List b, _Box box) =>
    Uint8List.sublistView(b, box.start, box.end);

int _u32(Uint8List b, int p) =>
    (b[p] << 24 | b[p + 1] << 16 | b[p + 2] << 8 | b[p + 3]) & 0xFFFFFFFF;

int _u64(Uint8List b, int p) => _u32(b, p) * 0x100000000 + _u32(b, p + 4);

int _i32(Uint8List b, int p) {
  final v = _u32(b, p);
  return v >= 0x80000000 ? v - 0x100000000 : v;
}

void _put32(List<int> out, int v) =>
    out.addAll([(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF]);

void _put64(List<int> out, int v) {
  _put32(out, v ~/ 0x100000000);
  _put32(out, v % 0x100000000);
}

List<int> _box(String type, List<int> payload) {
  final out = <int>[];
  _put32(out, payload.length + 8);
  out.addAll(type.codeUnits);
  out.addAll(payload);
  return out;
}

// ----------------------------------------------------------------- tracks

class _TrackInfo {
  _TrackInfo(this.handler, this.timescale, this.defaultDuration);

  final String handler; // 'vide', 'soun'
  final int timescale; // ticks per second
  final int defaultDuration; // from trex
}

Map<int, _TrackInfo> _readTracks(Uint8List b, _Box moov) {
  final defaults = <int, int>{};
  final mvex = _child(b, moov, 'mvex');
  if (mvex != null) {
    for (final trex in _children(b, mvex.dataStart, mvex.end)) {
      if (trex.type != 'trex') continue;
      // version/flags(4) track_ID(4) desc_index(4) duration(4) ...
      defaults[_u32(b, trex.dataStart + 4)] = _u32(b, trex.dataStart + 12);
    }
  }
  final tracks = <int, _TrackInfo>{};
  for (final trak in _children(b, moov.dataStart, moov.end)) {
    if (trak.type != 'trak') continue;
    final tkhd = _child(b, trak, 'tkhd');
    final mdia = _child(b, trak, 'mdia');
    if (tkhd == null || mdia == null) continue;
    final v = b[tkhd.dataStart];
    final id = _u32(b, tkhd.dataStart + (v == 1 ? 20 : 12));
    final mdhd = _child(b, mdia, 'mdhd');
    final hdlr = _child(b, mdia, 'hdlr');
    if (mdhd == null || hdlr == null) continue;
    final mv = b[mdhd.dataStart];
    final timescale = _u32(b, mdhd.dataStart + (mv == 1 ? 20 : 12));
    final handler =
        String.fromCharCodes(b.sublist(hdlr.dataStart + 8, hdlr.dataStart + 12));
    tracks[id] = _TrackInfo(handler, timescale, defaults[id] ?? 0);
  }
  return tracks;
}

bool _sameTracks(Map<int, _TrackInfo> a, Map<int, _TrackInfo> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    final o = b[e.key];
    if (o == null ||
        o.handler != e.value.handler ||
        o.timescale != e.value.timescale) {
      return false;
    }
  }
  return true;
}

// ------------------------------------------------------------------- moof

/// Rewrites one `moof`: new sequence number, shifted start times, frames
/// past keepUntil removed, data offsets fixed for the new layout.
/// Returns null if no frame is left.
List<int>? _rebuildMoof(
  Uint8List b,
  _Box moof,
  Map<int, _TrackInfo> tracks,
  Map<int, int> origin,
  ExportPart part,
  int sequence, {
  required int moofOutPos,
}) {
  final trafs = <_TrafOut>[];
  var framesLeft = 0;

  for (final traf in _children(b, moof.dataStart, moof.end)) {
    if (traf.type != 'traf') continue;
    final tfhd = _child(b, traf, 'tfhd');
    if (tfhd == null) continue;
    final flags = _u32(b, tfhd.dataStart) & 0xFFFFFF;
    final trackId = _u32(b, tfhd.dataStart + 4);
    final info = tracks[trackId];
    if (info == null) continue;
    var p = tfhd.dataStart + 8;
    int? baseDataOffset;
    if (flags & 0x1 != 0) {
      baseDataOffset = _u64(b, p);
      p += 8;
    }
    if (flags & 0x2 != 0) p += 4;
    var defaultDuration = info.defaultDuration;
    if (flags & 0x8 != 0) defaultDuration = _u32(b, p);

    final tfdt = _child(b, traf, 'tfdt');
    var decodeTime = 0;
    if (tfdt != null) {
      decodeTime = b[tfdt.dataStart] == 1
          ? _u64(b, tfdt.dataStart + 4)
          : _u32(b, tfdt.dataStart + 4);
    }
    final start = origin.putIfAbsent(trackId, () => decodeTime);
    final shift = (part.offset.inMicroseconds * info.timescale / 1e6).round();
    final limit = part.keepUntil == null
        ? null
        : (part.keepUntil!.inMicroseconds * info.timescale / 1e6).round();

    final out = _TrafOut(
      tfhd: _bytes(b, tfhd),
      baseDataOffset: baseDataOffset,
      baseDataOffsetPos: flags & 0x1 != 0 ? 8 + 8 : null, // inside tfhd box
      decodeTime: decodeTime - start + shift,
    );

    var t = decodeTime - start; // relative to this file's start
    for (final c in _children(b, traf.dataStart, traf.end)) {
      if (c.type == 'tfhd' || c.type == 'tfdt') continue;
      if (c.type != 'trun') {
        out.others.add(_bytes(b, c));
        continue;
      }
      final trun = _parseTrun(b, c);
      var keep = 0;
      for (final s in trun.samples) {
        if (limit != null && t >= limit) break;
        t += s.duration ?? defaultDuration;
        keep++;
      }
      framesLeft += keep;
      out.truns.add(trun..keep = keep);
    }
    trafs.add(out);
  }
  if (framesLeft == 0) return null;

  // Build once to know the new size, then fix the data offsets.
  List<int> build(int sizeDelta, int moofShift) {
    final payload = <int>[];
    final mfhd = <int>[0, 0, 0, 0];
    _put32(mfhd, sequence);
    payload.addAll(_box('mfhd', mfhd));
    for (final traf in trafs) {
      final t = <int>[];
      final tfhd = List<int>.of(traf.tfhd);
      if (traf.baseDataOffset != null) {
        // Absolute file position: follow the moof to its new place.
        final fixed = <int>[];
        _put64(fixed, traf.baseDataOffset! - moof.start + moofShift);
        tfhd.setRange(traf.baseDataOffsetPos!, traf.baseDataOffsetPos! + 8, fixed);
      }
      t.addAll(tfhd);
      final tfdt = <int>[1, 0, 0, 0];
      _put64(tfdt, traf.decodeTime < 0 ? 0 : traf.decodeTime);
      t.addAll(_box('tfdt', tfdt));
      for (final trun in traf.truns) {
        t.addAll(trun.write(traf.baseDataOffset == null ? sizeDelta : 0));
      }
      for (final o in traf.others) {
        t.addAll(o);
      }
      payload.addAll(_box('traf', t));
    }
    return _box('moof', payload);
  }

  final oldSize = moof.end - moof.start;
  final first = build(0, moofOutPos);
  final delta = first.length - oldSize;
  return delta == 0 ? first : build(delta, moofOutPos);
}

class _TrafOut {
  _TrafOut({
    required this.tfhd,
    required this.baseDataOffset,
    required this.baseDataOffsetPos,
    required this.decodeTime,
  });

  final Uint8List tfhd;
  final int? baseDataOffset;
  final int? baseDataOffsetPos;
  final int decodeTime;
  final List<_Trun> truns = [];
  final List<Uint8List> others = [];
}

class _Sample {
  _Sample(this.duration, this.fields);

  final int? duration;

  /// The sample's raw entry (duration, size, flags, composition offset).
  final List<int> fields;
}

class _Trun {
  _Trun(this.versionFlags, this.dataOffset, this.firstSampleFlags, this.samples);

  final int versionFlags;
  final int? dataOffset;
  final int? firstSampleFlags;
  final List<_Sample> samples;
  int keep = 0;

  int get _flags => versionFlags & 0xFFFFFF;

  /// Writes the box with only the first [keep] samples. [offsetDelta]
  /// compensates the moof size change (frames are found relative to it).
  List<int> write(int offsetDelta) {
    final p = <int>[];
    _put32(p, versionFlags);
    _put32(p, keep);
    if (_flags & 0x1 != 0) _put32(p, (dataOffset! + offsetDelta) & 0xFFFFFFFF);
    if (_flags & 0x4 != 0) _put32(p, firstSampleFlags!);
    for (var i = 0; i < keep; i++) {
      p.addAll(samples[i].fields);
    }
    return _box('trun', p);
  }
}

_Trun _parseTrun(Uint8List b, _Box box) {
  final vf = _u32(b, box.dataStart);
  final flags = vf & 0xFFFFFF;
  final count = _u32(b, box.dataStart + 4);
  var p = box.dataStart + 8;
  int? dataOffset;
  int? firstFlags;
  if (flags & 0x1 != 0) {
    dataOffset = _i32(b, p);
    p += 4;
  }
  if (flags & 0x4 != 0) {
    firstFlags = _u32(b, p);
    p += 4;
  }
  final entrySize = [0x100, 0x200, 0x400, 0x800]
          .where((f) => flags & f != 0)
          .length *
      4;
  final samples = <_Sample>[];
  for (var i = 0; i < count && p + entrySize <= box.end; i++) {
    final duration = flags & 0x100 != 0 ? _u32(b, p) : null;
    samples.add(_Sample(duration, b.sublist(p, p + entrySize)));
    p += entrySize;
  }
  return _Trun(vf, dataOffset, firstFlags, samples);
}

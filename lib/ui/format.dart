String _two(int n) => n.toString().padLeft(2, '0');

/// 95 seconds -> "1:35"
String formatClock(Duration d) {
  final s = d.inSeconds.abs();
  return '${s ~/ 60}:${_two(s % 60)}';
}

/// Rewind button labels: 15s, 30s, 1m, 1m50
String formatRewind(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  if (m == 0) return '${s}s';
  return s == 0 ? '${m}m' : '${m}m$s';
}

/// 14:32
String formatTimeOfDay(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// 14:31:38
String formatTimeOfDaySeconds(DateTime t) =>
    '${formatTimeOfDay(t)}:${_two(t.second)}';

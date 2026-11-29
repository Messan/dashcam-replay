/// What the camera can do with zoom, and how to change it.
///
/// 1.0 is the normal view. Below 1 means the ultra-wide lens (some
/// phones only); above 1 brings the scene closer.
class CaptureZoom {
  const CaptureZoom({required this.min, required this.max, required this.set});

  final double min;
  final double max;

  /// Changes the zoom of the running camera.
  final Future<void> Function(double value) set;
}

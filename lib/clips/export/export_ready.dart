/// The result of preparing an export. The screen turns it into text in the
/// user's language.
class ExportReady {
  const ExportReady({
    this.galleryPath,
    this.sizeMb,
    this.share = false,
    this.deliver,
  });

  /// Android: where the video was saved ("Movies/Dashcam Replay/…").
  final String? galleryPath;

  /// Browser: the size of the ready video, in MB.
  final double? sizeMb;

  /// Browser: true when [deliver] opens the phone's share sheet, false
  /// when it downloads the file.
  final bool share;

  /// Browser only: called from the button that hands the file over
  /// ("Download", "Share / Save"). Browsers allow downloads and the share
  /// sheet only right after a tap, hence this second step.
  final Future<void> Function()? deliver;
}

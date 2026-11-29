/// The result of preparing an export.
class ExportReady {
  const ExportReady({required this.message, this.actionLabel, this.deliver});

  /// What to tell the user ("Saved in the gallery…", "Video ready…").
  final String message;

  /// Browser only: the button that hands the file over ("Download",
  /// "Share / Save"). Browsers allow downloads and the share sheet only
  /// right after a tap, hence this second step.
  final String? actionLabel;

  /// Called from that button's tap.
  final Future<void> Function()? deliver;
}

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../clips/clip.dart';
import '../clips/clip_store.dart';
import '../clips/clip_timeline.dart';
import '../clips/export/clip_export.dart';
import '../l10n/app_localizations.dart';
import '../platform/segment_files.dart' show thumbnailImage;
import 'format.dart';
import 'replay_screen.dart';

/// List of saved clips: tap to play; icons to export or delete.
class ClipsScreen extends StatelessWidget {
  const ClipsScreen({super.key, required this.store});

  final ClipStore store;

  void _play(BuildContext context, Clip clip) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReplayScreen(
          timeline: ClipTimeline(clip),
          target: clip.from,
          clip: clip,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Clip clip) async {
    // FLUTTER CONCEPT: showDialog returns a Future with the user's answer.
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteClipQuestion),
        content: Text(_title(clip)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok == true) await store.delete(clip);
  }

  void _export(BuildContext context, Clip clip) {
    showDialog<void>(
      context: context,
      builder: (_) => _ExportDialog(clip: clip),
    );
  }

  /// The thumbnail of the detection, or an icon showing what made the clip.
  static Widget _leading(Clip clip) {
    final icon = Icon(switch (clip.trigger) {
      ClipTrigger.manual => Icons.movie_outlined,
      ClipTrigger.motion => Icons.pets,
      ClipTrigger.shock => Icons.car_crash_outlined,
    });
    final thumbnail = clip.thumbnail;
    if (thumbnail == null) return icon;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image(
        image: thumbnailImage(thumbnail),
        width: 64,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => icon,
      ),
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _title(Clip clip) {
    final t = clip.from;
    return '${_two(t.day)}/${_two(t.month)}  ${formatTimeOfDaySeconds(t)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.savedClips)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final clips = store.clips;
          return ListView(
            children: [
              if (!store.storage.persistent)
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l.browserVersionTitle),
                  subtitle: Text(l.browserVersionSubtitle),
                ),
              if (clips.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(l.noClips, textAlign: TextAlign.center),
                  ),
                ),
              if (store.autoClipCount > 0)
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  subtitle: Text(l.autoClipsKept),
                ),
              for (final clip in clips)
                ListTile(
                  leading: _leading(clip),
                  title: Text(_title(clip)),
                  subtitle: Text(switch (clip.trigger) {
                    ClipTrigger.manual => formatRewind(clip.duration),
                    ClipTrigger.motion =>
                      '${formatRewind(clip.duration)} · ${l.clipMotion}',
                    ClipTrigger.shock =>
                      '${formatRewind(clip.duration)} · ${l.clipShock}',
                  }),
                  onTap: () => _play(context, clip),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (canExportClips)
                        IconButton(
                          icon: const Icon(Icons.file_download_outlined),
                          tooltip: l.exportVideo,
                          onPressed: () => _export(context, clip),
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: l.delete,
                        onPressed: () => _confirmDelete(context, clip),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Prepares the export, then shows the result (and, in the browser, the
/// button that downloads or shares the file).
class _ExportDialog extends StatefulWidget {
  const _ExportDialog({required this.clip});

  final Clip clip;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  late final Future<ExportReady> _ready = prepareClipExport(widget.clip);

  @override
  Widget build(BuildContext context) {
    // FLUTTER CONCEPT: FutureBuilder
    // Rebuilds when the Future completes: a spinner first, then the result
    // or the error.
    return FutureBuilder<ExportReady>(
      future: _ready,
      builder: (context, snap) {
        final l = AppLocalizations.of(context);
        final ready = snap.data;
        final deliver = ready?.deliver;
        final Widget content;
        if (snap.hasError) {
          content = Text(l.exportFailed(_errorText(snap.error)));
        } else if (ready == null) {
          content = Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 16),
              Flexible(child: Text(l.preparingVideo)),
            ],
          );
        } else {
          content = Text(_message(context, ready));
        }
        return AlertDialog(
          title: Text(l.exportVideo),
          // Selectable: the gallery path or the error can be copied.
          content: SelectionArea(child: content),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(ready != null && deliver == null ? l.ok : l.close),
            ),
            if (deliver != null)
              FilledButton(
                // Called directly from the tap: browsers require it.
                onPressed: () {
                  deliver().catchError((_) {});
                  Navigator.pop(context);
                },
                child: Text(ready!.share ? l.shareOrSaveVideo : l.download),
              ),
          ],
        );
      },
    );
  }

  /// "Saved in the gallery: …" (Android) or "Video ready (12.4 MB)."
  /// (browser), in the user's language.
  static String _message(BuildContext context, ExportReady ready) {
    final l = AppLocalizations.of(context);
    final size = ready.sizeMb;
    if (size == null) return l.savedInGallery(ready.galleryPath ?? '');
    // FLUTTER CONCEPT: NumberFormat (package intl)
    // Writes numbers the local way: "12.4" in English, "12,4" in French.
    final locale = Localizations.localeOf(context).toString();
    return l.videoReady(NumberFormat('0.0', locale).format(size));
  }

  /// Drops Dart's "Exception: " prefix from the technical message.
  static String _errorText(Object? error) =>
      '$error'.replaceFirst(RegExp(r'^Exception: '), '');
}

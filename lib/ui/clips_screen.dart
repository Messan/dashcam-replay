import 'package:material_ui/material_ui.dart';

import '../clips/clip.dart';
import '../clips/clip_store.dart';
import '../clips/clip_timeline.dart';
import 'format.dart';
import 'replay_screen.dart';

/// List of saved clips: tap to play, bin icon to delete.
class ClipsScreen extends StatelessWidget {
  const ClipsScreen({super.key, required this.store});

  final ClipStore store;

  void _play(BuildContext context, Clip clip) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ReplayScreen(
        timeline: ClipTimeline(clip),
        target: clip.from,
        clip: clip,
      ),
    ));
  }

  Future<void> _confirmDelete(BuildContext context, Clip clip) async {
    // FLUTTER CONCEPT: showDialog returns a Future with the user's answer.
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this clip?'),
        content: Text(_title(clip)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await store.delete(clip);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _title(Clip clip) {
    final t = clip.from;
    return '${_two(t.day)}/${_two(t.month)}  ${formatTimeOfDaySeconds(t)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved clips')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final clips = store.clips;
          return ListView(
            children: [
              if (!store.storage.persistent)
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Browser version'),
                  subtitle: Text(
                    'Clips are kept only until you close or reload this tab.',
                  ),
                ),
              if (clips.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No clips yet.\nTap a time button (15s, 30s, …) on the '
                      'live screen to save the last seconds.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              for (final clip in clips)
                ListTile(
                  leading: const Icon(Icons.movie_outlined),
                  title: Text(_title(clip)),
                  subtitle: Text(formatRewind(clip.duration)),
                  onTap: () => _play(context, clip),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: () => _confirmDelete(context, clip),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

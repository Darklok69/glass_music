import 'package:flutter/material.dart';

// verify widget names against liquid_glass_widgets 0.24.x; fall back to
// Container with glassDecoration() from glass_theme.dart if a name differs.
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../services/download_service.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';

/// Downloads screen: lists every locally downloaded track with play + delete.
/// Rebuilds whenever [DownloadService.revision] ticks (progress/add/delete).
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Downloads', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: DownloadService.instance.revision,
        builder: (BuildContext context, int _, Widget? __) {
          final List<DownloadedTrack> tracks = DownloadService.instance.tracks;
          if (tracks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Nothing downloaded yet.\n'
                  'Tap the download icon on a song in search to save it here '
                  'for offline playback.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.75)),
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: tracks.length,
            itemBuilder: (BuildContext context, int index) {
              final DownloadedTrack t = tracks[index];
              final bool downloading =
                  DownloadService.instance.isDownloading(t.song.id);
              final double? p = DownloadService.instance.progress[t.song.id];
              return Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: GlassCard(
                  // verify against liquid_glass_widgets 0.24.x — see
                  // import comment; glassDecoration() is the fallback.
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    leading: ClipRRect(
                      borderRadius:
                          BorderRadius.circular(kGlassCornerRadius / 2),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: t.song.thumbnailUrl.isNotEmpty
                            ? Image.network(
                                t.song.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (BuildContext context, Object e,
                                        StackTrace? st) =>
                                    const Icon(Icons.music_note,
                                        color: Colors.white70),
                              )
                            : const Icon(Icons.music_note,
                                color: Colors.white70),
                      ),
                    ),
                    title: Text(
                      t.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      downloading
                          ? '${t.song.artists} • ${(p ?? 0) * 100}%'
                          : '${t.song.artists} • '
                              '${(t.sizeBytes / 1048576).toStringAsFixed(1)} MB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withOpacity(0.7)),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (downloading)
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              value: p,
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        else ...<Widget>[
                          IconButton(
                            tooltip: 'Play offline',
                            icon: const Icon(Icons.play_circle_fill,
                                color: Colors.white, size: 36),
                            onPressed: () async {
                              await PlayerService.instance.playSong(t.song);
                            },
                          ),
                          IconButton(
                            tooltip: 'Delete download',
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.white70),
                            onPressed: () async {
                              await DownloadService.instance
                                  .deleteDownload(t.song);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

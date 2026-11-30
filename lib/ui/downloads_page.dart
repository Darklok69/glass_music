import 'package:flutter/material.dart';

import '../services/download_service.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';
import 'song_tile.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xEE080D18),
      appBar: AppBar(
        title: const Text('Offline downloads', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: Colors.transparent,
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: DownloadService.instance.revision,
        builder: (context, _, __) {
          final tracks = DownloadService.instance.tracks;
          if (tracks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: GlassPanel(
                  padding: const EdgeInsets.all(24),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.download_for_offline_outlined, size: 42, color: GlassColors.blue),
                      SizedBox(height: 14),
                      Text('No offline music yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      SizedBox(height: 7),
                      Text(
                        'Use the download icon on a search result to keep a track on this device.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: GlassColors.muted, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 22),
            itemCount: tracks.length,
            separatorBuilder: (_, __) => const SizedBox(height: 5),
            itemBuilder: (context, index) {
              final track = tracks[index];
              final song = track.song;
              return GlassPanel(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                borderRadius: 18,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: SongTile(
                        song: song,
                        dense: true,
                        showLike: true,
                        showDownload: false,
                        onPlay: () => PlayerService.instance.playSong(song),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Delete download',
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final remove = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Remove download?'),
                                content: Text('Delete "${song.title}" from this device?'),
                                actions: <Widget>[
                                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                                ],
                              ),
                            );
                            if (remove == true) {
                              await DownloadService.instance.deleteDownload(song);
                            }
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: GlassColors.muted, size: 20),
                        ),
                        Text(
                          '${(track.sizeBytes / 1048576).toStringAsFixed(1)} MB',
                          style: const TextStyle(color: GlassColors.muted, fontSize: 9),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

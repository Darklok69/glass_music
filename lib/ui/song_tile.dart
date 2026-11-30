import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/download_service.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    this.showLike = true,
    this.showDownload = false,
    this.dense = false,
    this.onPlay,
  });

  final Song song;
  final bool showLike;
  final bool showDownload;
  final bool dense;
  final Future<void> Function()? onPlay;

  @override
  Widget build(BuildContext context) {
    final size = dense ? 46.0 : 54.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: dense ? 4 : 8, vertical: dense ? 2 : 4),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: size,
              height: size,
              child: song.thumbnailUrl.isEmpty
                  ? _placeholder()
                  : Image.network(
                      song.thumbnailUrl,
                      fit: BoxFit.cover,
                      cacheWidth: dense ? 112 : 144,
                      cacheHeight: dense ? 112 : 144,
                      filterQuality: FilterQuality.low,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => _placeholder(),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onPlay ?? () => PlayerService.instance.playSong(song),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      <String>[song.artists, song.album, if (song.duration != null) song.duration!]
                          .where((value) => value.trim().isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: GlassColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showLike)
            ValueListenableBuilder<int>(
              valueListenable: LibraryService.instance.revision,
              builder: (context, _, __) {
                final liked = LibraryService.instance.isLiked(song.id);
                return IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: liked ? 'Remove from liked songs' : 'Add to liked songs',
                  onPressed: () => LibraryService.instance.toggleLiked(song),
                  icon: Icon(
                    liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: liked ? GlassColors.violet : Colors.white70,
                    size: 20,
                  ),
                );
              },
            ),
          if (showDownload)
            ValueListenableBuilder<int>(
              valueListenable: DownloadService.instance.revision,
              builder: (context, _, __) {
                final downloading = DownloadService.instance.isDownloading(song.id);
                final downloaded = DownloadService.instance.isDownloaded(song.id);
                final progress = DownloadService.instance.progress[song.id];
                if (downloading) {
                  return SizedBox(
                    width: 34,
                    height: 34,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2,
                        color: GlassColors.blue,
                      ),
                    ),
                  );
                }
                return IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: downloaded ? 'Downloaded' : 'Download',
                  onPressed: downloaded
                      ? null
                      : () async {
                          final path = await DownloadService.instance.download(song);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(path == null ? 'Download failed' : 'Saved for offline listening'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                  icon: Icon(
                    downloaded ? Icons.download_done_rounded : Icons.download_for_offline_outlined,
                    color: downloaded ? GlassColors.cyan : Colors.white70,
                    size: 20,
                  ),
                );
              },
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Play',
            onPressed: onPlay ?? () => PlayerService.instance.playSong(song),
            icon: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 27),
          ),
        ],
      ),
    );
  }

  Widget _placeholder() => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFF344A6C), Color(0xFF28233F)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(Icons.music_note_rounded, color: Colors.white70, size: 24),
        ),
      );
}

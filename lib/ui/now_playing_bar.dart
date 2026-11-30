import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';

class NowPlayingBar extends StatelessWidget {
  const NowPlayingBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerState>(
      valueListenable: PlayerService.instance.state,
      builder: (context, state, _) {
        if (state == PlayerState.stopped) return const SizedBox.shrink();

        final Song? song = PlayerService.instance.currentSong;
        if (song == null) return const SizedBox.shrink();
        final queue = PlayerService.instance.queue;
        final canSkip = queue.length > 1;

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            borderRadius: 19,
            blur: 17,
            opacity: 0.18,
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 43,
                    height: 43,
                    child: song.thumbnailUrl.isEmpty
                        ? _artPlaceholder()
                        : Image.network(
                            song.thumbnailUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 112,
                            cacheHeight: 112,
                            filterQuality: FilterQuality.low,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => _artPlaceholder(),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        state == PlayerState.loading
                            ? 'Preparing audio…'
                            : state == PlayerState.error
                                ? 'Playback failed · tap to retry'
                                : song.artists,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: GlassColors.muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: LibraryService.instance.revision,
                  builder: (context, _, __) {
                    final liked = LibraryService.instance.isLiked(song.id);
                    return IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: liked ? 'Unlike' : 'Like',
                      onPressed: () => LibraryService.instance.toggleLiked(song),
                      icon: Icon(
                        liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: liked ? GlassColors.violet : Colors.white70,
                        size: 19,
                      ),
                    );
                  },
                ),
                if (canSkip)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Previous',
                    onPressed: state == PlayerState.loading
                        ? null
                        : () => PlayerService.instance.previous(),
                    icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 23),
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: state == PlayerState.playing ? 'Pause' : 'Play',
                  onPressed: state == PlayerState.loading
                      ? null
                      : () => PlayerService.instance.toggle(),
                  icon: state == PlayerState.loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: GlassColors.blue),
                        )
                      : Icon(
                          state == PlayerState.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 25,
                        ),
                ),
                if (canSkip)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Next',
                    onPressed: state == PlayerState.loading
                        ? null
                        : () => PlayerService.instance.next(),
                    icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 23),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _artPlaceholder() => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: <Color>[Color(0xFF425B80), Color(0xFF342C56)]),
        ),
        child: Center(child: Icon(Icons.music_note_rounded, color: Colors.white70)),
      );
}

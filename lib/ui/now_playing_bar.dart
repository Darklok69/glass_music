import 'package:flutter/material.dart';

// verify widget names against liquid_glass_widgets 0.24.x; fall back to
// Container with BoxDecoration(color: Colors.white.withOpacity(0.08),
// borderRadius, border: Border.all(color: Colors.white.withOpacity(0.2)))
// if a name differs — glassDecoration() in glass_theme.dart is exactly that
// fallback, ready to use.
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/song.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';

/// Bottom "now playing" bar — visible whenever playback is not stopped.
///
/// Embed it as the last child of the home screen's Column (or at the bottom of
/// a Stack) so it floats above the wallpaper. It listens to
/// [PlayerService.state] (a ValueNotifier<PlayerState>), so it appears,
/// disappears and swaps its play/pause icon by itself — no manual refresh.
class NowPlayingBar extends StatelessWidget {
  const NowPlayingBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerState>(
      valueListenable: PlayerService.instance.state,
      builder: (BuildContext context, PlayerState state, Widget? _) {
        // Hidden while nothing is loaded (state == stopped).
        if (state == PlayerState.stopped) return const SizedBox.shrink();

        final Song? song = PlayerService.instance.currentSong;
        if (song == null) return const SizedBox.shrink();

        // Next/previous only make sense when the queue is non-empty AND holds
        // more than the current song: PlayerService.next()/previous() are
        // deliberate no-ops at the queue ends (no wrap-around), so the buttons
        // are hidden when queue.length <= 1.
        final bool showSkipButtons = PlayerService.instance.queue.length > 1;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: GlassCard(
            // verify against liquid_glass_widgets 0.24.x — see import comment
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // Thin progress indicator intentionally omitted: PlayerService
                  // exposes no position/duration listenables (only `state`).
                  // If ValueListenable<Duration> position and duration are ever
                  // added to PlayerService, put a 2-3px LinearProgressIndicator
                  // here, driven by position.value / duration.value clamped
                  // to 0..1.
                  Row(
                    children: <Widget>[
                      // --- Thumbnail (only when a URL was returned) ---
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(kGlassCornerRadius / 2),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: song.thumbnailUrl.isNotEmpty
                              ? Image.network(
                                  song.thumbnailUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (BuildContext context,
                                          Object error,
                                          StackTrace? stackTrace) =>
                                      const Icon(Icons.music_note,
                                          color: Colors.white70),
                                )
                              : const Icon(Icons.music_note,
                                  color: Colors.white70),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // --- Title / artist (or error hint) ---
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              state == PlayerState.error
                                  ? 'Playback error — tap play to retry'
                                  : song.artists,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.7)),
                            ),
                          ],
                        ),
                      ),
                      // --- Transport controls ---
                      if (showSkipButtons)
                        IconButton(
                          tooltip: 'Previous',
                          icon: const Icon(Icons.skip_previous,
                              color: Colors.white),
                          onPressed: () async =>
                              PlayerService.instance.previous(),
                        ),
                      IconButton(
                        tooltip:
                            state == PlayerState.playing ? 'Pause' : 'Play',
                        icon: state == PlayerState.loading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                state == PlayerState.playing
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: Colors.white,
                              ),
                        onPressed: () async =>
                            PlayerService.instance.toggle(),
                      ),
                      if (showSkipButtons)
                        IconButton(
                          tooltip: 'Next',
                          icon: const Icon(Icons.skip_next,
                              color: Colors.white),
                          onPressed: () async => PlayerService.instance.next(),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

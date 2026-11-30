import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/download_service.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import 'glass_theme.dart';
import 'song_tile.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.onOpenDownloads});

  final VoidCallback onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LibraryService.instance.revision,
      builder: (context, _, __) {
        final liked = LibraryService.instance.likedSongs;
        final recent = LibraryService.instance.recentlyPlayed;

        return CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Your Library',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Downloads',
                          onPressed: onOpenDownloads,
                          icon: const Icon(Icons.download_for_offline_outlined, color: GlassColors.blue),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${liked.length} liked · ${recent.length} recently played',
                      style: const TextStyle(color: GlassColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 22),
                    _sectionHeader('Liked Songs', trailing: '${liked.length}'),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            if (liked.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                sliver: SliverToBoxAdapter(
                  child: _emptyPanel(
                    icon: Icons.favorite_border_rounded,
                    title: 'Your favourites live here',
                    detail: 'Tap the heart beside a track to save it to your library.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _trackRow(
                      liked,
                      index,
                      (selected) => PlayerService.instance.playCollection(liked, index: selected),
                    ),
                    childCount: liked.length,
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  <Widget>[
                    _sectionHeader(
                      'Recently Played',
                      trailing: recent.isNotEmpty
                          ? TextButton(
                              onPressed: LibraryService.instance.clearRecentlyPlayed,
                              child: const Text('Clear'),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
            if (recent.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                sliver: SliverToBoxAdapter(
                  child: _emptyPanel(
                    icon: Icons.history_rounded,
                    title: 'Nothing played yet',
                    detail: 'Tracks you listen to will appear here.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _trackRow(
                      recent,
                      index,
                      (selected) => PlayerService.instance.playCollection(recent, index: selected),
                    ),
                    childCount: recent.length,
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
              sliver: SliverToBoxAdapter(
                child: ValueListenableBuilder<int>(
                  valueListenable: DownloadService.instance.revision,
                  builder: (context, _, __) => InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onOpenDownloads,
                    child: GlassPanel(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: GlassColors.blue.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white.withOpacity(0.20)),
                            ),
                            child: const Icon(Icons.download_done_rounded, color: GlassColors.blue),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text('Offline downloads', style: TextStyle(fontWeight: FontWeight.w700)),
                                SizedBox(height: 3),
                                Text('Listen without a connection', style: TextStyle(color: GlassColors.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Text(
                            '${DownloadService.instance.tracks.length}',
                            style: const TextStyle(color: GlassColors.muted, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded, color: GlassColors.muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        );
      },
    );
  }

  Widget _trackRow(
    List<Song> songs,
    int index,
    Future<void> Function(int index) onPlay,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GlassPanel(
        borderRadius: 17,
        opacity: 0.11,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: SongTile(
          song: songs[index],
          dense: true,
          showLike: true,
          onPlay: () => onPlay(index),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {Object? trailing}) => Row(
        children: <Widget>[
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          if (trailing is String)
            Text(trailing, style: const TextStyle(color: GlassColors.muted, fontSize: 12))
          else if (trailing is Widget)
            trailing,
        ],
      );

  Widget _emptyPanel({
    required IconData icon,
    required String title,
    required String detail,
  }) {
    return GlassPanel(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 30, color: GlassColors.blue),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(detail, style: const TextStyle(color: GlassColors.muted, fontSize: 12, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../services/download_service.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import 'downloads_page.dart';
import 'glass_theme.dart';
import 'library_page.dart';
import 'now_playing_bar.dart';
import 'search_page.dart';
import 'song_tile.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final List<bool> _visitedTabs = <bool>[true, false, false];

  void _selectTab(int tab) {
    if (tab < 0 || tab >= _visitedTabs.length) return;
    if (_tab == tab && _visitedTabs[tab]) return;
    setState(() {
      _tab = tab;
      _visitedTabs[tab] = true;
    });
  }

  void _openDownloads() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, __, ___) => const DownloadsPage(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          RepaintBoundary(
            child: Image.asset(
              'assets/wallpaper.png',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0x22051D3A),
                  Color(0x180D4774),
                  Color(0x9B07162B),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 14, 8),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.13),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: Colors.white.withOpacity(0.18)),
                        ),
                        child: const Icon(Icons.graphic_eq_rounded, color: GlassColors.blue),
                      ),
                      const SizedBox(width: 11),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'GLASS MUSIC',
                              style: TextStyle(
                                fontSize: 13,
                                letterSpacing: 2.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'Your sound, your space',
                              style: TextStyle(color: GlassColors.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Offline downloads',
                        onPressed: _openDownloads,
                        icon: const Icon(Icons.download_for_offline_outlined, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: <Widget>[
                      HomeTab(
                        onSearch: () => _selectTab(1),
                        onOpenLibrary: () => _selectTab(2),
                        onOpenDownloads: _openDownloads,
                      ),
                      _visitedTabs[1] ? const SearchPage() : const SizedBox.shrink(),
                      _visitedTabs[2] ? LibraryPage(onOpenDownloads: _openDownloads) : const SizedBox.shrink(),
                    ],
                  ),
                ),
                const NowPlayingBar(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    borderRadius: 24,
                    blur: 7,
                    liveBlur: true,
                    opacity: 0.12,
                    child: Row(
                      children: <Widget>[
                        _NavItem(
                          icon: Icons.home_rounded,
                          label: 'Home',
                          selected: _tab == 0,
                          onTap: () => _selectTab(0),
                        ),
                        _NavItem(
                          icon: Icons.search_rounded,
                          label: 'Search',
                          selected: _tab == 1,
                          onTap: () => _selectTab(1),
                        ),
                        _NavItem(
                          icon: Icons.library_music_rounded,
                          label: 'Library',
                          selected: _tab == 2,
                          onTap: () => _selectTab(2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white.withOpacity(0.13) : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 21, color: selected ? GlassColors.blue : GlassColors.muted),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : GlassColors.muted,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.onSearch,
    required this.onOpenLibrary,
    required this.onOpenDownloads,
  });

  final VoidCallback onSearch;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LibraryService.instance.revision,
      builder: (context, _, __) {
        final liked = LibraryService.instance.likedSongs;
        final recent = LibraryService.instance.recentlyPlayed;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          children: <Widget>[
            const Text(
              'Made for your mood',
              style: TextStyle(color: GlassColors.muted, fontSize: 13, letterSpacing: 0.5),
            ),
            const SizedBox(height: 6),
            const Text(
              'Find your frequency.',
              style: TextStyle(fontSize: 28, height: 1.12, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            InkWell(
              onTap: onSearch,
              borderRadius: BorderRadius.circular(27),
              child: GlassPanel(
                padding: const EdgeInsets.fromLTRB(20, 19, 16, 19),
                borderRadius: 27,
                blur: 17,
                opacity: 0.15,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Your next favourite',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Search songs, artists and albums',
                            style: TextStyle(color: Colors.white.withOpacity(0.72), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: GlassColors.blue.withOpacity(0.18),
                        border: Border.all(color: Colors.white.withOpacity(0.20)),
                      ),
                      child: const Icon(Icons.search_rounded, color: Colors.white, size: 25),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Expanded(
                  child: _QuickCard(
                    icon: Icons.favorite_rounded,
                    title: 'Liked Songs',
                    detail: '${liked.length} tracks',
                    color: GlassColors.violet,
                    onTap: onOpenLibrary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickCard(
                    icon: Icons.download_done_rounded,
                    title: 'Downloads',
                    detail: '${DownloadService.instance.tracks.length} offline',
                    color: GlassColors.cyan,
                    onTap: onOpenDownloads,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text('Recently played', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    onPressed: onOpenLibrary,
                    child: const Text('See all'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (recent.isEmpty)
              GlassPanel(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.history_rounded, color: GlassColors.blue, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your listening history will show up here after you play a track.',
                        style: TextStyle(color: Colors.white.withOpacity(0.72), fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              )
            else
              GlassPanel(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                child: Column(
                  children: <Widget>[
                    for (var index = 0; index < recent.take(5).length; index++) ...<Widget>[
                      SongTile(
                        song: recent[index],
                        dense: true,
                        showLike: true,
                        onPlay: () => PlayerService.instance.playCollection(recent, index: index),
                      ),
                      if (index + 1 < recent.take(5).length)
                        const Divider(height: 1, indent: 58, color: Color(0x20FFFFFF)),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(21),
      onTap: onTap,
      child: GlassPanel(
        padding: const EdgeInsets.all(14),
        borderRadius: 21,
        blur: 12,
        opacity: 0.12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(detail, style: const TextStyle(color: GlassColors.muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

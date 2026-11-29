import 'package:flutter/material.dart';

// verify widget names against liquid_glass_widgets 0.24.x; fall back to
// Container with BoxDecoration(color: Colors.white.withOpacity(0.08),
// borderRadius, border: Border.all(color: Colors.white.withOpacity(0.2)))
// if a name differs — glassDecoration() in glass_theme.dart is exactly that
// fallback, ready to use.
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/song.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
// YtMusicService is defined in yt_service.dart (file name != class name).
import '../services/yt_service.dart';
import 'glass_theme.dart';

/// Search screen: a glass search field on top and a scrollable list of glass
/// result cards below. main.dart embeds this as `const SearchPage()`.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _queryController = TextEditingController();

  /// Results of the last successful search (empty before the first search).
  List<Song> _results = const <Song>[];

  /// True while a search is in flight (drives the loading spinner).
  bool _isLoading = false;

  /// True after the first submitted search — distinguishes "not searched yet"
  /// from "searched, zero results".
  bool _hasSearched = false;

  /// Non-null when the last search threw; rendered as error text.
  String? _errorMessage;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  /// Submits the current query to YouTube Music via [YtMusicService].
  Future<void> _search() async {
    final String query = _queryController.text.trim();
    if (query.isEmpty || _isLoading) return; // ignore empty / double submits

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _hasSearched = true;
    });

    try {
      final List<Song> songs = await YtMusicService.instance.search(query);
      if (!mounted) return; // page was popped while the search ran
      setState(() {
        _results = songs;
        _isLoading = false;
      });
    } catch (e, st) {
      debugPrint('SearchPage: search for "$query" failed: $e\n$st');
      if (!mounted) return;
      setState(() {
        _results = const <Song>[];
        _errorMessage = 'Search failed: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        // --- Search field inside a glass card ------------------------------
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: GlassCard(
            // GlassCard: verify the widget name against liquid_glass_widgets
            // 0.24.x — see the import comment at the top of this file for the
            // Container/BoxDecoration fallback if the name differs.
            child: TextField(
              controller: _queryController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(), // Enter key submits
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search YouTube Music…',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.55)),
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                suffixIcon: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        tooltip: 'Search',
                        icon:
                            const Icon(Icons.arrow_forward, color: Colors.white),
                        onPressed: _search,
                      ),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
        ),
        // --- Results --------------------------------------------------------
        Expanded(child: _buildBody()),
      ],
    );
  }

  /// Body below the search field: spinner / error / empty-state / result list.
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return _centeredText(
        '$_errorMessage\nEmpty results usually mean outdated yt-dlp/ytmusicapi '
        '— see docs/dependency-checklist.md',
      );
    }
    if (!_hasSearched) {
      return _centeredText('Type a query above and press Enter to search.');
    }
    if (_results.isEmpty) {
      // Empty results usually mean outdated yt-dlp/ytmusicapi — see
      // docs/dependency-checklist.md for the minimum required versions.
      return _centeredText(
        'No results for "${_queryController.text.trim()}". '
        'Empty results usually mean outdated yt-dlp/ytmusicapi — '
        'see docs/dependency-checklist.md',
      );
    }
    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (BuildContext context, int index) =>
          _buildSongCard(_results[index]),
    );
  }

  Widget _centeredText(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withOpacity(0.75)),
        ),
      ),
    );
  }

  /// One glass card per song: thumbnail, title, artists/album, play button.
  Widget _buildSongCard(Song song) {
    // Thumbnail only when the service returned a URL (it may be empty).
    final bool hasThumbnail = song.thumbnailUrl.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: GlassCard(
        // verify against liquid_glass_widgets 0.24.x — see import comment above
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(kGlassCornerRadius / 2),
            child: SizedBox(
              width: 56,
              height: 56,
              child: hasThumbnail
                  ? Image.network(
                      song.thumbnailUrl,
                      fit: BoxFit.cover,
                      // Expired/broken thumbnail URL -> music-note placeholder.
                      errorBuilder: (BuildContext context, Object error,
                              StackTrace? stackTrace) =>
                          const Icon(Icons.music_note, color: Colors.white70),
                    )
                  : const Icon(Icons.music_note, color: Colors.white70),
            ),
          ),
          title: Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            <String>[song.artists, song.album]
                .where((String s) => s.isNotEmpty)
                .join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white.withOpacity(0.7)),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Download button — state comes from DownloadService.revision.
              ValueListenableBuilder<int>(
                valueListenable: DownloadService.instance.revision,
                builder: (BuildContext context, int _, Widget? __) {
                  final bool downloading =
                      DownloadService.instance.isDownloading(song.id);
                  final bool downloaded =
                      DownloadService.instance.isDownloaded(song.id);
                  final double? p = DownloadService.instance.progress[song.id];
                  if (downloading) {
                    return SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        value: p,
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    );
                  }
                  return IconButton(
                    tooltip: downloaded ? 'Downloaded' : 'Download for offline',
                    icon: Icon(
                      downloaded ? Icons.download_done : Icons.download,
                      color: downloaded ? Colors.greenAccent : Colors.white70,
                    ),
                    onPressed: downloaded
                        ? null
                        : () async {
                            await DownloadService.instance.download(song);
                          },
                  );
                },
              ),
              IconButton(
                tooltip: 'Play',
                icon: const Icon(Icons.play_circle_fill,
                    color: Colors.white, size: 36),
                onPressed: () async {
                  // playSong() enqueues the song and starts playback; it
                  // plays the local file when downloaded, else resolves a
                  // fresh stream URL (YouTube URLs expire quickly).
                  await PlayerService.instance.playSong(song);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

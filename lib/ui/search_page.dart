import 'dart:async';

import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/yt_service.dart';
import 'glass_theme.dart';
import 'song_tile.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  List<Song> _results = const <Song>[];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  String _lastQuery = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search([String? value]) async {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty || _loading) return;

    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
      _lastQuery = query;
    });

    try {
      final results = await YtMusicService.instance.search(query, limit: 20);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
      // Prepare the top result while the user is browsing. If they tap it,
      // playback can reuse the already-resolved stream URL.
      if (results.isNotEmpty) {
        unawaited(YtMusicService.instance.prefetchStreamUrl(results.first));
      }
    } catch (error, stack) {
      debugPrint('SearchPage: search failed: $error\n$stack');
      if (!mounted) return;
      setState(() {
        _results = const <Song>[];
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            borderRadius: 18,
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Artists, songs, albums',
                hintStyle: const TextStyle(color: GlassColors.muted),
                prefixIcon: const Icon(Icons.search_rounded, color: GlassColors.blue),
                suffixIcon: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        tooltip: 'Search',
                        onPressed: _search,
                        icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                      ),
                border: InputBorder.none,
              ),
            ),
          ),
        ),
        Expanded(child: _buildResults()),
      ],
    );
  }

  Widget _buildResults() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: GlassColors.blue),
            SizedBox(height: 14),
            Text('Finding your music…', style: TextStyle(color: GlassColors.muted)),
          ],
        ),
      );
    }

    if (_error != null) {
      return _message(
        icon: Icons.cloud_off_rounded,
        title: 'Search could not connect',
        detail: _error!,
        action: FilledButton.tonal(
          onPressed: () => _search(_lastQuery),
          child: const Text('Try again'),
        ),
      );
    }

    if (!_searched) {
      return _message(
        icon: Icons.graphic_eq_rounded,
        title: 'Search your music',
        detail: 'Find tracks, artists and albums. Tap a result to play it.',
      );
    }

    if (_results.isEmpty) {
      return _message(
        icon: Icons.search_off_rounded,
        title: 'No matches found',
        detail: 'Try a different title or artist name.',
        action: TextButton(
          onPressed: () => _search(_lastQuery),
          child: const Text('Search again'),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        indent: 66,
        color: Color(0x20FFFFFF),
      ),
      itemBuilder: (context, index) => SongTile(
        song: _results[index],
        showLike: true,
        showDownload: true,
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String detail,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 42, color: GlassColors.blue.withOpacity(0.9)),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(color: GlassColors.muted, height: 1.45),
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: 18),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

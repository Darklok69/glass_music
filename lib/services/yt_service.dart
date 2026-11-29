import 'package:flutter/foundation.dart';

// Plugin declared in pubspec.yaml (git dep: golanpiyush/yt_flutter_musicapi).
// API verified against the plugin's lib/ source on 2026-11-29:
//   - YtFlutterMusicapi() is a singleton factory
//   - initialize({String? proxy, String country = 'US'}) -> Future<YTMusicResponse<void>>
//   - searchMusic({required String query, int limit, ThumbnailQuality, AudioQuality,
//       bool includeAudioUrl, ...}) -> Future<YTMusicResponse<List<SearchResult>>>
//   - SearchResult fields: title, artists, videoId, duration, year, albumArt, audioUrl
import 'package:yt_flutter_musicapi/yt_flutter_musicapi.dart';
// The plugin's main library only *imports* its models (no re-export), so the
// SearchResult type must be imported from its model file directly.
import 'package:yt_flutter_musicapi/models/searchModel.dart';

import '../models/song.dart';

/// Singleton wrapper around the YtFlutterMusicapi plugin.
///
/// All YouTube Music access (search + stream-URL resolution) goes through
/// here so the rest of the app never touches the plugin directly.
class YtMusicService {
  YtMusicService._();
  static final YtMusicService instance = YtMusicService._();

  final YtFlutterMusicapi _api = YtFlutterMusicapi();

  bool _initialized = false;

  /// Resolved stream URLs are only trusted for ~5 minutes. YouTube expires
  /// them server-side (usually within a few hours), so after the TTL the entry
  /// is stale and the URL must be re-fetched — never cached across sessions.
  static const Duration _streamUrlTtl = Duration(minutes: 5);

  /// videoId -> resolved stream URL + its expiry timestamp.
  final Map<String, _StreamCacheEntry> _streamUrlCache = {};

  /// Warms up the plugin (it embeds a Python runtime with yt-dlp/ytmusicapi).
  Future<void> initialize() async {
    if (_initialized) return;
    final YTMusicResponse<void> resp =
        await _api.initialize(proxy: null, country: 'US');
    if (!resp.success) {
      debugPrint('YtMusicService.initialize failed: ${resp.error}');
    }
    _initialized = true;
  }

  /// Searches YouTube Music, returning up to [limit] songs with audio URLs
  /// included when the backend provides them.
  Future<List<Song>> search(String query, {int limit = 15}) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final YTMusicResponse<List<SearchResult>> resp = await _api.searchMusic(
      query: trimmed,
      limit: limit,
      audioQuality: AudioQuality.veryHigh,
      includeAudioUrl: true,
    );

    if (!resp.success || resp.data == null) {
      debugPrint('YtMusicService.search: failed for "$trimmed": '
          '${resp.error ?? resp.message} '
          '(empty results usually mean outdated yt-dlp/ytmusicapi — '
          'see docs/dependency-checklist.md)');
      return const [];
    }

    final List<Song> songs = resp.data!
        .where((SearchResult r) => r.videoId.isNotEmpty)
        .map((SearchResult r) => Song(
              id: r.videoId,
              title: r.title,
              artists: r.artists,
              album: r.year ?? '', // SearchResult carries year, not album
              thumbnailUrl: r.albumArt ?? '',
              audioUrl: r.audioUrl,
            ))
        .toList(growable: false);

    if (songs.isEmpty) {
      debugPrint('YtMusicService.search: no results for "$trimmed" '
          '(usually means yt-dlp/ytmusicapi too old — '
          'see docs/dependency-checklist.md)');
    }
    return songs;
  }

  /// Returns a FRESH stream URL for [song], safe to hand to the player.
  ///
  /// Stream URLs captured at search time expire, so this re-resolves before
  /// every playback. The in-memory cache only avoids hammering the backend
  /// when resolve is called repeatedly within the ~5-minute TTL (rapid track
  /// changes, pre-buffering); expired entries are never returned.
  Future<String?> resolveStreamUrl(Song song) async {
    _pruneExpiredCacheEntries();

    final _StreamCacheEntry? cached = _streamUrlCache[song.id];
    if (cached != null && !cached.isExpired) {
      return cached.url; // still inside the TTL — fresh enough to play
    }

    // Re-search by "title artist" and pick the entry whose videoId matches.
    final String query = '${song.title} ${song.artists}'.trim();
    if (query.isEmpty) {
      debugPrint('YtMusicService.resolveStreamUrl: '
          'song "${song.id}" has no title/artist to re-search by');
      return null;
    }

    final List<Song> results = await search(query, limit: 15);
    if (results.isEmpty) {
      debugPrint('YtMusicService.resolveStreamUrl: re-search for "$query" '
          'returned nothing');
      return null;
    }

    // Prefer the exact videoId match; fall back to the top hit if the id
    // shifted between searches (re-uploads / different uploads of same song).
    final Song match = results.firstWhere(
      (s) => s.id == song.id,
      orElse: () => results.first,
    );

    final String? url = match.audioUrl;
    if (url == null || url.isEmpty) {
      debugPrint('YtMusicService.resolveStreamUrl: matched videoId '
          '${match.id} but response carried no audioUrl');
      return null;
    }

    // Cache only for the short TTL — the URL expires server-side regardless.
    _streamUrlCache[song.id] = _StreamCacheEntry(
      url: url,
      expiresAt: DateTime.now().add(_streamUrlTtl),
    );
    song.audioUrl = url; // keep the model in sync for the UI
    return url;
  }

  /// Drops entries whose TTL has elapsed, so the cache can't grow unbounded
  /// and stale URLs are never handed out.
  void _pruneExpiredCacheEntries() {
    _streamUrlCache.removeWhere((_, entry) => entry.isExpired);
  }
}

/// One cached stream URL plus the moment it becomes stale.
class _StreamCacheEntry {
  _StreamCacheEntry({required this.url, required this.expiresAt});

  final String url;

  /// After this moment the entry is expired: the URL has likely been revoked
  /// server-side and must be re-resolved, not reused.
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

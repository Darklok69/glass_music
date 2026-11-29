import 'package:flutter/foundation.dart';

// Plugin declared in pubspec.yaml (git dep: golanpiyush/yt_flutter_musicapi).
// NOTE: no Flutter SDK is available in this environment, so the plugin's
// method names below could NOT be compile-checked — verify them against the
// plugin source before building (see TODO(verify) comments).
import 'package:yt_flutter_musicapi/yt_flutter_musicapi.dart';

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
    // TODO(verify): confirm signature — lib/main.dart calls
    // YtFlutterMusicapi().initialize(proxy: null, country: 'US').
    await _api.initialize(proxy: null, country: 'US');
    _initialized = true;
  }

  /// Searches YouTube Music, returning up to [limit] songs with audio URLs
  /// included when the backend provides them.
  Future<List<Song>> search(String query, {int limit = 15}) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    // TODO(verify): searchMusic's return type varies by plugin version (Map
    // or List) — read as dynamic and handled defensively in _extractSongs.
    final dynamic res = await _api.searchMusic(
      query: trimmed,
      limit: limit,
      audioQuality: 'VERY_HIGH',
      includeAudioUrl: true,
    );

    final List<Song> songs = _extractSongs(res)
        .whereType<Map>()
        .map((raw) => Song.fromMap(_normalizeSong(Map<String, dynamic>.from(raw))))
        .where((s) => s.id.isNotEmpty)
        .toList(growable: false);

    // Empty results usually mean the yt-dlp / ytmusicapi versions bundled
    // with the plugin are too old for YouTube's current responses — see
    // docs/dependency-checklist.md for the minimum required versions.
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

    // TODO(verify): if the plugin exposes a single-video stream call (e.g.
    // something like getStreamUrl(videoId: song.id)), prefer that over
    // re-searching. Exact method names must be checked against the plugin
    // source — this file is authored without a Flutter SDK and cannot be
    // compiled here. Until verified: re-search by "title artist" and pick
    // the entry whose videoId matches.
    final String query = '${song.title} ${song.artists}'.trim();
    if (query.isEmpty) {
      debugPrint('YtMusicService.resolveStreamUrl: '
          'song "${song.id}" has no title/artist to re-search by');
      return null;
    }

    final List<Song> results = await search(query, limit: 15);
    if (results.isEmpty) {
      // Empty results usually mean yt-dlp/ytmusicapi too old —
      // see docs/dependency-checklist.md.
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

  /// Defensive extraction of the song list from a plugin response that may be
  /// a Map ({'songs': [...]}) or a bare List, depending on plugin version.
  List<dynamic> _extractSongs(dynamic res) {
    if (res is Map) {
      final dynamic songs = res['songs'];
      if (songs is List) return songs;
      // Some shapes nest one level deeper, e.g. {'result': {'songs': [...]}}.
      for (final key in const ['result', 'data', 'items']) {
        final dynamic inner = res[key];
        if (inner is Map && inner['songs'] is List) {
          return inner['songs'] as List<dynamic>;
        }
      }
      debugPrint('YtMusicService: unexpected Map shape, '
          'keys: ${res.keys.toList()}');
      return const [];
    }
    if (res is List) {
      return res; // bare list == the song list itself
    }
    debugPrint(
        'YtMusicService: unexpected response type: ${res.runtimeType}');
    return const [];
  }

  /// Normalizes plugin-specific key spellings into the canonical keys that
  /// [Song.fromMap] expects, with fallbacks for every field.
  Map<String, dynamic> _normalizeSong(Map<String, dynamic> raw) {
    String? pick(List<String> keys) {
      for (final key in keys) {
        final dynamic value = raw[key];
        if (value != null && value.toString().isNotEmpty) {
          return value.toString();
        }
      }
      return null;
    }

    return <String, dynamic>{
      'id': pick(['id', 'videoId']) ?? '',
      'title': pick(['title', 'name']) ?? '',
      // Kept raw (String or List) — Song.fromMap understands both shapes.
      'artists': raw['artists'] ?? raw['artist'],
      'album': pick(['album', 'albumName']) ?? '',
      'thumbnailUrl': pick(['thumbnailUrl', 'thumb', 'thumbnail']) ?? '',
      'audioUrl': pick(['audioUrl', 'streamUrl', 'url']),
    };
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

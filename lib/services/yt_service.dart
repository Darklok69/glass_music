import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;
import 'package:yt_flutter_musicapi/yt_flutter_musicapi.dart';
import 'package:yt_flutter_musicapi/yt_flutter_musicapi_platform_interface.dart';

import '../models/song.dart';

class _CachedStreamUrl {
  const _CachedStreamUrl(this.url, this.expiresAt);

  final String url;
  final DateTime expiresAt;
}

/// The app's only entry point to YouTube Music search and stream resolution.
/// Search stays metadata-only. Stream URLs are resolved in the background,
/// reused within this app session, and never written to persistent storage.
class YtMusicService {
  YtMusicService._();
  static final YtMusicService instance = YtMusicService._();

  final YtFlutterMusicapi _api = YtFlutterMusicapi();
  final yt.YoutubeExplode _desktopApi = yt.YoutubeExplode();

  bool get _useDesktopBackend =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  Future<void>? _initializeFuture;
  bool _initialized = false;
  bool _backendReady = false;

  final Map<String, _CachedStreamUrl> _streamCache = <String, _CachedStreamUrl>{};
  final Map<String, Future<String?>> _fastRequests = <String, Future<String?>>{};

  String? lastError;
  bool get isInitialized => _initialized;
  bool get isBackendReady => _backendReady;

  static const int _readyAttempts = 30;
  static const Duration _readyRetryDelay = Duration(milliseconds: 800);
  static const Duration _streamCacheLifetime = Duration(minutes: 25);
  static const int _maxCachedStreams = 24;

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializeFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    if (_useDesktopBackend) {
      _initialized = true;
      lastError = null;
      return;
    }
    try {
      final response = await _api.initialize(proxy: null, country: 'US');
      if (!response.success) {
        throw StateError(response.error ?? response.message ?? 'YouTube Music initialization failed');
      }
      // The upstream plugin acknowledges this before Python has finished
      // starting. _backendReady is set only after a real search succeeds.
      _initialized = true;
      lastError = null;
    } catch (error) {
      _initializeFuture = null;
      lastError = error.toString();
      rethrow;
    }
  }

  Future<List<Song>> search(String query, {int limit = 20}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <Song>[];

    await initialize();
    if (_useDesktopBackend) {
      try {
        final results = await _desktopApi.search.search(
          trimmed,
          filter: yt.TypeFilters.video,
        );
        final songs = results.take(limit).map((video) {
          return Song(
            id: video.id.value,
            title: video.title,
            artists: video.author,
            album: '',
            thumbnailUrl: video.thumbnails.highResUrl,
            duration: video.duration?.toString(),
          );
        }).where((song) => song.id.isNotEmpty && song.title.isNotEmpty).toList(
          growable: false,
        );
        _backendReady = true;
        lastError = null;
        return songs;
      } catch (error) {
        _backendReady = false;
        lastError = error.toString();
        rethrow;
      }
    }
    Object? lastFailure;

    for (var attempt = 0; attempt < _readyAttempts; attempt++) {
      try {
        final response = await YtFlutterMusicapiPlatform.instance.searchMusic(
          query: trimmed,
          limit: limit,
          thumbQuality: 'HIGH',
          audioQuality: 'HIGH',
          includeAudioUrl: false,
          includeAlbumArt: true,
        );

        if (response['success'] == true) {
          final dynamic rawData = response['data'] ?? response['results'] ?? const [];
          if (rawData is! List) {
            throw FormatException('Unexpected YouTube Music response: data was ${rawData.runtimeType}');
          }

          final songs = rawData
              .whereType<Map>()
              .map((item) => Song.fromMap(Map<String, dynamic>.from(item)))
              .where((song) => song.id.isNotEmpty && song.title.isNotEmpty)
              .toList(growable: false);

          _backendReady = true;
          lastError = null;
          return songs;
        }

        final message = (response['error'] ?? response['message'] ?? 'YouTube Music search failed').toString();
        lastFailure = StateError(message);
        if (!_isBackendStarting(message)) {
          lastError = message;
          throw StateError(message);
        }
      } catch (error) {
        lastFailure = error;
        if (!_isBackendStarting(error.toString())) {
          lastError = error.toString();
          rethrow;
        }
      }

      if (attempt + 1 < _readyAttempts) {
        await Future<void>.delayed(_readyRetryDelay);
      }
    }

    _backendReady = false;
    lastError = 'YouTube Music is still starting or could not connect. ${lastFailure ?? ''}'.trim();
    throw StateError(lastError!);
  }

  /// Start resolving the first visible result while the user is choosing.
  /// This is deliberately limited to the fast, exact-ID resolver.
  Future<void> prefetchStreamUrl(Song song) async {
    if (_useDesktopBackend) return;
    if (song.id.isEmpty || !_backendReady || _readCachedUrl(song) != null) return;
    await _requestFastUrl(song);
  }

  Future<String?> resolveStreamUrl(Song song) async {
    if (song.id.isEmpty) {
      throw ArgumentError.value(song.id, 'song.id', 'A YouTube video ID is required');
    }

    final cached = _readCachedUrl(song);
    if (cached != null) return cached;

    await initialize();
    if (_useDesktopBackend) {
      try {
        final manifest = await _desktopApi.videos.streamsClient.getManifest(song.id);
        final streams = manifest.audioOnly;
        if (streams.isEmpty) {
          throw StateError('No audio-only stream is available for this video.');
        }
        final url = streams.withHighestBitrate().url.toString();
        if (url.isEmpty) {
          throw StateError('The video did not return a playable audio URL.');
        }
        song.audioUrl = url;
        _rememberUrl(song.id, url);
        _backendReady = true;
        lastError = null;
        return url;
      } catch (error) {
        lastError = 'Windows stream lookup failed: $error';
        rethrow;
      }
    }

    // Try the exact video ID first. For a cold Library launch, the plugin may
    // still be creating its Python searcher; retry that cheap readiness error
    // briefly before doing any additional metadata request.
    var fastUrl = await _requestFastUrl(song);
    if (fastUrl != null) return fastUrl;

    var fastFailure = lastError ?? 'Fast stream lookup returned no URL';
    if (!_backendReady && _isBackendStarting(fastFailure)) {
      for (var attempt = 0; attempt < 12; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        fastUrl = await _requestFastUrl(song);
        if (fastUrl != null) return fastUrl;
        fastFailure = lastError ?? fastFailure;
        if (!_isBackendStarting(fastFailure)) break;
      }

      if (!_backendReady && _isBackendStarting(fastFailure)) {
        final query = '${song.title} ${song.artists}'.trim();
        if (query.isNotEmpty) {
          await search(query, limit: 1);
          fastUrl = await _requestFastUrl(song);
          if (fastUrl != null) return fastUrl;
          fastFailure = lastError ?? fastFailure;
        }
      }
    }

    // Do not turn a timed-out fast lookup into two consecutive long waits.
    if (fastFailure.toLowerCase().contains('timeout')) {
      lastError = 'Audio stream lookup timed out. Please try again on a stable connection. $fastFailure';
      throw StateError(lastError!);
    }

    // The flexible extractor is a last resort for formats the fast resolver
    // cannot handle. It is still tied to the selected video ID.
    try {
      final fallback = await _api.getAudioUrlFlexible(
        videoId: song.id,
        audioQuality: AudioQuality.high,
      );
      final url = fallback.data?.audioUrl?.trim();
      if (fallback.success && fallback.data?.success == true && url != null && url.isNotEmpty) {
        song.audioUrl = url;
        _rememberUrl(song.id, url);
        lastError = null;
        return url;
      }

      final details = fallback.data?.error ??
          fallback.error ??
          fallback.data?.message ??
          fallback.message ??
          'No audio URL was returned';
      lastError = 'Stream lookup failed: $details (fast lookup: $fastFailure)';
      throw StateError(lastError!);
    } catch (error) {
      lastError = 'Unable to resolve audio for "${song.title}": $error';
      rethrow;
    }
  }

  Future<String?> _requestFastUrl(Song song) {
    final cached = _readCachedUrl(song);
    if (cached != null) return Future<String?>.value(cached);

    final existing = _fastRequests[song.id];
    if (existing != null) return existing;

    late final Future<String?> request;
    request = _fetchFastUrl(song).whenComplete(() {
      if (identical(_fastRequests[song.id], request)) {
        _fastRequests.remove(song.id);
      }
    });
    _fastRequests[song.id] = request;
    return request;
  }

  Future<String?> _fetchFastUrl(Song song) async {
    try {
      final fast = await _api.getAudioUrlFast(videoId: song.id);
      final url = fast.data?.trim();
      if (fast.success && url != null && url.isNotEmpty) {
        song.audioUrl = url;
        _rememberUrl(song.id, url);
        lastError = null;
        return url;
      }
      lastError = fast.error ?? fast.message ?? 'Fast stream lookup returned no URL';
      return null;
    } catch (error) {
      lastError = error.toString();
      return null;
    }
  }

  String? _readCachedUrl(Song song) {
    final cached = _streamCache[song.id];
    if (cached == null) return null;
    if (!cached.expiresAt.isAfter(DateTime.now())) {
      _streamCache.remove(song.id);
      return null;
    }
    song.audioUrl = cached.url;
    return cached.url;
  }

  void _rememberUrl(String videoId, String url) {
    _streamCache.remove(videoId);
    _streamCache[videoId] = _CachedStreamUrl(
      url,
      DateTime.now().add(_streamCacheLifetime),
    );
    while (_streamCache.length > _maxCachedStreams) {
      _streamCache.remove(_streamCache.keys.first);
    }
  }

  bool _isBackendStarting(String message) {
    final text = message.toLowerCase();
    return text.contains('not initialized') ||
        text.contains('not initialize') ||
        text.contains('initializing') ||
        text.contains('music searcher') ||
        text.contains('python runtime') ||
        text.contains('python is not started') ||
        text.contains('module not loaded');
  }
}

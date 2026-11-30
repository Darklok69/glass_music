import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:yt_flutter_musicapi/yt_flutter_musicapi.dart';
import 'package:yt_flutter_musicapi/yt_flutter_musicapi_platform_interface.dart';

import '../models/song.dart';

/// The app's only entry point to YouTube Music search and stream resolution.
///
/// Important: the upstream Android plugin acknowledges initialize() before
/// its Python/Chaquopy runtime has finished starting. Search therefore retries
/// the specific "not initialized" response instead of reporting an empty
/// library. Search also requests metadata only; audio extraction happens for
/// one selected video ID when the user presses Play.
class YtMusicService {
  YtMusicService._();
  static final YtMusicService instance = YtMusicService._();

  final YtFlutterMusicapi _api = YtFlutterMusicapi();

  Future<void>? _initializeFuture;
  bool _initialized = false;
  bool _backendReady = false;

  String? lastError;
  bool get isInitialized => _initialized;
  bool get isBackendReady => _backendReady;

  static const int _readyAttempts = 30;
  static const Duration _readyRetryDelay = Duration(milliseconds: 800);

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializeFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    try {
      final response = await _api.initialize(proxy: null, country: 'US');
      if (!response.success) {
        throw StateError(response.error ?? response.message ?? 'YouTube Music initialization failed');
      }

      // The plugin currently returns success immediately and initializes
      // Python in the background. This flag means the start request was sent,
      // not that the backend is already ready.
      _initialized = true;
      lastError = null;
    } catch (error) {
      _initializeFuture = null;
      lastError = error.toString();
      rethrow;
    }
  }

  /// Search metadata only. Stream URL extraction is deferred until playback.
  Future<List<Song>> search(String query, {int limit = 20}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <Song>[];

    await initialize();
    Object? lastFailure;

    for (var attempt = 0; attempt < _readyAttempts; attempt++) {
      try {
        final response = await YtFlutterMusicapiPlatform.instance.searchMusic(
          query: trimmed,
          limit: limit,
          thumbQuality: 'VERY_HIGH',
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

  /// Resolve audio for this exact YouTube video ID. Never substitute a
  /// different search result when the original video is unavailable.
  Future<String?> resolveStreamUrl(Song song) async {
    if (song.id.isEmpty) {
      throw ArgumentError.value(song.id, 'song.id', 'A YouTube video ID is required');
    }

    await initialize();

    // If playback starts directly from the saved library after a cold launch,
    // let the Python backend finish starting before requesting the URL.
    if (!_backendReady) {
      final query = '${song.title} ${song.artists}'.trim();
      if (query.isNotEmpty) {
        await search(query, limit: 1);
      }
    }

    Object? fastFailure;
    try {
      final fast = await _api.getAudioUrlFast(videoId: song.id);
      final url = fast.data?.trim();
      if (fast.success && url != null && url.isNotEmpty) {
        song.audioUrl = url;
        lastError = null;
        return url;
      }
      fastFailure = StateError(fast.error ?? fast.message ?? 'Fast stream lookup returned no URL');
    } catch (error) {
      fastFailure = error;
    }

    // The plugin's flexible resolver has a longer timeout and retry/quality
    // fallbacks. Supplying videoId keeps the request tied to the chosen song.
    try {
      final fallback = await _api.getAudioUrlFlexible(
        videoId: song.id,
        audioQuality: AudioQuality.high,
      );
      final url = fallback.data?.audioUrl?.trim();
      if (fallback.success && fallback.data?.success == true && url != null && url.isNotEmpty) {
        song.audioUrl = url;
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

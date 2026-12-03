// PlayerService — singleton playback facade for Glass Music.
//
// Wraps the advanced_music_player plugin (background playback via an
// Android MediaSessionService / Media3 foreground service) and the local
// YtMusicService that resolves fresh YouTube stream URLs.
//
// UI reads [state] (a ValueNotifier) to reflect playback status and calls
// [playSong] / [toggle] / [seek] / [next] / [previous].

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;

import 'package:advanced_music_player/advanced_music_player.dart';

import '../models/song.dart';
import 'download_service.dart';
import 'library_service.dart';
import 'yt_service.dart';

/// Playback status surfaced to the UI via [PlayerService.state].
enum PlayerState { stopped, loading, playing, paused, error }

class PlayerService {
  PlayerService._();

  static final PlayerService instance = PlayerService._();

  /// Current playback status — the UI listens to this notifier.
  final ValueNotifier<PlayerState> state = ValueNotifier(PlayerState.stopped);

  /// The last error that occurred during playback (URL resolution or the
  /// player plugin call); null when the last operation succeeded.
  Object? lastError;

  // --- Simple queue ---------------------------------------------------------

  final List<Song> _queue = <Song>[];
  int _currentIndex = -1;

  /// Unmodifiable view of the play queue.
  List<Song> get queue => List.unmodifiable(_queue);

  /// Index of the song currently loaded in the player, or -1 when empty.
  int get currentIndex => _currentIndex;

  /// The song currently loaded in the player, or null if the queue is empty.
  Song? get currentSong =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;

  /// The underlying plugin player. NOTE: the exact AdvancedMusicPlayer API
  /// may differ from the calls below — verify every method name/signature
  /// against the plugin (advanced_music_player ^0.0.2) before building.
  /// The plugin runs a MediaSessionService (Media3) as a foreground service
  /// on Android, which is why FOREGROUND_SERVICE_MEDIA_PLAYBACK is declared
  /// in android/app/src/main/AndroidManifest.xml (the service itself is
  /// declared by the plugin and merged in by the manifest merger).
  final AdvancedMusicPlayer _player = AdvancedMusicPlayer();
  final ja.AudioPlayer _desktopPlayer = ja.AudioPlayer();

  bool get _useDesktopPlayer =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  bool _initialized = false;
  Future<void>? _initializeFuture;

  /// Shared one-time setup. Playback also awaits this in case the user taps
  /// before background app initialization has completed.
  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializeFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    try {
      if (_useDesktopPlayer) {
        _desktopPlayer.playerStateStream.listen((playerState) {
          if (playerState.processingState == ja.ProcessingState.completed) {
            state.value = PlayerState.stopped;
          } else if (playerState.playing) {
            state.value = PlayerState.playing;
          } else if (state.value == PlayerState.playing) {
            state.value = PlayerState.paused;
          }
        });
        _initialized = true;
        state.value = PlayerState.stopped;
        debugPrint('PlayerService: initialized Windows audio player');
        return;
      }
      await _player.initialize();
      _initialized = true;
      state.value = PlayerState.stopped;
      debugPrint('PlayerService: initialized');
    } catch (_) {
      _initializeFuture = null;
      rethrow;
    }
  }

  /// Enqueues [song] at the end of the queue and starts playing it.
  Future<void> playSong(Song song, {bool addToQueue = false}) async {
    if (addToQueue && _queue.isNotEmpty) {
      _queue.add(song);
      await _playAt(_queue.length - 1);
      return;
    }
    _queue
      ..clear()
      ..add(song);
    await _playAt(0);
  }

  /// Plays a collection in order, starting at [index].
  Future<void> playCollection(List<Song> songs, {int index = 0}) async {
    if (songs.isEmpty || index < 0 || index >= songs.length) return;
    _queue
      ..clear()
      ..addAll(songs);
    await _playAt(index);
  }

  /// Advances to the next queued song, if any (no wrap-around at the end).
  Future<void> next() async {
    if (_currentIndex < _queue.length - 1) {
      await _playAt(_currentIndex + 1);
    }
  }

  /// Goes back to the previous queued song, if any (no wrap-around).
  Future<void> previous() async {
    if (_currentIndex > 0) {
      await _playAt(_currentIndex - 1);
    }
  }

  /// Toggles between playing and paused; resumes playback from [stopped] or
  /// [error] by replaying the current queue entry.
  Future<void> toggle() async {
    switch (state.value) {
      case PlayerState.playing:
        try {
          if (_useDesktopPlayer) {
            await _desktopPlayer.pause();
          } else {
            await _player.pause();
          }
          state.value = PlayerState.paused;
        } catch (e, st) {
          _handleError(e, st, 'pause');
        }
      case PlayerState.paused:
        try {
          if (_useDesktopPlayer) {
            unawaited(_desktopPlayer.play());
          } else {
            // advanced_music_player 0.0.2 uses play() to resume.
            await _player.play();
          }
          state.value = PlayerState.playing;
        } catch (e, st) {
          _handleError(e, st, 'play (resume)');
        }
      case PlayerState.stopped:
      case PlayerState.error:
        if (_queue.isNotEmpty) {
          await _playAt(_currentIndex < 0 ? 0 : _currentIndex);
        }
      case PlayerState.loading:
        break; // ignore toggles while a stream is resolving
    }
  }

  /// Seeks the current playback position.
  Future<void> seek(Duration position) async {
    try {
      if (_useDesktopPlayer) {
        await _desktopPlayer.seek(position);
      } else {
        await _player.seek(position);
      }
    } catch (e, st) {
      _handleError(e, st, 'seek');
    }
  }

  // --- Internals ------------------------------------------------------------

  /// Loads the queue entry at [index] and starts playback.
  Future<void> _playAt(int index) async {
    if (index < 0 || index >= _queue.length) return;
    final Song song = _queue[index];
    _currentIndex = index;
    state.value = PlayerState.loading;
    try {
      await initialize();

      // Offline first: if this song was downloaded, play the local file and
      // skip the network entirely.
      final String? localPath = DownloadService.instance.localPathFor(song);
      String url;
      if (localPath != null) {
        url = Uri.file(localPath).toString(); // file:///... URI
        debugPrint('PlayerService: playing local file $localPath');
      } else {
        // YouTube stream URLs expire (usually within a few hours), so a fresh
        // URL must be resolved for EVERY playback — never cache them.
        final String? resolved =
            await YtMusicService.instance.resolveStreamUrl(song);
        if (resolved == null || resolved.isEmpty) {
          throw StateError('no stream URL resolved for "${song.title}"');
        }
        url = resolved;
      }

      if (_useDesktopPlayer) {
        if (localPath != null) {
          await _desktopPlayer.setFilePath(localPath);
        } else {
          await _desktopPlayer.setUrl(url);
        }
        unawaited(_desktopPlayer.play());
      } else {
        // Android background playback remains on the existing Media3 plugin.
        await _player.playUrl(url, title: song.title, artist: song.artists);
      }

      lastError = null;
      state.value = PlayerState.playing;

      // Prepare the next queued track while this one is playing.
      final nextIndex = _currentIndex + 1;
      if (nextIndex < _queue.length) {
        final nextSong = _queue[nextIndex];
        if (DownloadService.instance.localPathFor(nextSong) == null) {
          unawaited(YtMusicService.instance.prefetchStreamUrl(nextSong));
        }
      }

      try {
        await LibraryService.instance.recordPlayed(song);
      } catch (libraryError) {
        debugPrint('PlayerService: playback started, but library history could not be saved: $libraryError');
      }
    } catch (e, st) {
      _handleError(e, st, 'play "${song.title}"');
    }
  }

  /// Stores the error, flags [PlayerState.error] and logs it.
  void _handleError(Object e, StackTrace st, String what) {
    lastError = e;
    state.value = PlayerState.error;
    debugPrint('PlayerService: failed to $what: $e\n$st');
  }
}

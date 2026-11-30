import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

/// Persistent personal music library: liked songs and recently played tracks.
///
/// Only stable metadata is written to disk. Expiring YouTube stream URLs are
/// intentionally never persisted.
class LibraryService {
  LibraryService._();
  static final LibraryService instance = LibraryService._();

  static const _fileName = 'music_library.json';
  static const _maxRecent = 40;

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final Map<String, Song> _liked = <String, Song>{};
  final List<Song> _recent = <Song>[];

  File? _file;
  Future<void>? _initFuture;

  bool get isInitialized => _file != null;
  List<Song> get likedSongs => List<Song>.unmodifiable(_liked.values);
  List<Song> get recentlyPlayed => List<Song>.unmodifiable(_recent);

  bool isLiked(String songId) => _liked.containsKey(songId);

  Future<void> initialize() {
    return _initFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      _file = File('${directory.path}/$_fileName');

      if (await _file!.exists()) {
        final decoded = jsonDecode(await _file!.readAsString());
        if (decoded is Map) {
          final liked = decoded['liked'];
          if (liked is List) {
            for (final item in liked.whereType<Map>()) {
              final song = Song.fromMap(Map<String, dynamic>.from(item));
              if (song.id.isNotEmpty) _liked[song.id] = song;
            }
          }
          final recent = decoded['recent'];
          if (recent is List) {
            for (final item in recent.whereType<Map>()) {
              final song = Song.fromMap(Map<String, dynamic>.from(item));
              if (song.id.isNotEmpty && !_recent.any((s) => s.id == song.id)) {
                _recent.add(song);
              }
            }
          }
        }
      }
      _bump();
    } catch (error) {
      _file = null;
      _initFuture = null;
      debugPrint('LibraryService: could not load library: $error');
      rethrow;
    }
  }

  Future<void> toggleLiked(Song song) async {
    await initialize();
    if (song.id.isEmpty) return;
    if (_liked.remove(song.id) == null) {
      _liked[song.id] = _copy(song);
    }
    await _save();
    _bump();
  }

  Future<void> setLiked(Song song, bool liked) async {
    await initialize();
    if (song.id.isEmpty) return;
    if (liked) {
      _liked[song.id] = _copy(song);
    } else {
      _liked.remove(song.id);
    }
    await _save();
    _bump();
  }

  Future<void> recordPlayed(Song song) async {
    await initialize();
    if (song.id.isEmpty) return;
    _recent.removeWhere((item) => item.id == song.id);
    _recent.insert(0, _copy(song));
    if (_recent.length > _maxRecent) {
      _recent.removeRange(_maxRecent, _recent.length);
    }

    // Keep liked metadata fresh (duration/thumbnail may improve after search).
    if (_liked.containsKey(song.id)) {
      _liked[song.id] = _copy(song);
    }
    await _save();
    _bump();
  }

  Future<void> clearRecentlyPlayed() async {
    await initialize();
    _recent.clear();
    await _save();
    _bump();
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null) throw StateError('Library has not been initialized');
    final payload = <String, dynamic>{
      'version': 1,
      'liked': _liked.values.map((song) => song.toMap()).toList(),
      'recent': _recent.map((song) => song.toMap()).toList(),
    };
    await file.writeAsString(jsonEncode(payload), flush: true);
  }

  Song _copy(Song song) => Song.fromMap(song.toMap());

  void _bump() => revision.value++;
}

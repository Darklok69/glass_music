// DownloadService — offline downloads for Glass Music.
//
// Downloads the resolved YouTube audio stream to the app-private documents
// directory (no storage permission needed on Android 11 / scoped storage),
// keeps a manifest.json of downloaded tracks, and exposes progress to the UI.
//
// PlayerService checks [localPathFor] before streaming, so a downloaded song
// plays offline.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';
import 'yt_service.dart';

/// One entry in downloads/manifest.json.
class DownloadedTrack {
  DownloadedTrack({
    required this.song,
    required this.fileName,
    required this.sizeBytes,
    required this.downloadedAt,
  });

  final Song song;
  final String fileName;
  final int sizeBytes;
  final DateTime downloadedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': song.id,
        'title': song.title,
        'artists': song.artists,
        'album': song.album,
        'thumbnailUrl': song.thumbnailUrl,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        'downloadedAt': downloadedAt.toIso8601String(),
      };

  factory DownloadedTrack.fromMap(Map<String, dynamic> m) {
    return DownloadedTrack(
      song: Song(
        id: m['id']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        artists: m['artists']?.toString() ?? '',
        album: m['album']?.toString() ?? '',
        thumbnailUrl: m['thumbnailUrl']?.toString() ?? '',
      ),
      fileName: m['fileName']?.toString() ?? '',
      sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
      downloadedAt: DateTime.tryParse(m['downloadedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class DownloadService {
  DownloadService._();
  static final DownloadService instance = DownloadService._();

  static const String _dirName = 'downloads';
  static const String _manifestName = 'manifest.json';

  Directory? _dir;
  final Map<String, DownloadedTrack> _tracks = {}; // videoId -> track
  final Map<String, double> _progress = {}; // videoId -> 0..1
  final Set<String> _inFlight = {};

  /// UI listens to this: any change (progress tick, add, delete) fires it.
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// videoId -> progress 0..1 (only while downloading).
  Map<String, double> get progress => Map.unmodifiable(_progress);

  bool isDownloading(String songId) => _inFlight.contains(songId);

  bool isDownloaded(String songId) =>
      _tracks.containsKey(songId) &&
      _tracks[songId]!.fileName.isNotEmpty &&
      _fileFor(_tracks[songId]!).existsSync();

  /// Absolute path of the downloaded file for [song], or null.
  String? localPathFor(Song song) {
    final DownloadedTrack? t = _tracks[song.id];
    if (t == null) return null;
    final File f = _fileFor(t);
    return f.existsSync() ? f.path : null;
  }

  /// All downloaded tracks (manifest order).
  List<DownloadedTrack> get tracks => List.unmodifiable(_tracks.values);

  File _fileFor(DownloadedTrack t) =>
      File('${_dir!.path}/$t.fileName'.replaceAll('/$t.fileName', '/${t.fileName}'));

  Future<void> initialize() async {
    if (_dir != null) return;
    final Directory docs = await getApplicationDocumentsDirectory();
    _dir = Directory('${docs.path}/$_dirName');
    if (!await _dir!.exists()) {
      await _dir!.create(recursive: true);
    }
    await _loadManifest();
    // Drop manifest entries whose file vanished (user cleared app data, etc.).
    final List<String> stale = <String>[];
    for (final MapEntry<String, DownloadedTrack> e in _tracks.entries) {
      if (!File('${_dir!.path}/${e.value.fileName}').existsSync()) {
        stale.add(e.key);
      }
    }
    if (stale.isNotEmpty) {
      for (final String id in stale) {
        _tracks.remove(id);
      }
      await _saveManifest();
    }
    debugPrint('DownloadService: ${_tracks.length} downloaded tracks');
  }

  Future<void> _loadManifest() async {
    final File f = File('${_dir!.path}/$_manifestName');
    if (!await f.exists()) return;
    try {
      final dynamic raw = jsonDecode(await f.readAsString());
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map<String, dynamic>) {
            final DownloadedTrack t = DownloadedTrack.fromMap(item);
            if (t.song.id.isNotEmpty) _tracks[t.song.id] = t;
          }
        }
      }
    } catch (e, st) {
      debugPrint('DownloadService: manifest parse failed: $e\n$st');
    }
  }

  Future<void> _saveManifest() async {
    final File f = File('${_dir!.path}/$_manifestName');
    final List<Map<String, dynamic>> data =
        _tracks.values.map((t) => t.toMap()).toList();
    await f.writeAsString(jsonEncode(data));
  }

  /// Sanitize a videoId into a safe file base name.
  String _safeName(String id) =>
      id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  /// Downloads [song]'s audio stream to disk. [onProgress] gets 0..1 ticks.
  /// Returns the local file path, or null on failure.
  Future<String?> download(Song song, {void Function(double)? onProgress}) async {
    await initialize();
    if (song.id.isEmpty) return null;
    if (_inFlight.contains(song.id)) return null; // already downloading
    if (isDownloaded(song.id)) return localPathFor(song); // already done

    _inFlight.add(song.id);
    _progress[song.id] = 0;
    _bump();
    try {
      // Fresh stream URL — YouTube URLs expire, never reuse a stale one.
      final String? url = await YtMusicService.instance.resolveStreamUrl(song);
      if (url == null || url.isEmpty) {
        debugPrint('DownloadService: no stream URL for "${song.title}"');
        return null;
      }

      final String ext = _extFromUrl(url);
      final String fileName = '${_safeName(song.id)}$ext';
      final File out = File('${_dir!.path}/$fileName');
      final IOSink sink = out.openWrite();

      final http.Client client = http.Client();
      try {
        final http.StreamedResponse resp =
            await client.send(http.Request('GET', Uri.parse(url)));
        if (resp.statusCode != 200) {
          debugPrint('DownloadService: HTTP ${resp.statusCode} for $url');
          await sink.close();
          await out.delete().catchError((_) => out);
          return null;
        }
        final int total = resp.contentLength ?? -1;
        int received = 0;
        await for (final List<int> chunk in resp.stream) {
          sink.add(chunk);
          received += chunk.length;
          final double p = total > 0 ? received / total : 0;
          _progress[song.id] = p.clamp(0, 1);
          onProgress?.call(_progress[song.id]!);
          _bump();
        }
        await sink.flush();
        await sink.close();

        _tracks[song.id] = DownloadedTrack(
          song: song,
          fileName: fileName,
          sizeBytes: received,
          downloadedAt: DateTime.now(),
        );
        await _saveManifest();
        return out.path;
      } finally {
        client.close();
      }
    } catch (e, st) {
      debugPrint('DownloadService: download of "${song.title}" failed: $e\n$st');
      return null;
    } finally {
      _inFlight.remove(song.id);
      _progress.remove(song.id);
      _bump();
    }
  }

  /// Deletes the downloaded file + manifest entry. Returns true on success.
  Future<bool> deleteDownload(Song song) async {
    await initialize();
    final DownloadedTrack? t = _tracks.remove(song.id);
    if (t == null) return false;
    try {
      final File f = File('${_dir!.path}/${t.fileName}');
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('DownloadService: delete failed: $e');
    }
    await _saveManifest();
    _bump();
    return true;
  }

  /// Best-effort extension from the stream URL's mime= query param.
  String _extFromUrl(String url) {
    final RegExp mime = RegExp(r'[?&]mime=([^&]+)');
    final RegExpMatch? m = mime.firstMatch(url);
    if (m != null) {
      final String mimeType = Uri.decodeComponent(m.group(1)!).toLowerCase();
      if (mimeType.contains('webm')) return '.webm';
      if (mimeType.contains('mp4') || mimeType.contains('m4a')) return '.m4a';
      if (mimeType.contains('ogg') || mimeType.contains('opus')) return '.opus';
      if (mimeType.contains('mpeg') || mimeType.contains('mp3')) return '.mp3';
    }
    return '.m4a'; // most common for YouTube audio-only streams
  }

  void _bump() => revision.value++;
}

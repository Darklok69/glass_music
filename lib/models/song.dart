/// Data model for a single track returned by YouTube Music search.
///
/// [audioUrl] is the only mutable field on purpose: search responses may
/// include a stream URL, but those URLs expire within hours, so the service
/// re-resolves a fresh one right before playback and stores it back here.
class Song {
  final String id;
  final String title;
  final String artists;
  final String album;
  final String thumbnailUrl;

  /// Direct stream URL if the response included one. May already be stale —
  /// always go through YtMusicService.resolveStreamUrl before playback.
  String? audioUrl;

  Song({
    required this.id,
    required this.title,
    required this.artists,
    required this.album,
    required this.thumbnailUrl,
    this.audioUrl,
  });

  /// Tolerant factory: never throws on missing or unexpectedly-typed keys —
  /// anything absent just becomes an empty string (null for [audioUrl]).
  factory Song.fromMap(Map<String, dynamic> map) {
    String? firstString(List<String> keys) {
      for (final key in keys) {
        final dynamic value = map[key];
        if (value != null && value.toString().isNotEmpty) {
          return value.toString();
        }
      }
      return null;
    }

    // Artists arrive either as "A, B" (String) or as a list of {name: ...}
    // objects depending on the response shape — handle both.
    String artists = '';
    final dynamic rawArtists = map['artists'] ?? map['artist'];
    if (rawArtists is List) {
      artists = rawArtists
          .map((a) => a is Map ? (a['name'] ?? a['id'] ?? '') : a)
          .map((a) => a.toString())
          .where((s) => s.isNotEmpty)
          .join(', ');
    } else if (rawArtists != null) {
      artists = rawArtists.toString();
    }

    return Song(
      id: firstString(['id', 'videoId']) ?? '',
      title: firstString(['title', 'name']) ?? '',
      artists: artists,
      album: firstString(['album', 'albumName']) ?? '',
      thumbnailUrl: firstString(['thumbnailUrl', 'thumb', 'thumbnail']) ?? '',
      audioUrl: firstString(['audioUrl', 'streamUrl', 'url']),
    );
  }

  @override
  String toString() {
    // Don't dump the long, expiring stream URL into logs — presence only.
    return 'Song(id: $id, title: $title, artists: $artists, album: $album, '
        'thumbnailUrl: $thumbnailUrl, '
        'audioUrl: ${audioUrl == null ? 'null' : '<set>'})';
  }
}

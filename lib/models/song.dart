/// A YouTube Music track or a locally downloaded track.
class Song {
  final String id;
  final String title;
  final String artists;
  final String album;
  final String thumbnailUrl;
  final String? duration;

  /// A short-lived stream URL. Never persist this between app sessions.
  String? audioUrl;

  Song({
    required this.id,
    required this.title,
    required this.artists,
    required this.album,
    required this.thumbnailUrl,
    this.duration,
    this.audioUrl,
  });

  factory Song.fromMap(Map<String, dynamic> map) {
    String value(List<String> keys, {String fallback = ''}) {
      for (final key in keys) {
        final raw = map[key];
        if (raw != null && raw.toString().trim().isNotEmpty) {
          return raw.toString();
        }
      }
      return fallback;
    }

    String artistNames(dynamic raw) {
      if (raw is List) {
        return raw.map((item) {
          if (item is Map) return (item['name'] ?? item['id'] ?? '').toString();
          return item.toString();
        }).where((name) => name.trim().isNotEmpty).join(', ');
      }
      return raw?.toString() ?? '';
    }

    return Song(
      id: value(['videoId', 'id']),
      title: value(['title', 'name'], fallback: 'Unknown track'),
      artists: artistNames(map['artists'] ?? map['artist']),
      album: value(['album', 'albumName', 'year']),
      thumbnailUrl: value(['albumArt', 'thumbnailUrl', 'thumbnail', 'thumb']),
      duration: map['duration']?.toString(),
      audioUrl: value(['audioUrl', 'streamUrl', 'url']).isEmpty
          ? null
          : value(['audioUrl', 'streamUrl', 'url']),
    );
  }

  /// Metadata safe to persist. The expiring audio URL is deliberately omitted.
  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'title': title,
        'artists': artists,
        'album': album,
        'thumbnailUrl': thumbnailUrl,
        'duration': duration,
      };

  @override
  String toString() =>
      'Song(id: $id, title: $title, artists: $artists, duration: $duration)';
}

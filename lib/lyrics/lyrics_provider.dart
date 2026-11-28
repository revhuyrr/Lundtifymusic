import 'package:dio/dio.dart';

/// Lyrics returned by a configured provider. [syncedLyrics] is LRC-formatted
/// when available; [plainLyrics] contains unsynchronized text.
class LyricsResult {
  const LyricsResult({
    required this.trackName,
    required this.artistName,
    this.albumName,
    this.durationSeconds,
    this.syncedLyrics,
    this.plainLyrics,
    this.instrumental = false,
  });

  final String trackName;
  final String artistName;
  final String? albumName;
  final double? durationSeconds;
  final String? syncedLyrics;
  final String? plainLyrics;
  final bool instrumental;

  bool get hasLyrics => (syncedLyrics?.trim().isNotEmpty ?? false) ||
      (plainLyrics?.trim().isNotEmpty ?? false);
}

/// A timestamped LRC line. A line may have multiple timestamps; parsing
/// expands them into separately ordered lines.
class LyricLine {
  const LyricLine({required this.position, required this.text});
  final Duration position;
  final String text;
}

abstract interface class LyricsProvider {
  String get id;
  Future<LyricsResult?> findLyrics({
    required String trackName,
    required String artistName,
    String? albumName,
    Duration? duration,
  });
}

/// Parses standard `[mm:ss.xx]lyric` lines, including multiple timestamps and
/// metadata tags. Malformed timestamps are safely ignored.
List<LyricLine> parseLrc(String input) {
  final lines = <LyricLine>[];
  final pattern = RegExp(r'\[(\d{1,3}):(\d{2})(?:\.(\d{1,3}))?\]');
  for (final rawLine in input.split(RegExp(r'\r?\n'))) {
    final matches = pattern.allMatches(rawLine).toList(growable: false);
    if (matches.isEmpty) continue;
    final text = rawLine.replaceAll(pattern, '').trim();
    for (final match in matches) {
      final minutes = int.tryParse(match.group(1)!) ?? 0;
      final seconds = int.tryParse(match.group(2)!) ?? 0;
      final fraction = match.group(3) ?? '';
      if (seconds > 59) continue;
      final milliseconds = fraction.isEmpty
          ? 0
          : int.parse(fraction.padRight(3, '0').substring(0, 3));
      lines.add(LyricLine(
        position: Duration(minutes: minutes, seconds: seconds, milliseconds: milliseconds),
        text: text,
      ));
    }
  }
  lines.sort((a, b) => a.position.compareTo(b.position));
  return List.unmodifiable(lines);
}

/// LRCLIB public API adapter. The provider returns only lyrics made available
/// by LRCLIB and degrades network/API failures to a typed exception so callers
/// can present a retry state without crashing playback.
class LrcLibProvider implements LyricsProvider {
  LrcLibProvider(Dio dio) : _dio = dio;
  final Dio _dio;

  @override
  String get id => 'lrclib';

  @override
  Future<LyricsResult?> findLyrics({
    required String trackName,
    required String artistName,
    String? albumName,
    Duration? duration,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        'https://lrclib.net/api/get',
        queryParameters: {
          'track_name': trackName,
          'artist_name': artistName,
          if (albumName != null && albumName.trim().isNotEmpty)
            'album_name': albumName,
          if (duration != null && duration.inSeconds > 0)
            'duration': duration.inSeconds,
        },
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final result = LyricsResult(
        trackName: data['trackName'] is String ? data['trackName'] as String : trackName,
        artistName: data['artistName'] is String ? data['artistName'] as String : artistName,
        albumName: data['albumName'] as String?,
        durationSeconds: (data['duration'] as num?)?.toDouble(),
        syncedLyrics: data['syncedLyrics'] as String?,
        plainLyrics: data['plainLyrics'] as String?,
        instrumental: data[' instrumental'] == true || data['instrumental'] == true,
      );
      return result.hasLyrics || result.instrumental ? result : null;
    } on DioException catch (error) {
      throw LyricsProviderException(id, error.message ?? 'Network request failed', error);
    } on FormatException catch (error) {
      throw LyricsProviderException(id, 'Invalid response from lyrics service', error);
    }
  }
}

class LyricsProviderException implements Exception {
  const LyricsProviderException(this.providerId, this.message, [this.cause]);
  final String providerId;
  final String message;
  final Object? cause;

  @override
  String toString() => 'LyricsProviderException($providerId): $message';
}

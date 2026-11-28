import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small, device-local store for library metadata. It stores only track
/// metadata and provider-supplied preview URLs; it does not download audio.
class LocalLibraryStore {
  LocalLibraryStore(this._preferences);

  static const _favoritesKey = 'library.favorite_ids.v1';
  static const _historyKey = 'library.history.v1';
  static const _historyLimit = 50;

  final SharedPreferences _preferences;

  List<MediaItem> loadFavorites() {
    final raw = _preferences.getString(_favoritesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(_fromJson)
          .whereType<MediaItem>()
          .toList(growable: false);
    } on FormatException {
      return const [];
    }
  }

  List<MediaItem> loadHistory() {
    final raw = _preferences.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(_fromJson)
          .whereType<MediaItem>()
          .toList(growable: false);
    } on FormatException {
      return const [];
    }
  }

  Future<void> saveFavorites(List<MediaItem> items) async {
    await _preferences.setString(_favoritesKey, jsonEncode(items.map(_toJson).toList()));
  }

  Future<void> recordPlayed(MediaItem item) async {
    final history = loadHistory().where((entry) => entry.id != item.id).toList();
    history.insert(0, item);
    final limited = history.take(_historyLimit).map(_toJson).toList();
    await _preferences.setString(_historyKey, jsonEncode(limited));
  }

  Future<void> clearHistory() async {
    await _preferences.remove(_historyKey);
  }

  static Map<String, Object?> _toJson(MediaItem item) => {
        'id': item.id,
        'title': item.title,
        'artist': item.artist,
        'album': item.album,
        'artUri': item.artUri?.toString(),
        'durationMs': item.duration?.inMilliseconds,
      };

  static MediaItem? _fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    if (id is! String || title is! String || id.isEmpty) return null;
    final durationMs = json['durationMs'];
    return MediaItem(
      id: id,
      title: title,
      artist: json['artist'] is String ? json['artist'] as String : 'Unknown artist',
      album: json['album'] is String ? json['album'] as String : '',
      artUri: json['artUri'] is String
          ? Uri.tryParse(json['artUri'] as String)
          : null,
      duration: durationMs is int ? Duration(milliseconds: durationMs) : null,
      extras: const {'previewOnly': true},
    );
  }
}

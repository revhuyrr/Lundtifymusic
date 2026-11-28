import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lundtify_music/data/local_library.dart';
import 'package:lundtify_music/lyrics/lyrics_provider.dart';

void main() {
  test('LRC parser orders lines and expands repeated timestamps', () {
    final parsed = parseLrc('[00:02.30][00:01.2]Hello\n[00:03.00]World');

    expect(parsed.map((line) => line.text), ['Hello', 'Hello', 'World']);
    expect(parsed.map((line) => line.position.inMilliseconds), [1200, 2300, 3000]);
  });

  test('LRC parser ignores metadata and malformed timestamps', () {
    final parsed = parseLrc('[ar:Artist]\n[00:72.10]invalid\n[01:02.45]Valid');

    expect(parsed, hasLength(1));
    expect(parsed.single.text, 'Valid');
    expect(parsed.single.position.inMilliseconds, 62450);
  });

  test('local favorites and history survive a store reload', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = LocalLibraryStore(preferences);
    const item = MediaItem(
      id: 'https://example.test/preview.m4a',
      title: 'Track',
      artist: 'Artist',
      album: 'Album',
      duration: Duration(seconds: 30),
    );

    await store.saveFavorites([item]);
    await store.recordPlayed(item);
    await store.recordPlayed(item);

    final restored = LocalLibraryStore(await SharedPreferences.getInstance());
    expect(restored.loadFavorites().single.title, 'Track');
    expect(restored.loadHistory(), hasLength(1));
    expect(restored.loadHistory().single.id, item.id);
    await restored.clearHistory();
    expect(restored.loadHistory(), isEmpty);
  });
}

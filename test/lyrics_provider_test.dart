import 'package:flutter_test/flutter_test.dart';
import 'package: Lundtify/main.dart';
import 'package:l undtify_music/lyrics/lyrics_provider.dart';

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
}

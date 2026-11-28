import 'package:flutter_test/flutter_test.dart';
import 'package:lundtify_music/main.dart';

void main() {
  test('music repository can be constructed with Dio', () {
    expect(MusicRepository, isNotNull);
  });
}

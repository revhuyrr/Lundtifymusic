import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lundtify_music/main.dart';

void main() {
  test('music repository accepts the configured Dio client', () {
    final dio = Dio();
    expect(() => MusicRepository(dio), returnsNormally);
  });
}

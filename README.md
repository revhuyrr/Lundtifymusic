# Lundtify

Lundtify is an original Flutter music-discovery and preview-player app. Catalog search currently uses Apple's public iTunes Search API and plays only the short preview URLs supplied by that service. The app does not extract protected streams, bypass DRM, or download third-party audio.

## Implemented foundation

- Flutter + Dart with Riverpod dependency injection and Dio networking.
- Debounced dynamic song search with loading, empty, retry, and connection-error states.
- iTunes artwork, Material 3 dark theme, discover/library navigation, and a persistent mini-player.
- `just_audio` + `audio_service` Android MediaSession/notification playback integration, audio focus handling, and headset-unplug pause behavior.
- Device-local favorites and a capped recently-played list persisted with SharedPreferences. No audio files are downloaded.
- LRCLIB lyrics lookup with synchronized line highlighting and auto-scroll when timed LRC lyrics are available; plain lyrics are also displayed.
- LRC timestamp parser and tests for repeated timestamps, ordering, malformed timestamps, and metadata tags.
- GPL-3.0-only project license identifier; see `LICENSE`.

## Build and validate

Install Flutter (3.22+ recommended), the Android SDK, and a compatible Java toolchain. From a complete Flutter Android project root:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

The current checkout contains only a partial Android platform scaffold and this editing environment has no Flutter/Dart SDK. Consequently, the commands above have not been run here, and no APK/AAB has been built or tested. Verify or regenerate the standard Android Gradle/wrapper and Kotlin/Java platform files using the installed Flutter SDK before attempting release builds. Configure a local, untracked signing key for a store-signed release; never commit signing credentials.

## GitHub Actions

`.github/workflows/flutter-ci.yml` runs `flutter analyze` and `flutter test` on pushes and pull requests to `main`, and supports manual dispatch. It does not build an APK/AAB because the Android Gradle scaffold is incomplete.

## Current scope and limitations

This is an incremental foundation, not full SimpMusic feature parity. iTunes search and LRCLIB lyrics are the only provider integrations in the app at present; provider behavior and preview availability depend on Apple's service and territory. Full YouTube Music streaming, Spotify authentication/catalog, SponsorBlock, Return YouTube Dislike, Last.fm, music recognition, multi-provider lyrics, a full queue, local music indexing, authorized offline downloads, playlist editing, configurable themes, and extensive settings are not implemented. Do not represent these features as working until they have been implemented and tested against their providers and Android runtime.

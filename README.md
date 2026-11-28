# Lundtify

Lundtify is an original Flutter music discovery and preview-player app. Current catalog search uses Apple's public iTunes Search API and plays only preview URLs provided by that service. It does not extract protected streams or bypass DRM.

## Implemented foundation

- Flutter + Dart, Riverpod dependency injection, Dio network client.
- Debounced song search with loading, empty, retry, and connection-error states.
- Artwork loading/cache, Material 3 dark theme, discover/library navigation, and playback mini-player.
- `just_audio` + `audio_service` Android MediaSession/notification playback integration and audio focus handling.
- Lyrics provider contract, LRCLIB lookup adapter with timeout inherited from the configured Dio client, typed network errors, and an LRC timestamp parser.
- GPL-3.0-only project license identifier; see `LICENSE`.

## Build and validate

Install Flutter (3.22+ recommended) and Android SDK. From the repository root:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

This GitHub source-editing environment cannot execute Flutter, Android Gradle builds, or attach compiled APK/AAB artifacts. Validate against your installed Flutter/Android toolchain. Configure a local, untracked signing key for a store-signed release; never commit signing credentials.

## Scope

This is incremental development, not a claim of full SimpMusic feature parity. Local music indexing, durable playlists/library, complete queue controls, synced-lyrics UI, provider integrations beyond iTunes/LRCLIB, authorized downloads, and comprehensive settings are not implemented yet. Provider availability and preview coverage vary by territory and service.

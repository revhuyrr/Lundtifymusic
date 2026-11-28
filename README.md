# Lundtify

Lundtify is an original Flutter music discovery and preview-player starter. It searches Apple's public iTunes Search API for music metadata and provider-issued preview URLs, and plays those previews through `just_audio` and `audio_service` with an Android MediaSession/notification integration. It does not extract protected streams or provide unauthorized downloads.

## Current implementation

- Flutter + Dart, Riverpod dependency injection, Dio network client.
- Debounced song search with loading, empty, retry, and connection-error states.
- Artwork loading/cache, Material 3 dark theme, discover/library navigation, and playback mini-player.
- Audio session handling, notification/lock-screen media controls, seek support in the service, and foreground playback configuration.

## Not yet implemented

This repository was empty at the start of this work. This commit is a runnable foundation, not the complete feature set in the request: local-device indexing, durable playlists/library, synced lyrics, provider adapters beyond iTunes search, queue persistence, downloads, settings persistence, and full player controls remain out of scope for this initial increment. Preview availability is determined by the API and may vary by territory.

## Build

Install Flutter (3.22+ recommended) and Android SDK, then from the repository root:

```sh
flutter create --platforms=android --project-name lundtify_music .
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

The `flutter create` step supplies the standard Android Gradle wrapper, Gradle files, and launcher resources that are not included in this initial source foundation. Review the generated `android/app/src/main/AndroidManifest.xml` against the playback service configuration in this repository before building. Release signing credentials should be supplied through a local, untracked Gradle signing configuration; never commit signing keys.

No APK/AAB is attached: this environment can commit source to GitHub but cannot run Flutter or produce Android build artifacts. Validate dependencies and builds locally before release.

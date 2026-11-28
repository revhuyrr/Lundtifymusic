import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/local_library.dart';
import 'lyrics/lyrics_sheet.dart';
import 'player/music_audio_handler.dart';

final dioProvider = Provider<Dio>((ref) => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
      headers: {'User-Agent': 'Lundtify/0.1 (music discovery app)'},
    )));

final musicRepositoryProvider = Provider<MusicRepository>(
  (ref) => MusicRepository(ref.watch(dioProvider)),
);
final audioHandlerProvider = Provider<MusicAudioHandler>((ref) => audioHandler);
final preferencesProvider = FutureProvider<SharedPreferences>(
  (_) => SharedPreferences.getInstance(),
);

late final MusicAudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  audioHandler = await AudioService.init<MusicAudioHandler>(
    builder: MusicAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.lundtify.music.playback',
      androidNotificationChannelName: 'Lundtify playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  runApp(const ProviderScope(child: LundtifyApp()));
}

class MusicRepository {
  MusicRepository(this._dio);
  final Dio _dio;

  /// Uses Apple's public iTunes Search API for searchable metadata and
  /// officially supplied preview URLs. This does not resolve full streams.
  Future<List<MediaItem>> search(String query) async {
    final response = await _dio.get<Map<String, dynamic>>(
      'https://itunes.apple.com/search',
      queryParameters: {'term': query, 'entity': 'song', 'limit': 30},
    );
    final results = response.data?['results'];
    if (results is! List) return const [];
    return results.whereType<Map<String, dynamic>>().where((row) {
      return row['previewUrl'] is String && row['trackName'] is String;
    }).map((row) {
      final artwork = (row['artworkUrl100'] as String? ?? '')
          .replaceAll('100x100bb', '600x600bb');
      return MediaItem(
        id: row['previewUrl'] as String,
        title: row['trackName'] as String,
        artist: row['artistName'] as String? ?? 'Unknown artist',
        album: row['collectionName'] as String? ?? '',
        artUri: Uri.tryParse(artwork),
        duration: Duration(milliseconds: (row['trackTimeMillis'] as num?)?.toInt() ?? 0),
        extras: {'previewOnly': true},
      );
    }).toList(growable: false);
  }
}

class LundtifyApp extends StatelessWidget {
  const LundtifyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Lundtify',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFB8F36B),
            brightness: Brightness.dark,
            surface: const Color(0xFF10120F),
          ),
          scaffoldBackgroundColor: const Color(0xFF10120F),
          cardTheme: const CardThemeData(color: Color(0xFF1A1D18)),
        ),
        home: const MusicHomePage(),
      );
}

class MusicHomePage extends ConsumerStatefulWidget {
  const MusicHomePage({super.key});
  @override
  ConsumerState<MusicHomePage> createState() => _MusicHomePageState();
}

class _MusicHomePageState extends ConsumerState<MusicHomePage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<MediaItem> _results = const [];
  bool _loading = false;
  String? _error;
  int _tab = 0;
  LocalLibraryStore? _library;
  Set<String> _favoriteIds = {};
  List<MediaItem> _favorites = const [];
  List<MediaItem> _recentlyPlayed = const [];
  int _searchRequest = 0;

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  Future<void> _loadLibrary() async {
    final preferences = await ref.read(preferencesProvider.future);
    final library = LocalLibraryStore(preferences);
    final favorites = library.loadFavorites();
    if (!mounted) return;
    setState(() {
      _library = library;
      _favorites = favorites;
      _favoriteIds = favorites.map((item) => item.id).toSet();
      _recentlyPlayed = library.loadHistory();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _search(String value) {
    _debounce?.cancel();
    final requestId = ++_searchRequest;
    if (value.trim().isEmpty) {
      setState(() { _results = const []; _error = null; _loading = false; });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() { _loading = true; _error = null; });
      try {
        final results = await ref.read(musicRepositoryProvider).search(value.trim());
        if (mounted && requestId == _searchRequest) setState(() => _results = results);
      } on DioException catch (e) {
        if (mounted && requestId == _searchRequest) setState(() => _error = e.response == null
            ? 'Could not connect. Check your internet connection.'
            : 'Music search is temporarily unavailable. Please try again.');
      } catch (_) {
        if (mounted && requestId == _searchRequest) setState(() => _error = 'Something went wrong. Please try again.');
      } finally {
        if (mounted && requestId == _searchRequest) setState(() => _loading = false);
      }
    });
  }

  Future<void> _toggleFavorite(MediaItem item) async {
    final next = List<MediaItem>.from(_favorites);
    final isFavorite = next.any((entry) => entry.id == item.id);
    next.removeWhere((entry) => entry.id == item.id);
    if (!isFavorite) next.insert(0, item);
    setState(() {
      _favorites = next;
      _favoriteIds = next.map((entry) => entry.id).toSet();
    });
    final library = _library;
    if (library != null) await library.saveFavorites(next);
  }

  Future<void> _clearHistory() async {
    await _library?.clearHistory();
    if (mounted) setState(() => _recentlyPlayed = const []);
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(audioHandlerProvider).mediaItem;
    return Scaffold(
      appBar: AppBar(
        title: const Text('lundtify', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1)),
        actions: [IconButton(tooltip: 'Settings', onPressed: () => _showSettings(context), icon: const Icon(Icons.tune))],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SearchBar(
            controller: _controller,
            hintText: 'Search songs and artists',
            leading: const Icon(Icons.search),
            trailing: [if (_controller.text.isNotEmpty) IconButton(onPressed: () { _controller.clear(); _search(''); }, icon: const Icon(Icons.close))],
            onChanged: _search,
          ),
        ),
        Expanded(child: _tab == 1 ? _libraryView(current) : _discoverView()),
        if (current.valueOrNull != null) _MiniPlayer(item: current.valueOrNull!),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Library'),
        ],
      ),
    );
  }

  Widget _discoverView() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _Message(icon: Icons.wifi_off, message: _error!, action: TextButton(onPressed: () => _search(_controller.text), child: const Text('Retry')));
    if (_controller.text.trim().isEmpty) {
      return const _Message(icon: Icons.music_note, message: 'Find something you love', detail: 'Search songs and artists. Results include authorized short previews.');
    }
    if (_results.isEmpty) return const _Message(icon: Icons.search_off, message: 'No preview results found', detail: 'Try another song or artist.');
    return ListView.builder(
      itemCount: _results.length,
        itemBuilder: (context, index) {
          final item = _results[index];
          return ListTile(
            leading: _Artwork(item: item, size: 52),
            title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${item.artist ?? 'Unknown artist'} · preview', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: _favoriteIds.contains(item.id) ? 'Remove favorite' : 'Add favorite',
                icon: Icon(_favoriteIds.contains(item.id) ? Icons.favorite : Icons.favorite_border),
                onPressed: () => _toggleFavorite(item),
              ),
              IconButton(tooltip: 'Play preview', icon: const Icon(Icons.play_circle_outline), onPressed: () => _play(item)),
            ]),
            onTap: () => _play(item),
          );
        },
      );
  }

  Widget _libraryView(AsyncValue<MediaItem?> current) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('Favorites and listening history are saved on this device.'),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Favorites', style: Theme.of(context).textTheme.titleLarge)),
            Text('${_favorites.length}', style: Theme.of(context).textTheme.labelLarge),
          ]),
          if (_favorites.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Tap the heart on a result to keep it here.'),
            )
          else
            ..._favorites.map(_libraryTrackTile),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Recently played', style: Theme.of(context).textTheme.titleLarge)),
            if (_recentlyPlayed.isNotEmpty)
              TextButton(onPressed: _clearHistory, child: const Text('Clear')),
          ]),
          if (_recentlyPlayed.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Previews you play will appear here.'),
            )
          else
            ..._recentlyPlayed.map(_libraryTrackTile),
          if (current.valueOrNull != null)
            const SizedBox(height: 12),
          if (current.valueOrNull != null)
            ListTile(
              leading: const Icon(Icons.graphic_eq),
              title: const Text('Now playing'),
              subtitle: Text(current.valueOrNull!.title),
              onTap: () => ref.read(audioHandlerProvider).play(),
            ),
        ],
      );

  Widget _libraryTrackTile(MediaItem item) {
    final favorite = _favoriteIds.contains(item.id);
    return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _Artwork(item: item, size: 48),
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${item.artist ?? 'Unknown artist'} · preview', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: favorite ? 'Remove favorite' : 'Add favorite',
          icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
          onPressed: () => _toggleFavorite(item),
        ),
        onTap: () => _play(item),
      );
  }

  Future<void> _play(MediaItem item) async {
    try {
      await ref.read(audioHandlerProvider).playItem(item);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not start this preview.')));
      return;
    }
    final library = _library;
    if (library != null) {
      try {
        await library.recordPlayed(item);
        if (mounted) setState(() => _recentlyPlayed = library.loadHistory());
      } catch (_) {
        // Playback remains available if device storage is temporarily unavailable.
      }
    }
  }

  void _showSettings(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => const SafeArea(child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Settings', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            ListTile(leading: Icon(Icons.palette_outlined), title: Text('Appearance'), subtitle: Text('Dark Material You theme')),
            ListTile(leading: Icon(Icons.info_outline), title: Text('About Lundtify'), subtitle: Text('Independent music discovery and preview player')),
          ]),
        )),
      );
}

class _MiniPlayer extends ConsumerWidget {
  const _MiniPlayer({required this.item});
  final MediaItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.watch(audioHandlerProvider);
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: StreamBuilder<PlaybackState>(
        stream: handler.playbackState,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? false;
          return ListTile(
            leading: _Artwork(item: item, size: 44),
            title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(item.artist ?? '', maxLines: 1),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Lyrics',
                icon: const Icon(Icons.lyrics_outlined),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => LyricsSheet(
                    item: item,
                    dio: ref.read(dioProvider),
                    positionStream: handler.positionStream,
                  ),
                ),
              ),
              IconButton(
                tooltip: playing ? 'Pause' : 'Play',
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                onPressed: () => playing ? handler.pause() : handler.play(),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.item, required this.size});
  final MediaItem item;
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: item.artUri == null
            ? Container(width: size, height: size, color: Colors.white10, child: const Icon(Icons.music_note))
            : CachedNetworkImage(imageUrl: item.artUri.toString(), width: size, height: size, fit: BoxFit.cover, placeholder: (_, __) => Container(width: size, height: size, color: Colors.white10), errorWidget: (_, __, ___) => Container(width: size, height: size, color: Colors.white10, child: const Icon(Icons.music_note))),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.message, this.detail, this.action});
  final IconData icon;
  final String message;
  final String? detail;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (detail != null) ...[const SizedBox(height: 8), Text(detail!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium)],
          if (action != null) action!,
        ]),
      ));
}

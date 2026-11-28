import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';

import 'lyrics_provider.dart';

/// A provider-backed lyrics view. Synced LRCLIB results follow playback
/// position; plain lyrics remain readable when timing data is unavailable.
class LyricsSheet extends StatefulWidget {
  const LyricsSheet({
    super.key,
    required this.item,
    required this.dio,
    required this.positionStream,
  });

  final MediaItem item;
  final Dio dio;
  final Stream<Duration> positionStream;

  @override
  State<LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<LyricsSheet> {
  late Future<LyricsResult?> _request;
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _lastActiveLine = -1;

  @override
  void initState() {
    super.initState();
    _request = _load();
  }

  Future<LyricsResult?> _load() => LrcLibProvider(widget.dio).findLyrics(
        trackName: widget.item.title,
        artistName: widget.item.artist ?? '',
        albumName: widget.item.album,
        duration: widget.item.duration,
      );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _request = _load());

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.82,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Lyrics', style: Theme.of(context).textTheme.titleLarge),
                          Text(
                            '${widget.item.title} · ${widget.item.artist ?? 'Unknown artist'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close lyrics',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<LyricsResult?>(
                  future: _request,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return _LyricsMessage(
                        icon: Icons.wifi_off,
                        text: 'Lyrics could not be loaded.',
                        action: TextButton(onPressed: _retry, child: const Text('Retry')),
                      );
                    }
                    final result = snapshot.data;
                    if (result == null || !result.hasLyrics) {
                      return const _LyricsMessage(
                        icon: Icons.lyrics_outlined,
                        text: 'No lyrics were found for this track.',
                      );
                    }
                    final synced = result.syncedLyrics?.trim();
                    if (synced != null && synced.isNotEmpty) {
                      return _syncedLyrics(parseLrc(synced));
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                      child: SelectableText(
                        result.plainLyrics ?? '',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.8),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

  Widget _syncedLyrics(List<LyricLine> lines) {
    if (lines.isEmpty) {
      return const _LyricsMessage(
        icon: Icons.lyrics_outlined,
        text: 'No readable synchronized lyrics were found.',
      );
    }
    return StreamBuilder<Duration>(
      stream: widget.positionStream,
      initialData: Duration.zero,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        var active = -1;
        for (var index = 0; index < lines.length; index++) {
          if (lines[index].position <= position) {
            active = index;
          } else {
            break;
          }
        }
        if (active >= 0 && active != _lastActiveLine) {
          _lastActiveLine = active;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final target = _lineKeys[active]?.currentContext;
            if (target != null && _scrollController.hasClients) {
              Scrollable.ensureVisible(
                target,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                alignment: 0.42,
              );
            }
          });
        }
        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
          itemCount: lines.length,
          itemBuilder: (context, index) {
            final isActive = index == active;
            final key = _lineKeys.putIfAbsent(index, () => GlobalKey());
            return Padding(
              key: key,
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Text(
                lines[index].text.isEmpty ? '♪' : lines[index].text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: isActive
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurface.withOpacity(0.58),
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                      height: 1.25,
                    ),
              ),
            );
          },
        );
      },
    );
  }
}

class _LyricsMessage extends StatelessWidget {
  const _LyricsMessage({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
              if (action != null) action!,
            ],
          ),
        ),
      );
}

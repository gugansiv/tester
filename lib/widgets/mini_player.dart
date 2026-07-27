import 'package:flutter/material.dart';
import 'dart:ui' as ui; // Required for ImageFilter
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:just_audio/just_audio.dart'; // Import just_audio
import '../services/player_service.dart';
import '../services/library_service.dart';
import '../screens/now_playing_screen.dart';
import '../models/playback_modes.dart';
import 'package:hive_flutter/hive_flutter.dart';

class MiniPlayer extends StatefulWidget {
  final Map<String, dynamic> track;
  const MiniPlayer({super.key, required this.track});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  late LibraryService _libraryService;
  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _libraryService = Provider.of<LibraryService>(context, listen: false);
    _checkIfLiked();
  }

  @override
  void didUpdateWidget(MiniPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.track['id'] != oldWidget.track['id']) {
      _checkIfLiked();
    }
  }
  
  void _checkIfLiked() {
    if (mounted) {
      final isLikedNow = _libraryService.isLiked(widget.track['id']);
      if (isLikedNow != _isLiked) {
        setState(() => _isLiked = isLikedNow);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final playerService = Provider.of<PlayerService>(context);
    final audioPlayer = playerService.audioPlayer;

    if (playerService.currentTrack == null) {
      return const SizedBox.shrink(); 
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NowPlayingScreen(
              track: playerService.currentTrack!,
              heroTag: 'miniplayer-${playerService.currentTrack!['id']}', // ✅ Pass Hero Tag
            ),
          ),
        );
      },
      child: Container(
        height: 64,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
            child: Container(
              color: const Color(0xFF282828).withOpacity(0.7),
              child: Stack(
                children: [
                  // Main Content
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      children: [
                        // Album artwork with Hero
                        Hero(
                          tag: 'miniplayer-${playerService.currentTrack!['id']}', // ✅ Hero Tag
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: CachedNetworkImage(
                              imageUrl: playerService.currentTrack!['image'] ?? '',
                              height: 48,
                              width: 48,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: Colors.grey[800],
                              ),
                              errorWidget: (context, error, stackTrace) => Container(
                                color: Colors.grey[800],
                                child: const Icon(Icons.music_note, color: Colors.grey),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Track info
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                playerService.currentTrack!['name'] ?? 'Unknown Track',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                playerService.currentTrack!['artist'] ?? 'Unknown Artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Controls
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Like button (Reactive)
                            ValueListenableBuilder(
                              valueListenable: _libraryService.likedSongsBox.listenable(),
                              builder: (context, box, child) {
                                final trackId = playerService.currentTrack!['id'];
                                final isLiked = _libraryService.isLiked(trackId);
                                
                                return IconButton(
                                  icon: Icon(
                                    isLiked ? Icons.favorite : Icons.favorite_border,
                                    color: isLiked ? Colors.green : Colors.grey[400],
                                    size: 24,
                                  ),
                                  onPressed: () {
                                    _libraryService.toggleLike(playerService.currentTrack!);
                                  },
                                );
                              },
                            ),

                            // Play/Pause button
                            StreamBuilder<PlayerState>(
                              stream: audioPlayer.playerStateStream,
                              builder: (context, snapshot) {
                                final playerState = snapshot.data;
                                final processingState = playerState?.processingState;
                                final bool isPlaying = playerState?.playing ?? false;
                                final bool isBuffering = processingState == ProcessingState.buffering || 
                                                       processingState == ProcessingState.loading;

                                if (isBuffering) {
                                  return const SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Padding(
                                      padding: EdgeInsets.all(12.0),
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    ),
                                  );
                                } else {
                                  return IconButton(
                                    icon: Icon(
                                      isPlaying ? Icons.pause : Icons.play_arrow,
                                      size: 30,
                                      color: Colors.white,
                                    ),
                                    onPressed: isPlaying
                                        ? () => playerService.pause()
                                        : () => playerService.resume(),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  // Progress Bar Overlay (Bottom)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: StreamBuilder<Duration>(
                      stream: audioPlayer.positionStream,
                      builder: (context, snapshot) {
                        final position = snapshot.data ?? Duration.zero;
                        return StreamBuilder<Duration?>(
                          stream: audioPlayer.durationStream,
                          builder: (context, snapshot) {
                            final duration = snapshot.data ?? Duration.zero;
                            final double progress = (duration.inMilliseconds > 0)
                                ? position.inMilliseconds / duration.inMilliseconds
                                : 0.0;
                            
                            return LinearProgressIndicator(
                              value: progress.clamp(0.0, 1.0),
                              backgroundColor: Colors.transparent,
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                              minHeight: 2,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

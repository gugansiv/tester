import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:provider/provider.dart';
import 'package:just_audio/just_audio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/playback_modes.dart';
import '../services/player_service.dart';
import '../services/library_service.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import '../widgets/audio_visualizer.dart';
import '../widgets/premium_toast.dart';
import '../widgets/lyrics_view.dart';

class NowPlayingScreen extends StatelessWidget {
  final Map<String, dynamic> track;
  final String? heroTag;

  const NowPlayingScreen({
    super.key,
    required this.track,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerService>(
      builder: (context, playerService, child) {
        final audioPlayer = playerService.audioPlayer;
        final imageUrl = playerService.currentTrack?['image'] ?? '';

        return Stack(
          children: [
            // 1. Dynamic Blurred Background (UnSpot DNA)
            if (imageUrl.isNotEmpty)
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: Colors.black),
                  errorWidget: (_, __, ___) => Container(color: Colors.black),
                ),
              ),
            
            // 2. Heavy Blur & Gradient (Glassmorphism Base)
            Positioned.fill(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 40.0, sigmaY: 40.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.4),
                        Colors.black.withOpacity(0.9),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Main Content
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                centerTitle: true,
                title: Column(
                  children: [
                    const Text(
                      'PLAYING FROM QUEUE',
                      style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      playerService.currentTrack?['name'] ?? 'Now Playing',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                backgroundColor: Colors.transparent,
                elevation: 0,
              ),
              body: _buildBody(context, playerService, audioPlayer),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, PlayerService playerService, AudioPlayerService audioPlayer) {
    if (playerService.isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    } else if (playerService.currentTrack == null) {
      return const Center(child: Text('No song playing', style: TextStyle(color: Colors.white)));
    } else {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              const Spacer(flex: 1),
              
              // Artwork (3D Tilt Style)
              _buildArtwork(context, playerService),
              
              const Spacer(flex: 2),

              // Title & Artist
              _buildTrackInfo(playerService),

              const SizedBox(height: 30),

              // Progress Bar
              ProgressBar(audioPlayer: audioPlayer),

              const SizedBox(height: 20),

              // Main Controls (Musify Style Squircles)
              PlayerControls(
                audioPlayer: audioPlayer,
                track: playerService.currentTrack!,
              ),

              const Spacer(flex: 3),

              // Bottom Dock (Musify Style Pill)
              _buildBottomDock(context, playerService),
              
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildArtwork(BuildContext context, PlayerService playerService) {
    return SizedBox(
      height: MediaQuery.of(context).size.width * 0.8,
      width: MediaQuery.of(context).size.width * 0.8,
      child: Hero(
        tag: heroTag ?? playerService.currentTrack!['id'],
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.0), // More rounded
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 30,
                offset: const Offset(0, 15),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24.0),
            child: CachedNetworkImage(
              imageUrl: playerService.currentTrack!['image'] ?? '',
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrackInfo(PlayerService playerService) {
    return Column(
      children: [
        Text(
          playerService.currentTrack!['name'] ?? 'Unknown Track',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(
          playerService.currentTrack!['artist'] ?? 'Unknown Artist',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildBottomDock(BuildContext context, PlayerService playerService) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1), // Glass effect
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Like Button
          _LikeButton(track: playerService.currentTrack!),
          
          // Download Button
          _DownloadButton(track: playerService.currentTrack!),

          // Queue Button
          IconButton(
            icon: const Icon(Icons.queue_music_rounded, color: Colors.white),
            onPressed: () => _showQueueBottomSheet(context, playerService),
          ),

          // Lyrics Button (Replaces Share)
          IconButton(
            icon: const Icon(Icons.lyrics_rounded, color: Colors.white),
            onPressed: () => _showLyricsBottomSheet(context),
          ),
        ],
      ),
    );
  }

  void _showLyricsBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFF121212).withOpacity(0.95), // Darker background
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[800],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      'Lyrics',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: LyricsView(), // ✅ Use the new LyricsView widget
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showQueueBottomSheet(BuildContext context, PlayerService playerService) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFF121212), // Darker background
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[800],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      'Up Next',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: playerService.playbackQueue.length,
                      itemBuilder: (context, index) {
                        final track = playerService.playbackQueue[index];
                        final isCurrent = index == playerService.currentQueueIndex;
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: track['image'] ?? '',
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                            ),
                          ),
                          title: Text(
                            track['name'] ?? 'Unknown',
                            maxLines: 1,
                            style: TextStyle(
                              color: isCurrent ? const Color(0xFF1DB954) : Colors.white,
                              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            track['artist'] ?? 'Unknown',
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                          trailing: isCurrent ? const Icon(Icons.equalizer, color: Color(0xFF1DB954)) : null,
                          onTap: () {
                            playerService.playQueue(playerService.playbackQueue, index);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class PlayerControls extends StatelessWidget {
  final AudioPlayerService audioPlayer;
  final Map<String, dynamic> track;

  const PlayerControls({
    super.key,
    required this.audioPlayer,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerService>(
      builder: (context, playerService, child) {
        final bool canSkipPrevious = playerService.currentQueueIndex > 0;
        final bool canSkipNext = playerService.currentQueueIndex < playerService.playbackQueue.length - 1;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Shuffle
            IconButton(
              icon: Icon(Icons.shuffle_rounded, 
                color: playerService.isShuffleActive ? const Color(0xFF1DB954) : Colors.grey),
              onPressed: () => playerService.toggleShuffle(),
            ),

            // Previous (Squircle)
            _buildSquircleButton(
              icon: Icons.skip_previous_rounded,
              onTap: canSkipPrevious ? () => playerService.skipToPrevious() : null,
              isEnabled: canSkipPrevious,
            ),

            // Play/Pause (Large Squircle)
            StreamBuilder<PlayerState>(
              stream: audioPlayer.playerStateStream,
              builder: (context, snapshot) {
                final isPlaying = snapshot.data?.playing ?? false;
                return Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24), // Squircle
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: IconButton(
                    icon: Icon(
                      isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 36,
                      color: Colors.black,
                    ),
                    onPressed: () => isPlaying ? audioPlayer.pause() : audioPlayer.play(),
                  ),
                );
              },
            ),

            // Next (Squircle)
            _buildSquircleButton(
              icon: Icons.skip_next_rounded,
              onTap: canSkipNext ? () => playerService.skipToNext() : null,
              isEnabled: canSkipNext,
            ),

            // Repeat
            IconButton(
              icon: Icon(
                playerService.repeatMode == RepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                color: playerService.repeatMode != RepeatMode.off ? const Color(0xFF1DB954) : Colors.grey,
              ),
              onPressed: () => playerService.toggleRepeat(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSquircleButton({required IconData icon, VoidCallback? onTap, required bool isEnabled}) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: IconButton(
        icon: Icon(icon, color: isEnabled ? Colors.white : Colors.white38, size: 28),
        onPressed: onTap,
      ),
    );
  }
}

class _LikeButton extends StatefulWidget {
  final Map<String, dynamic> track;
  const _LikeButton({required this.track});

  @override
  State<_LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<_LikeButton> {
  late LibraryService _libraryService;
  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _libraryService = Provider.of<LibraryService>(context, listen: false);
    _checkIfLiked();
  }

  @override
  void didUpdateWidget(_LikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.track['id'] != oldWidget.track['id']) {
      _checkIfLiked();
    }
  }

  void _checkIfLiked() {
    if (mounted) {
      setState(() {
        _isLiked = _libraryService.isLiked(widget.track['id']);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: _isLiked ? const Color(0xFF1DB954) : Colors.white,
      ),
      onPressed: () async {
        if (_isLiked) {
          await _libraryService.likedSongsBox.delete(widget.track['id']);
        } else {
          await _libraryService.likedSongsBox.put(widget.track['id'], widget.track);
        }
        _checkIfLiked();
      },
    );
  }
}

class _DownloadButton extends StatelessWidget {
  final Map<String, dynamic> track;
  const _DownloadButton({required this.track});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Hive.box('downloads').listenable(),
      builder: (context, box, child) {
        final isDownloaded = box.containsKey(track['id']);
        return IconButton(
          icon: Icon(
            isDownloaded ? Icons.download_done_rounded : Icons.download_rounded,
            color: isDownloaded ? const Color(0xFF1DB954) : Colors.white,
          ),
          onPressed: () {
            final downloadService = Provider.of<DownloadService>(context, listen: false);
            if (isDownloaded) {
              downloadService.removeDownload(track['id']);
              showPremiumToast(context, 'Removed from downloads', isSuccess: false);
            } else {
              downloadService.downloadTrack(track);
              showPremiumToast(context, 'Downloading...', isSuccess: true);
            }
          },
        );
      },
    );
  }
}

class ProgressBar extends StatelessWidget {
  final AudioPlayerService audioPlayer;
  const ProgressBar({super.key, required this.audioPlayer});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: audioPlayer.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        return StreamBuilder<Duration?>(
          stream: audioPlayer.durationStream,
          builder: (context, snapshot) {
            final duration = snapshot.data ?? Duration.zero;
            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                    trackHeight: 4,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    value: position.inSeconds.toDouble().clamp(0.0, duration.inSeconds.toDouble()),
                    min: 0.0,
                    max: duration.inSeconds.toDouble() > 0 ? duration.inSeconds.toDouble() : 1.0,
                    onChanged: (value) {
                      audioPlayer.seek(Duration(seconds: value.toInt()));
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(position),
                        style: TextStyle(color: Colors.grey[400], fontSize: 12),
                      ),
                      Text(
                        _formatDuration(duration),
                        style: TextStyle(color: Colors.grey[400], fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}

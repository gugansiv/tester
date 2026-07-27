import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/player_service.dart';
import 'now_playing_screen.dart';
import '../widgets/premium_toast.dart';

class LikedSongsDetailScreen extends StatelessWidget {
  const LikedSongsDetailScreen({super.key});

  static final LibraryService _libraryService = LibraryService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Liked Songs'),
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          // Shuffle play button
          ValueListenableBuilder(
            valueListenable: _libraryService.likedSongsBox.listenable(),
            builder: (context, box, _) {
              final songCount = box.length;
              if (songCount > 0) {
                return IconButton(
                  icon: const Icon(Icons.shuffle),
                  tooltip: 'Shuffle Play',
                  onPressed: () {
                    final likedSongs = box.values
                        .map((song) => Map<String, dynamic>.from(song as Map))
                        .toList();
                    
                    // Enable shuffle and play from random position
                    final playerService = Provider.of<PlayerService>(context, listen: false);
                    playerService.toggleShuffle(); // Enable shuffle
                    playerService.playQueue(likedSongs, 0);
                  },
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: _libraryService.likedSongsBox.listenable(),
        builder: (context, box, _) {
          // Enhanced filtering and sorting
          final List<Map<String, dynamic>> likedSongs = box.values
              .where((song) => song != null) // Filter null values
              .map((song) => Map<String, dynamic>.from(song as Map))
              .toList()
              .reversed
              .toList();

          if (likedSongs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.favorite_border,
                    size: 80,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Songs you like will appear here',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[400],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the heart icon when playing a song',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // Header with play all button
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Liked songs artwork
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.purple.withOpacity(0.8),
                            Colors.pink.withOpacity(0.8),
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.favorite,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Liked Songs',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${likedSongs.length} ${likedSongs.length == 1 ? 'song' : 'songs'}',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Play all button
                    ElevatedButton.icon(
                      onPressed: () {
                        Provider.of<PlayerService>(context, listen: false)
                            .playQueue(likedSongs, 0);
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Play'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const Divider(height: 1),
              
              // Enhanced song list
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: likedSongs.length,
                  itemBuilder: (context, index) {
                    final track = likedSongs[index];
                    return _buildSongTile(context, track, likedSongs, index);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ✅ FIXED: Simplified song tile without problematic LibraryService methods
  Widget _buildSongTile(
    BuildContext context,
    Map<String, dynamic> track,
    List<Map<String, dynamic>> likedSongs,
    int index,
  ) {
    return Consumer<PlayerService>(
      builder: (context, playerService, child) {
        final isCurrentTrack = playerService.currentTrack?['id'] == track['id'];
        
        return Container(
          color: isCurrentTrack 
            ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
            : null,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: track['image'] ?? '',
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      width: 50,
                      height: 50,
                      color: Colors.grey[800],
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                    errorWidget: (context, error, stackTrace) => Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.music_note, size: 24, color: Colors.grey),
                    ),
                  ),
                ),
                // Play indicator overlay
                if (isCurrentTrack)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        playerService.audioPlayer.isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
            title: Text(
              track['name'] ?? 'Unknown Track',
              style: TextStyle(
                fontWeight: isCurrentTrack ? FontWeight.bold : FontWeight.normal,
                color: isCurrentTrack ? Theme.of(context).colorScheme.primary : null,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              track['artist'] ?? 'Unknown Artist',
              style: TextStyle(
                color: isCurrentTrack 
                  ? Theme.of(context).colorScheme.primary.withOpacity(0.7)
                  : Colors.grey[400],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ✅ FIXED: Simplified remove button without undefined methods
                IconButton(
                  icon: const Icon(Icons.favorite, color: Colors.red),
                  tooltip: 'Remove from Liked Songs',
                  onPressed: () async {
                    // ✅ FIXED: Direct Hive box manipulation instead of undefined method
                    final trackId = track['id'];
                    if (trackId != null) {
                      await _libraryService.likedSongsBox.delete(trackId);
                      if (context.mounted) {
                        showPremiumToast(context, 'Removed "${track['name']}" from Liked Songs', isSuccess: false);
                      }
                    }
                  },
                ),
                // More options button
                IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showTrackOptions(context, track, likedSongs, index),
                ),
              ],
            ),
            onTap: () {
              Provider.of<PlayerService>(context, listen: false)
                  .playQueue(likedSongs, index);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NowPlayingScreen(track: track),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ✅ FIXED: Simplified track options without undefined methods
  void _showTrackOptions(
    BuildContext context,
    Map<String, dynamic> track,
    List<Map<String, dynamic>> likedSongs,
    int index,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: const Text('Play'),
              onTap: () {
                Navigator.pop(context);
                Provider.of<PlayerService>(context, listen: false)
                    .playQueue(likedSongs, index);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add),
              title: const Text('Add to Playlist'),
              onTap: () {
                Navigator.pop(context);
                showPremiumToast(context, 'Coming soon!', isSuccess: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Share'),
              onTap: () {
                Navigator.pop(context);
                showPremiumToast(context, 'Coming soon!', isSuccess: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite, color: Colors.red),
              title: const Text('Remove from Liked Songs'),
              onTap: () async {
                Navigator.pop(context);
                // ✅ FIXED: Direct Hive operation instead of undefined method
                final trackId = track['id'];
                if (trackId != null) {
                  await _libraryService.likedSongsBox.delete(trackId);
                  if (context.mounted) {
                    showPremiumToast(context, 'Removed "${track['name']}" from Liked Songs', isSuccess: false);
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

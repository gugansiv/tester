import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/spotify_service.dart';
import '../services/player_service.dart';
import '../services/library_service.dart';
import 'now_playing_screen.dart';
import '../widgets/premium_toast.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final Map<String, dynamic> playlist;
  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  late Future<List<Map<String, dynamic>>> _tracksFuture;
  final LibraryService _libraryService = LibraryService();

  @override
  void initState() {
    super.initState();
    // ✅ Correctly using Provider to get SpotifyService
    final spotifyService = Provider.of<SpotifyService>(context, listen: false);
    _tracksFuture = spotifyService.fetchPlaylistTracks(widget.playlist['id']);
  }

  void _playAudio(List<Map<String, dynamic>> tracks, int initialIndex) {
    Provider.of<PlayerService>(context, listen: false).playQueue(tracks, initialIndex);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NowPlayingScreen(track: tracks[initialIndex]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: CustomScrollView(
        slivers: [
          // ✅ Enhanced: Beautiful header with playlist artwork
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: Colors.black,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Background gradient
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.purple.withOpacity(0.6),
                          Colors.black.withOpacity(0.8),
                          Colors.black,
                        ],
                      ),
                    ),
                  ),
                  // Playlist info
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.playlist['name'] ?? 'Unknown Playlist',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Playlist',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[300],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // ✅ Enhanced: Play all button section
          SliverToBoxAdapter(
            child: Container(
              color: Colors.black,
              padding: const EdgeInsets.all(20),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _tracksFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                    return Row(
                      children: [
                        // Shuffle play button
                        ElevatedButton.icon(
                          onPressed: () {
                            final playerService = Provider.of<PlayerService>(context, listen: false);
                            playerService.toggleShuffle();
                            _playAudio(snapshot.data!, 0);
                          },
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Shuffle'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey[800],
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Play all button
                        ElevatedButton.icon(
                          onPressed: () => _playAudio(snapshot.data!, 0),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Play All'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Track count
                        Text(
                          '${snapshot.data!.length} songs',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          
          // ✅ Enhanced: Track list
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _tracksFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              
              if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.music_off,
                          size: 64,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Could not load tracks.',
                          style: TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              final spotifyService = Provider.of<SpotifyService>(context, listen: false);
                              _tracksFuture = spotifyService.fetchPlaylistTracks(widget.playlist['id']);
                            });
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              
              final tracks = snapshot.data!;
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final track = tracks[index];
                    return _buildTrackTile(track, tracks, index);
                  },
                  childCount: tracks.length,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ✅ Enhanced: Track tile with current playing indicator and like button
  Widget _buildTrackTile(
    Map<String, dynamic> track, 
    List<Map<String, dynamic>> tracks, 
    int index
  ) {
    return Consumer<PlayerService>(
      builder: (context, playerService, child) {
        final isCurrentTrack = playerService.currentTrack?['id'] == track['id'];
        final isLiked = _libraryService.isLiked(track['id']);
        
        return Container(
          color: isCurrentTrack 
            ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
            : null,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            leading: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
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
                      color: Colors.grey[800],
                      child: const Icon(Icons.music_note, size: 24, color: Colors.grey),
                    ),
                  ),
                ),
                // Current track indicator
                if (isCurrentTrack)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(
                        Icons.equalizer,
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
                // Like button
                IconButton(
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    color: isLiked ? Colors.red : Colors.grey,
                    size: 20,
                  ),
                  onPressed: () async {
                    final trackId = track['id'];
                    if (trackId != null) {
                      if (isLiked) {
                        await _libraryService.likedSongsBox.delete(trackId);
                      } else {
                        await _libraryService.likedSongsBox.put(trackId, track);
                      }
                      setState(() {}); // Refresh to update like status
                    }
                  },
                ),
                // More options
                IconButton(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onPressed: () => _showTrackOptions(context, track, tracks, index),
                ),
              ],
            ),
            onTap: () => _playAudio(tracks, index),
          ),
        );
      },
    );
  }

  // ✅ Enhanced: Track options menu
  void _showTrackOptions(
    BuildContext context,
    Map<String, dynamic> track,
    List<Map<String, dynamic>> tracks,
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
                _playAudio(tracks, index);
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
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/library_service.dart';
import '../services/playlist_service.dart';
import '../services/player_service.dart';
import 'liked_songs_detail_screen.dart';
import 'downloaded_music_screen.dart';
import '../widgets/premium_toast.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final libraryService = Provider.of<LibraryService>(context, listen: false);
    final playlistService = Provider.of<PlaylistService>(context, listen: false);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Library'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.only(
          left: 16.0,
          right: 16.0,
          top: 16.0,
          bottom: 80.0,
        ),
        children: [
          // ✅ Liked Songs tile
          ValueListenableBuilder(
            valueListenable: libraryService.likedSongsBox.listenable(),
            builder: (context, box, _) {
              final List<Map<String, dynamic>> likedSongs = box.values
                  .where((song) => song != null)
                  .map((song) => Map<String, dynamic>.from(song as Map))
                  .toList();

              final songCount = likedSongs.length;
              final image = songCount > 0
                  ? (likedSongs.last)['image'] ?? 'https://i.imgur.com/B3iB4A4.png'
                  : 'https://i.imgur.com/B3iB4A4.png';

              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      image,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          width: 50,
                          height: 50,
                          color: Colors.grey[800],
                          child: const CircularProgressIndicator(strokeWidth: 2),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.grey[800],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.favorite, color: Colors.red, size: 24),
                      ),
                    ),
                  ),
                  title: const Text(
                    'Liked Songs',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Text(
                    songCount == 1 ? '1 song' : '$songCount songs',
                    style: TextStyle(color: Colors.grey[400]),
                  ),
                  trailing: songCount > 0
                      ? IconButton(
                          icon: const Icon(Icons.play_circle_fill, size: 32),
                          onPressed: () {
                            Provider.of<PlayerService>(context, listen: false)
                                .playQueue(likedSongs, 0);
                          },
                        )
                      : null,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LikedSongsDetailScreen(),
                      ),
                    );
                  },
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // ✅ FIXED: Created Playlists section
          ValueListenableBuilder(
            valueListenable: Hive.box('playlists').listenable(),
            builder: (context, box, _) {
              final playlists = playlistService.getAllPlaylists();
              
              return _buildLibrarySection(
                context,
                icon: Icons.playlist_play,
                title: 'Created Playlists',
                subtitle: playlists.isEmpty 
                    ? 'No playlists yet' 
                    : '${playlists.length} playlists',
                onTap: () {
                  if (playlists.isEmpty) {
                    _showCreatePlaylistDialog(context, playlistService);
                  } else {
                    _showPlaylistsScreen(context, playlists);
                  }
                },
              );
            },
          ),

          const SizedBox(height: 12),

          _buildLibrarySection(
            context,
            icon: Icons.history,
            title: 'Recently Played',
            subtitle: 'Your listening history',
            onTap: () {
              showPremiumToast(context, 'Coming soon!', isSuccess: false);
            },
          ),

          const SizedBox(height: 12),

          _buildLibrarySection(
            context,
            icon: Icons.download,
            title: 'Downloaded Music',
            subtitle: 'Available offline',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DownloadedMusicScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ✅ Helper method for consistent library sections
  Widget _buildLibrarySection(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: Theme.of(context).colorScheme.primary,
            size: 24,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: Colors.grey[400]),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }

  // ✅ NEW: Show playlists in a bottom sheet
  void _showPlaylistsScreen(BuildContext context, List<Map<String, dynamic>> playlists) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        decoration: const BoxDecoration(
          color: Color(0xFF1E1E1E),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              height: 4,
              width: 40,
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            // Header
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Your Playlists',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, color: Colors.white, size: 28),
                    onPressed: () {
                      Navigator.pop(context);
                      _showCreatePlaylistDialog(context, Provider.of<PlaylistService>(context, listen: false));
                    },
                  ),
                ],
              ),
            ),
            
            const Divider(color: Colors.grey, height: 1),
            
            // Playlists list
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: playlists.length,
                itemBuilder: (context, index) {
                  final playlist = playlists[index];
                  final songCount = (playlist['songs'] as List).length;
                  
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: playlist['image']?.isNotEmpty == true
                          ? CachedNetworkImage(
                              imageUrl: playlist['image'],
                              height: 60,
                              width: 60,
                              fit: BoxFit.cover,
                              errorWidget: (context, error, stackTrace) => Container(
                                height: 60,
                                width: 60,
                                color: Colors.grey[800],
                                child: const Icon(Icons.queue_music, color: Colors.white, size: 30),
                              ),
                            )
                          : Container(
                              height: 60,
                              width: 60,
                              decoration: BoxDecoration(
                                color: Colors.grey[800],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.queue_music, color: Colors.white, size: 30),
                            ),
                    ),
                    title: Text(
                      playlist['name'],
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$songCount songs',
                          style: TextStyle(color: Colors.grey[400], fontSize: 14),
                        ),
                        if (playlist['description']?.isNotEmpty == true)
                          Text(
                            playlist['description'],
                            style: TextStyle(color: Colors.grey[500], fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                    trailing: songCount > 0
                        ? IconButton(
                            icon: const Icon(Icons.play_circle_fill, color: Colors.white, size: 32),
                            onPressed: () {
                              final songs = List<Map<String, dynamic>>.from(playlist['songs']);
                              if (songs.isNotEmpty) {
                                Provider.of<PlayerService>(context, listen: false).playQueue(songs, 0);
                                Navigator.pop(context);
                              }
                            },
                          )
                        : null,
                    onTap: () {
                      // TODO: Navigate to playlist detail screen
                      Navigator.pop(context);
                      showPremiumToast(context, 'Playlist details coming soon!', isSuccess: false);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ NEW: Create playlist dialog
  void _showCreatePlaylistDialog(BuildContext context, PlaylistService playlistService) {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('Create New Playlist', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Playlist name',
                hintStyle: TextStyle(color: Colors.grey[400]),
                filled: true,
                fillColor: Colors.grey[800],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descriptionController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Description (optional)',
                hintStyle: TextStyle(color: Colors.grey[400]),
                filled: true,
                fillColor: Colors.grey[800],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Colors.grey[400])),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                await playlistService.createPlaylist(
                  nameController.text,
                  description: descriptionController.text,
                );
                Navigator.pop(context);
                showPremiumToast(context, 'Created playlist "${nameController.text}"', isSuccess: true);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            child: const Text('Create', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

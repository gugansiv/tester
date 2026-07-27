import 'package:hive/hive.dart';

class PlaylistService {
  final Box _playlistsBox = Hive.box('playlists'); // We'll need to open this in main.dart
  
  // Get all playlists
  List<Map<String, dynamic>> getAllPlaylists() {
    return _playlistsBox.values
        .map((playlist) => Map<String, dynamic>.from(playlist as Map))
        .toList();
  }

  // Alias for UI
  List<Map<String, dynamic>> get playlists => getAllPlaylists();

  // Alias for UI
  Future<void> addTrackToPlaylist(String playlistId, Map<String, dynamic> song) async {
    await addSongToPlaylist(playlistId, song);
  }
  
  // Create new playlist
  Future<void> createPlaylist(String name, {String? description}) async {
    final playlistId = DateTime.now().millisecondsSinceEpoch.toString();
    final playlist = {
      'id': playlistId,
      'name': name,
      'description': description ?? '',
      'songs': <Map<String, dynamic>>[],
      'createdAt': DateTime.now().toIso8601String(),
      'image': '', // Will use first song's image
    };
    
    await _playlistsBox.put(playlistId, playlist);
  }
  
  // Add song to playlist
  Future<void> addSongToPlaylist(String playlistId, Map<String, dynamic> song) async {
    final playlist = _playlistsBox.get(playlistId);
    if (playlist != null) {
      final playlistData = Map<String, dynamic>.from(playlist as Map);
      final songs = List<Map<String, dynamic>>.from(playlistData['songs'] ?? []);
      
      // Check if song already exists
      if (!songs.any((s) => s['id'] == song['id'])) {
        songs.add(song);
        playlistData['songs'] = songs;
        
        // Update playlist image if it's the first song
        if (songs.length == 1 && song['image'] != null) {
          playlistData['image'] = song['image'];
        }
        
        await _playlistsBox.put(playlistId, playlistData);
      }
    }
  }
  
  // Remove song from playlist
  Future<void> removeSongFromPlaylist(String playlistId, String songId) async {
    final playlist = _playlistsBox.get(playlistId);
    if (playlist != null) {
      final playlistData = Map<String, dynamic>.from(playlist as Map);
      final songs = List<Map<String, dynamic>>.from(playlistData['songs'] ?? []);
      
      songs.removeWhere((song) => song['id'] == songId);
      playlistData['songs'] = songs;
      
      await _playlistsBox.put(playlistId, playlistData);
    }
  }
  
  // Delete playlist
  Future<void> deletePlaylist(String playlistId) async {
    await _playlistsBox.delete(playlistId);
  }
  
  // Get playlist by ID
  Map<String, dynamic>? getPlaylist(String playlistId) {
    final playlist = _playlistsBox.get(playlistId);
    return playlist != null ? Map<String, dynamic>.from(playlist as Map) : null;
  }
}

import 'package:hive/hive.dart';

class LibraryService {
  final Box likedSongsBox = Hive.box('liked_songs');

  bool isLiked(String? trackId) {
    if (trackId == null || trackId.isEmpty) return false;
    return likedSongsBox.containsKey(trackId);
  }

  // Additional helper methods for completeness
  Future<void> toggleLike(Map<String, dynamic> track) async {
    final trackId = track['id'];
    if (trackId == null) return;
    
    if (isLiked(trackId)) {
      await likedSongsBox.delete(trackId);
    } else {
      await likedSongsBox.put(trackId, track);
    }
  }

  List<Map<String, dynamic>> getAllLikedSongs() {
    return likedSongsBox.values
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList()
        .reversed
        .toList();
  }

  int get likedSongsCount => likedSongsBox.length;
}

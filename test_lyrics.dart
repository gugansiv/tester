import 'lib/services/lyrics_service.dart';

void main() async {
  final service = LyricsService();
  // Example Video ID: "dQw4w9WgXcQ" (Rick Roll - usually has lyrics) or a music video
  // Let's use a real song ID: "kffacxfA7G4" (Justin Bieber - Baby) or similar
  // Or "L_jWHffIx5E" (Smash Mouth - All Star)
  
  // "L_jWHffIx5E" is Smash Mouth - All Star
  const videoId = 'JGwWNGJdvx8'; // Shape of You
  
  print('Fetching lyrics for $videoId...');
  final lyrics = await service.getLyrics(videoId);
  
  if (lyrics.isEmpty) {
    print('No lyrics found.');
  } else {
    print('Found ${lyrics.length} lines:');
    for (var lyric in lyrics.take(5)) {
      print(lyric);
    }
  }
}

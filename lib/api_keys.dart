import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiKeys {
  static String get spotifyClientId => dotenv.env['SPOTIFY_CLIENT_ID'] ?? '';
  static String get spotifyClientSecret => dotenv.env['SPOTIFY_CLIENT_SECRET'] ?? '';
  static String get youtubeApiKey => dotenv.env['YOUTUBE_API_KEY'] ?? '';
}

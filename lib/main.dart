import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:unspot/providers/spotify_provider.dart';
import 'package:unspot/screens/home_screen.dart';
import 'package:unspot/services/library_service.dart';
import 'package:unspot/services/playlist_service.dart';
import 'package:unspot/services/player_service.dart';
import 'package:unspot/services/audio_player_service.dart';
import 'package:unspot/services/spotify_service.dart';
import 'package:unspot/services/history_service.dart';
import 'package:unspot/services/download_service.dart'; // ✅ Import DownloadService
import 'package:unspot/themes/app_theme.dart';
import 'package:unspot/themes/theme_provider.dart';
import 'package:unspot/widgets/mini_player.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  await Hive.initFlutter();
  await Hive.openBox('liked_songs');
  await Hive.openBox('youtube_cache');
  await Hive.openBox('search_history');
  await Hive.openBox('playlists');
  await Hive.openBox('settings');
  await Hive.openBox('downloads'); // ✅ Open downloads box

  // Initialize AudioService (Background Playback)
  final audioHandler = await AudioService.init(
    builder: () => AudioPlayerService(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.example.unspot.channel.audio',
      androidNotificationChannelName: 'UnSpot Audio',
      androidNotificationOngoing: true,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        Provider(create: (_) => SpotifyService()),
        Provider(create: (_) => LibraryService()),
        Provider(create: (_) => PlaylistService()),
        Provider(create: (_) => HistoryService()),
        Provider(create: (_) => DownloadService()), // ✅ Register DownloadService
        Provider<AudioPlayerService>.value(value: audioHandler),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<PlayerService>(
          create: (context) => PlayerService(
            spotifyService: context.read<SpotifyService>(),
            audioPlayerService: audioHandler,
            libraryService: context.read<LibraryService>(),
            downloadService: context.read<DownloadService>(), // ✅ Inject DownloadService
          ),
        ),
        ChangeNotifierProvider<SpotifyProvider>(
          create: (context) => SpotifyProvider(
            spotifyService: context.read<SpotifyService>(),
          )..loadHomeSections(),
        ),
      ],
      child: const UnSpotApp(),
    ),
  );
}

class UnSpotApp extends StatefulWidget {
  const UnSpotApp({super.key});
  @override
  State<UnSpotApp> createState() => _UnSpotAppState();
}

class _UnSpotAppState extends State<UnSpotApp> {
  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'UnSpot',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            const HomeScreen(),
            
            // Mini player positioned above bottom navigation
            Consumer<PlayerService>(
              builder: (context, playerService, child) {
                if (playerService.currentTrack != null) {
                  return Positioned(
                    bottom: 80,
                    left: 0,
                    right: 0,
                    child: Material(
                      elevation: 8,
                      shadowColor: Colors.black,
                      child: MiniPlayer(track: playerService.currentTrack!),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
  }
}

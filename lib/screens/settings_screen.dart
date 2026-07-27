import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/spotify_service.dart';
import '../services/history_service.dart';
import '../widgets/premium_toast.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isImporting = false;

  Future<void> _importSpotifyHistory() async {
    setState(() {
      _isImporting = true;
    });

    try {
      final spotifyService = Provider.of<SpotifyService>(context, listen: false);
      final historyService = Provider.of<HistoryService>(context, listen: false);

      // 1. Authenticate User
      final token = await spotifyService.authenticateUser();
      
      // Token is guaranteed to be non-null here because authenticateUser throws on failure
      if (token == null) return; // Safety check

      // 2. Fetch Recently Played
      final tracks = await spotifyService.fetchRecentlyPlayed(token);

      if (tracks.isEmpty) {
        if (mounted) {
          showPremiumToast(context, 'No recently played tracks found', isSuccess: false);
        }
        return;
      }

      // 3. Add to History
      int addedCount = 0;
      for (var track in tracks) {
        // Check if already in history to avoid unnecessary writes/toasts? 
        // HistoryService handles duplicates by moving to top, which is good.
        await historyService.addToHistory(track);
        addedCount++;
      }

      if (mounted) {
        showPremiumToast(context, 'Imported $addedCount tracks from Spotify!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        showPremiumToast(context, 'Error importing history: $e', isSuccess: false);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Settings', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.history, color: Colors.green),
            title: const Text('Import Spotify Recently Played', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Add your last 50 Spotify tracks to history', style: TextStyle(color: Colors.grey)),
            trailing: _isImporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
            onTap: _isImporting ? null : _importSpotifyHistory,
          ),
          // Add more settings here later
        ],
      ),
    );
  }
}

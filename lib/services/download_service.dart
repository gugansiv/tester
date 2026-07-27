import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:hive/hive.dart';
import 'jiosaavn_service.dart';
import 'youtube_service.dart';

class DownloadService {
  final Box _downloadsBox = Hive.box('downloads');
  final JioSaavnService _jioSaavnService = JioSaavnService();
  final YoutubeSearchService _youtubeSearchService = YoutubeSearchService();

  // Check if track is downloaded
  bool isDownloaded(String trackId) {
    return _downloadsBox.containsKey(trackId);
  }

  // Get local file path
  Future<String?> getLocalFilePath(String trackId) async {
    if (!isDownloaded(trackId)) return null;
    
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/downloads/$trackId.mp3');
    
    if (await file.exists()) {
      return file.path;
    } else {
      // File missing but metadata exists? Remove metadata.
      _downloadsBox.delete(trackId);
      return null;
    }
  }

  // Download Track
  Future<void> downloadTrack(Map<String, dynamic> track) async {
    final trackId = track['id'];
    if (isDownloaded(trackId)) {
      print('✅ Track already downloaded: ${track['name']}');
      return;
    }

    print('⬇️ Starting download for: ${track['name']}');

    try {
      // 1. Resolve Audio URL (Same logic as PlayerService)
      final query = '${track['name']} ${track['artist']}';
      String? audioUrl = await _jioSaavnService.getAudioStreamUrl(query);
      
      if (audioUrl == null) {
        print("⚠️ JioSaavn failed, trying YouTube...");
        final videoId = await _youtubeSearchService.getVideoId(query);
        if (videoId != null) {
          audioUrl = await _youtubeSearchService.getAudioStreamUrl(videoId);
        }
      }

      if (audioUrl == null) {
        throw 'Could not resolve audio URL for download.';
      }

      // 2. Download File
      final response = await http.get(Uri.parse(audioUrl));
      if (response.statusCode != 200) {
        throw 'Download failed with status: ${response.statusCode}';
      }

      // 3. Save to Disk
      final dir = await getApplicationDocumentsDirectory();
      final downloadDir = Directory('${dir.path}/downloads');
      if (!await downloadDir.exists()) {
        await downloadDir.create(recursive: true);
      }

      final file = File('${downloadDir.path}/$trackId.mp3');
      await file.writeAsBytes(response.bodyBytes);

      // 4. Save Metadata
      await _downloadsBox.put(trackId, {
        ...track,
        'downloadedAt': DateTime.now().toIso8601String(),
        'localPath': file.path,
      });

      print('✅ Download complete: ${file.path}');
    } catch (e) {
      print('❌ Download error: $e');
      rethrow;
    }
  }

  // Remove Download
  Future<void> removeDownload(String trackId) async {
    if (!isDownloaded(trackId)) return;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/downloads/$trackId.mp3');
      if (await file.exists()) {
        await file.delete();
      }
      await _downloadsBox.delete(trackId);
      print('🗑️ Removed download: $trackId');
    } catch (e) {
      print('❌ Error removing download: $e');
    }
  }
  
  List<Map<String, dynamic>> getDownloadedTracks() {
    return _downloadsBox.values.cast<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
}

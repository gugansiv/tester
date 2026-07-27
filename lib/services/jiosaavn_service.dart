import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class JioSaavnService {
  static const String _baseUrl = 'https://saavn.sumit.co/api';

  Future<String?> getAudioStreamUrl(String query) async {
    try {
      print('DEBUG: JioSaavnService: Searching for "$query"');
      return await compute(_searchWorker, query);
    } catch (e) {
      print('❌ JioSaavnService: Error: $e');
      return null;
    }
  }

  // ✅ NEW: Recommendations
  Future<List<Map<String, dynamic>>> getRecommendations(String query) async {
    try {
      print('DEBUG: JioSaavnService: Fetching recommendations for "$query"');
      return await compute(_recommendationWorker, query);
    } catch (e) {
      print('❌ JioSaavnService: Recommendation Error: $e');
      return [];
    }
  }

  static Future<String?> _searchWorker(String query) async {
    try {
      final url = Uri.parse('$_baseUrl/search/songs?query=${Uri.encodeComponent(query)}&limit=1');
      final response = await http.get(url).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        if (jsonResponse['success'] == true) {
          final results = jsonResponse['data']['results'] as List;
          if (results.isNotEmpty) {
            final song = results[0];
            final downloadUrls = song['downloadUrl'] as List;
            
            // Try to find 160kbps (Data Saver)
            String? bestUrl;
            int bestQuality = 0;
            int targetQuality = 160;

            for (var item in downloadUrls) {
              final url = item['url'] as String;
              final qualityStr = item['quality'] as String;
              final quality = int.tryParse(qualityStr.replaceAll('kbps', '')) ?? 0;

              if (quality == targetQuality) {
                bestUrl = url;
                bestQuality = quality;
                break; 
              }
            }

            if (bestUrl == null) {
               for (var item in downloadUrls) {
                  final url = item['url'] as String;
                  final qualityStr = item['quality'] as String;
                  final quality = int.tryParse(qualityStr.replaceAll('kbps', '')) ?? 0;
                  
                  if (quality > bestQuality) {
                    bestQuality = quality;
                    bestUrl = url;
                  }
               }
            }
            
            if (bestUrl != null) {
              print('✅ JioSaavnService: Found stream (${bestQuality}kbps) for "$query"');
              return bestUrl;
            }
          }
        }
      }
    } catch (e) {
      print('⚠️ JioSaavnService: Search failed: $e');
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> _recommendationWorker(String query) async {
    try {
      // 1. Search for the song to get its ID
      final searchUrl = Uri.parse('$_baseUrl/search/songs?query=${Uri.encodeComponent(query)}&limit=1');
      final searchResponse = await http.get(searchUrl).timeout(const Duration(seconds: 5));

      if (searchResponse.statusCode == 200) {
        final searchJson = json.decode(searchResponse.body);
        if (searchJson['success'] == true) {
          final results = searchJson['data']['results'] as List;
          if (results.isNotEmpty) {
            final songId = results[0]['id'];
            
            // 2. Get Recommendations using the ID
            final recUrl = Uri.parse('$_baseUrl/songs/$songId/suggestions?limit=5');
            final recResponse = await http.get(recUrl).timeout(const Duration(seconds: 5));
            
            if (recResponse.statusCode == 200) {
               final recJson = json.decode(recResponse.body);
               if (recJson['success'] == true) {
                 final recList = recJson['data'] as List;
                 
                 return recList.map((item) {
                   return {
                     'id': item['id'], // Note: This is a Saavn ID, not Spotify. PlayerService needs to handle this.
                     'name': item['name'],
                     'artist': item['primaryArtists'] ?? item['artist'] ?? 'Unknown',
                     'image': (item['image'] as List).isNotEmpty ? (item['image'] as List).last['link'] : '',
                     'type': 'saavn', // Mark as Saavn track
                   };
                 }).toList();
               }
            }
          }
        }
      }
    } catch (e) {
      print('⚠️ JioSaavnService: Recommendation fetch failed: $e');
    }
    return [];
  }
}

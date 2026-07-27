import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:unspot/api_keys.dart';

class YoutubeSearchService {
  final _yt = YoutubeExplode();

  // Extensive list of Piped instances to maximize reliability
  static const List<String> _instances = [
    'https://pipedapi.kavin.rocks',
    'https://api.piped.pongoto.com',
    'https://piped-api.garudalinux.org',
    'https://pipedapi.drgns.space',
    'https://api.piped.projectsegfau.lt',
    'https://pipedapi.moomoo.me',
    'https://pipedapi.tokhmi.xyz',
    'https://pipedapi.adminforge.de',
    'https://api.piped.privacydev.net',
    'https://pipedapi.ducks.party',
  ];

  // Public method called by PlayerService
  Future<String?> getVideoId(String query) async {
    try {
      print('DEBUG: youtube_service: Starting Smart Search for "$query"');
      
      // 1. Try Direct YouTube First (Layer 2 - Musify Method)
      try {
        print('🔍 Attempting Direct YouTube Search...');
        final results = await _yt.search.search(query);
        if (results.isNotEmpty) {
          print('✅ Direct YouTube Search found: ${results.first.title}');
          return results.first.id.value;
        }
      } catch (e) {
        print('⚠️ Direct YouTube Search failed: $e');
      }

      // 2. Fallback: Piped (Layer 3 - Privacy/Backup)
      print('⚠️ Direct YouTube failed/empty. Falling back to Piped...');
      return await compute(_searchWorker, query);

    } catch (e) {
      print('❌ youtube_service: Error in Smart Search: $e');
    }
    return null;
  }

  // Public method called by PlayerService
  Future<String?> getAudioStreamUrl(String videoId) async {
    try {
      print('DEBUG: youtube_service: Starting stream extraction for $videoId');
      
      // 1. Try Direct YouTube First (Layer 2 - Musify Method)
      try {
        print('🔍 Attempting Direct YouTube Extraction...');
        var manifest = await _yt.videos.streamsClient.getManifest(videoId);
        var audioOnly = manifest.audioOnly;
        
        // Get best quality m4a (aac)
        var streamInfo = audioOnly.where((s) => s.container == StreamContainer.mp4).withHighestBitrate();
        
        if (streamInfo != null) {
           print('✅ Direct YouTube Stream found: ${streamInfo.url}');
           return streamInfo.url.toString();
        }
        
        // Fallback to any audio
        var anyAudio = audioOnly.withHighestBitrate();
        if (anyAudio != null) {
          return anyAudio.url.toString();
        }
      } catch (e) {
        print('⚠️ Direct YouTube Extraction failed: $e');
      }

      // 2. Fallback: Piped (Layer 3 - Backup)
      print('⚠️ Direct YouTube Stream failed. Falling back to Piped...');
      return await compute(_streamWorker, videoId);

    } catch (e) {
      print('❌ youtube_service: Error in stream extraction: $e');
    }
    return null;
  }

  static Future<String?> _searchWorker(String query) async {
    // Strategy 1: Exact Search
    var videoId = await _performSearch(query);
    if (videoId != null) return videoId;

    // Strategy 2: Clean Search (Remove brackets, parentheses, feat., etc.)
    final cleanedQuery = _cleanQuery(query);
    if (cleanedQuery != query) {
      print('⚠️ Smart Search: Exact match failed. Trying cleaned query: "$cleanedQuery"');
      videoId = await _performSearch(cleanedQuery);
      if (videoId != null) return videoId;
    }

    // Strategy 3: Minimal Search (First 4 words of cleaned query)
    final words = cleanedQuery.split(' ');
    if (words.length > 4) {
      final minimalQuery = words.take(4).join(' ');
      print('⚠️ Smart Search: Clean match failed. Trying minimal query: "$minimalQuery"');
      videoId = await _performSearch(minimalQuery);
      if (videoId != null) return videoId;
    }
    
    // Strategy 4: Artist - Title Fallback (if hyphen exists)
    if (query.contains('-')) {
       final simpleQuery = query.split('-').first.trim();
       print('⚠️ Smart Search: Trying hyphen fallback: "$simpleQuery"');
       videoId = await _performSearch(simpleQuery);
    }

    return videoId;
  }

  static String _cleanQuery(String query) {
    // Remove content in brackets () or []
    var cleaned = query.replaceAll(RegExp(r'\[.*?\]'), '').replaceAll(RegExp(r'\(.*?\)'), '');
    // Remove special characters but keep alphanumeric and spaces
    cleaned = cleaned.replaceAll(RegExp(r'[^\w\s]'), '');
    // Remove extra spaces
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static Future<String?> _performSearch(String query) async {
    for (final instance in _instances) {
      try {
        final url = Uri.parse('$instance/search?q=${Uri.encodeComponent(query)}&filter=music_songs');
        final response = await http.get(url).timeout(const Duration(seconds: 8)); // 8s timeout

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final items = data['items'] as List;

          if (items.isNotEmpty) {
            for (var item in items) {
              final String? url = item['url'];
              if (url != null && url.startsWith('/watch?v=')) {
                return url.split('=')[1];
              }
            }
          }
        }
      } catch (e) {
        // print('⚠️ Instance $instance failed: $e'); // Keep logs clean unless debugging
        continue; 
      }
    }
    return null;
  }

  static Future<String?> _streamWorker(String videoId) async {
    for (final instance in _instances) {
      try {
        final url = Uri.parse('$instance/streams/$videoId');
        final response = await http.get(url).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final audioStreams = data['audioStreams'] as List;

          if (audioStreams.isNotEmpty) {
            // Sort by proximity to 128kbps (approx 128000) and prefer m4a
            audioStreams.sort((a, b) {
              final bitrateA = a['bitrate'] ?? 0;
              final bitrateB = b['bitrate'] ?? 0;
              final formatA = a['format'] ?? '';
              final formatB = b['format'] ?? '';
              
              // Prefer m4a
              if (formatA == 'm4a' && formatB != 'm4a') return -1;
              if (formatA != 'm4a' && formatB == 'm4a') return 1;

              // If formats are same (or both not m4a), pick closest to 128kbps
              final diffA = (bitrateA - 128000).abs();
              final diffB = (bitrateB - 128000).abs();
              return diffA.compareTo(diffB);
            });
            return audioStreams.first['url'];
          }
        }
      } catch (e) {
        continue;
      }
    }
    return null;
  }

  // YouTube Music API Constants
  static String get _apiKey => ApiKeys.youtubeApiKey;
  static const Map<String, dynamic> _context = {
    'client': {
      'clientName': 'WEB_REMIX',
      'clientVersion': '1.20240422.01.00',
      'hl': 'en',
      'gl': 'US',
    },
  };

  Future<List<Map<String, dynamic>>> getRadioTracks(String videoId) async {
    try {
      print('DEBUG: youtube_service: Fetching Radio for $videoId');
      final uri = Uri.parse('https://music.youtube.com/youtubei/v1/next?key=$_apiKey');
      
      final body = {
        'context': _context,
        'videoId': videoId,
        'enablePersistentPlaylistPanel': true,
        'isAudioOnly': true,
      };

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0',
          'X-Goog-Api-Format-Version': '1',
          'X-YouTube-Client-Name': '67', // WEB_REMIX
          'X-YouTube-Client-Version': '1.20240422.01.00',
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode != 200) {
        print('❌ youtube_service: Radio fetch failed: ${response.statusCode}');
        return [];
      }

      final data = jsonDecode(response.body);
      return _parseRadioResponse(data);

    } catch (e) {
      print('❌ youtube_service: Error in Radio fetch: $e');
      return [];
    }
  }

  List<Map<String, dynamic>> _parseRadioResponse(dynamic data) {
    final List<Map<String, dynamic>> tracks = [];
    
    // Helper to find all items of interest
    void findTracks(dynamic json) {
      if (json is Map) {
        if (json.containsKey('playlistPanelVideoRenderer')) {
          final track = _parseTrackRenderer(json['playlistPanelVideoRenderer']);
          if (track != null) tracks.add(track);
        } else if (json.containsKey('musicResponsiveListItemRenderer')) {
          final track = _parseTrackRenderer(json['musicResponsiveListItemRenderer']);
          if (track != null) tracks.add(track);
        }
        
        for (final value in json.values) {
          findTracks(value);
        }
      } else if (json is List) {
        for (final item in json) {
          findTracks(item);
        }
      }
    }

    findTracks(data);
    
    // Filter duplicates based on videoId
    final uniqueTracks = <String, Map<String, dynamic>>{};
    for (var track in tracks) {
      if (track['videoId'] != null) {
        uniqueTracks[track['videoId']] = track;
      }
    }
    
    return uniqueTracks.values.toList();
  }

  Map<String, dynamic>? _parseTrackRenderer(Map<String, dynamic> renderer) {
    try {
      final videoId = renderer['videoId'];
      if (videoId == null) return null;

      String title = '';
      if (renderer['title'] != null) {
        if (renderer['title']['runs'] != null) {
          title = renderer['title']['runs'][0]['text'];
        } else if (renderer['title']['simpleText'] != null) {
          title = renderer['title']['simpleText'];
        }
      }

      String artist = '';
      String image = '';
      
      // Parse runs for artist (usually in longBylineText or shortBylineText)
      if (renderer['longBylineText'] != null && renderer['longBylineText']['runs'] != null) {
        final runs = renderer['longBylineText']['runs'] as List;
        if (runs.isNotEmpty) {
           artist = runs[0]['text'];
        }
      } else if (renderer['shortBylineText'] != null && renderer['shortBylineText']['runs'] != null) {
         final runs = renderer['shortBylineText']['runs'] as List;
         if (runs.isNotEmpty) {
           artist = runs[0]['text'];
         }
      }

      // Thumbnails
      if (renderer['thumbnail'] != null && renderer['thumbnail']['thumbnails'] != null) {
        final thumbs = renderer['thumbnail']['thumbnails'] as List;
        if (thumbs.isNotEmpty) {
          image = thumbs.last['url'];
        }
      }

      return {
        'videoId': videoId,
        'title': title,
        'artist': artist,
        'image': image,
      };
    } catch (e) {
      print('Error parsing track: $e');
      return null;
    }
  }

  void dispose() {
    _yt.close();
  }
}
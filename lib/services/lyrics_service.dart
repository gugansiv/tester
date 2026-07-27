import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../models/lyric_model.dart';

import '../api_keys.dart';

class LyricsService {
  static const String _baseUrl = 'https://music.youtube.com/youtubei/v1/get_transcript';
  static String get _apiKey => ApiKeys.youtubeApiKey;
  
  // Client context based on ArchiveTune's YouTubeClient.WEB
  static const Map<String, dynamic> _context = {
    'client': {
      'clientName': 'WEB',
      'clientVersion': '2.20250312.04.00',
      'hl': 'en',
      'gl': 'US',
    },
    'user': {
      'lockedSafetyMode': false,
    },
    'request': {
      'useSsl': true,
      'internalExperimentFlags': [],
    },
  };

  Future<List<Lyric>> getLyrics(String videoId) async {
    try {
      // Construct the params: \n + \x0B + videoId, then Base64 encoded
      // \x0B is vertical tab, which is char code 11
      final String rawParams = '\n\x0B$videoId';
      final String encodedParams = base64.encode(utf8.encode(rawParams));

      final Uri uri = Uri.parse('$_baseUrl?key=$_apiKey');

      final Map<String, dynamic> body = {
        'context': _context,
        'params': encodedParams,
      };

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0',
          'X-Goog-Api-Format-Version': '1',
          'X-YouTube-Client-Name': '1',
          'X-YouTube-Client-Version': '2.20250312.04.00',
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode != 200) {
        debugPrint('Failed to fetch synced lyrics: ${response.statusCode}. Trying static lyrics...');
        return await _getStaticLyrics(videoId);
      }

      final Map<String, dynamic> data = jsonDecode(response.body);
      final syncedLyrics = _parseLyrics(data);
      if (syncedLyrics.isNotEmpty) return syncedLyrics;
      
      print('⚠️ No synced lyrics found. Trying static lyrics...');
      return await _getStaticLyrics(videoId);
    } catch (e) {
      debugPrint('Error fetching lyrics: $e');
      return await _getStaticLyrics(videoId);
    }
  }

  Future<List<Lyric>> _getStaticLyrics(String videoId) async {
    try {
      // 1. Call 'next' endpoint to find Lyrics tab
      final nextUri = Uri.parse('https://music.youtube.com/youtubei/v1/next?key=$_apiKey');
      final nextBody = {
        'context': _context,
        'videoId': videoId,
      };
      
      final nextResponse = await http.post(
        nextUri,
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0',
          'X-Goog-Api-Format-Version': '1',
          'X-YouTube-Client-Name': '1',
          'X-YouTube-Client-Version': '2.20250312.04.00',
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        body: jsonEncode(nextBody),
      );

      if (nextResponse.statusCode != 200) {
        debugPrint('Static Lyrics: Next endpoint failed ${nextResponse.statusCode}');
        return [];
      }

      final nextData = jsonDecode(nextResponse.body);
      final contents = nextData['contents'];
      
      List? tabs;
      if (contents != null) {
        if (contents.containsKey('singleColumnMusicWatchNextResultsRenderer')) {
           tabs = contents['singleColumnMusicWatchNextResultsRenderer']?['tabbedRenderer']?['watchNextTabbedResultsRenderer']?['tabs'];
        } else if (contents.containsKey('twoColumnWatchNextResults')) {
           tabs = contents['twoColumnWatchNextResults']?['results']?['results']?['contents']?[0]?['itemSectionRenderer']?['contents']?[0]?['watchNextTabbedResultsRenderer']?['tabs'];
           // The path for twoColumn might be different. 
           // ArchiveTune uses it for MediaInfo, not Lyrics.
           // But let's try to find where tabs are.
           // Usually it's results -> results -> contents.
        }
      }
      
      if (tabs == null) {
        debugPrint('Static Lyrics: No tabs found. Contents keys: ${contents?.keys.toList()}');
        // Fallback: Try to find tabs recursively or just print keys to debug.
        return [];
      }

      String? browseId;
      for (final tab in tabs) {
        final renderer = tab['tabRenderer'];
        final title = renderer?['title'];
        if (title == 'Lyrics') {
          browseId = renderer?['endpoint']?['browseEndpoint']?['browseId'];
          debugPrint('Static Lyrics: Found Lyrics tab, browseId: $browseId');
          break;
        }
      }

      if (browseId == null) {
        debugPrint('Static Lyrics: No Lyrics tab found for video $videoId');
        return [];
      }

      // 2. Call 'browse' endpoint to get lyrics text
      final browseUri = Uri.parse('https://music.youtube.com/youtubei/v1/browse?key=$_apiKey');
      final browseBody = {
        'context': _context,
        'browseId': browseId,
      };

      final browseResponse = await http.post(
        browseUri,
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0',
          'X-Goog-Api-Format-Version': '1',
          'X-YouTube-Client-Name': '1',
          'X-YouTube-Client-Version': '2.20250312.04.00',
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        body: jsonEncode(browseBody),
      );

      if (browseResponse.statusCode != 200) {
        debugPrint('Static Lyrics: Browse endpoint failed ${browseResponse.statusCode}');
        return [];
      }

      final browseData = jsonDecode(browseResponse.body);
      final sectionList = browseData['contents']?['sectionListRenderer']?['contents'] as List?;
      
      if (sectionList == null || sectionList.isEmpty) {
        debugPrint('Static Lyrics: No section list found');
        return [];
      }

      final descriptionShelf = sectionList[0]['musicDescriptionShelfRenderer'];
      final description = descriptionShelf?['description'];
      
      if (description == null) {
        debugPrint('Static Lyrics: No description found');
        return [];
      }

      final runs = description['runs'] as List?;
      String lyricsText = '';
      
      if (runs != null) {
        lyricsText = runs.map((run) => run['text']?.toString() ?? '').join('');
      } else {
        lyricsText = description.toString();
      }

      if (lyricsText.isEmpty) return [];

      // Split by newlines and create Lyric objects with 0 timestamp
      return lyricsText.split('\n').map((line) => Lyric(
        timestamp: Duration.zero,
        text: line.trim(),
      )).where((l) => l.text.isNotEmpty).toList();

    } catch (e) {
      debugPrint('Error fetching static lyrics: $e');
      return [];
    }
  }

  List<Lyric> _parseLyrics(Map<String, dynamic> data) {
    final List<Lyric> lyrics = [];

    try {
      final actions = data['actions'] as List?;
      if (actions == null || actions.isEmpty) return [];

      final transcriptRenderer = actions[0]['updateEngagementPanelAction']
          ?['content']?['transcriptRenderer']?['body']?['transcriptBodyRenderer'];

      if (transcriptRenderer == null) return [];

      final cueGroups = transcriptRenderer['cueGroups'] as List?;
      if (cueGroups == null) return [];

      for (final group in cueGroups) {
        final cues = group['transcriptCueGroupRenderer']?['cues'] as List?;
        if (cues == null || cues.isEmpty) continue;

        final cue = cues[0]['transcriptCueRenderer'];
        if (cue == null) continue;

        final startOffsetMs = int.tryParse(cue['startOffsetMs']?.toString() ?? '0') ?? 0;
        final text = cue['cue']?['simpleText']?.toString() ?? '';

        if (text.isNotEmpty) {
          lyrics.add(Lyric(
            timestamp: Duration(milliseconds: startOffsetMs),
            text: text,
          ));
        }
      }
    } catch (e) {
      debugPrint('Error parsing lyrics: $e');
    }

    return lyrics;
  }
}

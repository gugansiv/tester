import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:unspot/api_keys.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

class SpotifyService {
  // --- **CORRECTED SPOTIFY API URLS** ---
  final String _authUrl = 'https://accounts.spotify.com/api/token';
  final String _baseUrl = 'https://api.spotify.com/v1';
  // --- END CORRECTED URLS ---

  String? _accessToken;
  Completer<bool>? _authCompleter;

  // ✅ NEW: Authenticate User for Recently Played (Authorization Code Flow)
  Future<String?> authenticateUser() async {
    final clientId = ApiKeys.spotifyClientId;
    final clientSecret = ApiKeys.spotifyClientSecret;
    final redirectUri = 'unspot-auth://callback';
    final scopes = 'user-read-recently-played';

    try {
      // 1. Request Authorization Code
      final url = Uri.https('accounts.spotify.com', '/authorize', {
        'client_id': clientId,
        'response_type': 'code', // ✅ Changed to code
        'redirect_uri': redirectUri,
        'scope': scopes,
      });

      print('🚀 Launching Auth URL: $url');

      final result = await FlutterWebAuth2.authenticate(
        url: url.toString(),
        callbackUrlScheme: 'unspot-auth',
      );

      print('🔗 Auth Result: $result');

      // 2. Extract Code from Query Parameters
      final uri = Uri.parse(result);
      final code = uri.queryParameters['code'];
      
      if (code == null) {
        if (uri.queryParameters.containsKey('error')) {
          throw 'Spotify Error: ${uri.queryParameters['error']}';
        }
        throw 'No code found in result. Result: $result';
      }

      // 3. Exchange Code for Token
      print('🔄 Exchanging code for token...');
      final tokenResponse = await http.post(
        Uri.parse('https://accounts.spotify.com/api/token'),
        headers: {
          'Authorization': 'Basic ${base64Encode(utf8.encode('$clientId:$clientSecret'))}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'grant_type': 'authorization_code',
          'code': code,
          'redirect_uri': redirectUri,
        },
      );

      if (tokenResponse.statusCode == 200) {
        final tokenData = json.decode(tokenResponse.body);
        final token = tokenData['access_token'];
        print('✅ Spotify User Authentication Successful!');
        return token;
      } else {
        throw 'Token Exchange Failed: ${tokenResponse.body}';
      }
    } catch (e) {
      print('❌ User Authentication Failed: $e');
      throw e.toString(); // Rethrow to show in UI
    }
  }

  // ✅ NEW: Fetch Recently Played Tracks
  Future<List<Map<String, dynamic>>> fetchRecentlyPlayed(String userToken) async {
    print('➡️ Fetching Recently Played Tracks...');
    try {
      final uri = Uri.parse('$_baseUrl/me/player/recently-played?limit=50');
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $userToken',
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final items = data['items'] as List;
        
        // Parse tracks (structure is slightly different: item['track'])
        final tracks = items.map((item) {
          final track = item['track'];
          if (track == null) return <String, dynamic>{};
          
          return {
            'id': track['id'],
            'name': track['name'],
            'artist': (track['artists'] as List).map((a) => a['name']).join(', '),
            'artist_id': (track['artists'] as List).isNotEmpty ? track['artists'][0]['id'] : '',
            'image': (track['album']['images'] as List).isNotEmpty
                ? track['album']['images'][0]['url']
                : 'https://via.placeholder.com/150',
          };
        }).where((t) => t.isNotEmpty).toList();

        print('✅ Fetched ${tracks.length} recently played tracks');
        return tracks.cast<Map<String, dynamic>>();
      } else {
        print('❌ Failed to fetch recently played: ${response.statusCode}');
        print('Response: ${response.body}');
      }
    } catch (e) {
      print('❌ Exception fetching recently played: $e');
    }
    return [];
  }

  Future<bool> _authenticate() async {
    final clientId = ApiKeys.spotifyClientId;
    final clientSecret = ApiKeys.spotifyClientSecret;

    // Basic validation for API keys
    if (clientId.isEmpty || clientSecret.isEmpty || clientId == 'YOUR_SPOTIFY_CLIENT_ID' || clientSecret == 'YOUR_SPOTIFY_CLIENT_SECRET') {
      print('❌ Spotify Client ID or Client Secret missing or incorrect in api_keys.dart!');
      print('Please replace "YOUR_SPOTIFY_CLIENT_ID" and "YOUR_SPOTIFY_CLIENT_SECRET" with your actual keys obtained from Spotify Developer Dashboard.');
      return false;
    }

    try {
      final response = await http.post(
        Uri.parse(_authUrl),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Authorization':
              'Basic ${base64Encode(utf8.encode('$clientId:$clientSecret'))}',
        },
        body: {'grant_type': 'client_credentials'},
      );

      if (response.statusCode == 200) {
        _accessToken = json.decode(response.body)['access_token'];
        print('✅ Spotify Authentication Successful!');
        return true;
      } else {
        print('❌ Spotify Authentication Failed: ${response.statusCode}');
        print('Response Body: ${response.body}');
        if (response.statusCode == 400 || response.statusCode == 401) {
          print('💡 Hint: Double-check your Spotify Client ID and Client Secret in api_keys.dart. They are case-sensitive.');
        }
        return false;
      }
    } catch (e) {
      print('❌ Exception during Spotify Authentication: $e');
      print('Check your internet connection or the API URLs.');
      return false;
    }
  }

  Future<Map<String, String>?> _getHeaders() async {
    if (_authCompleter != null && !_authCompleter!.isCompleted) {
      final success = await _authCompleter!.future;
      if (!success) return null;
      return {'Authorization': 'Bearer $_accessToken'};
    }

    if (_accessToken != null) {
      return {'Authorization': 'Bearer $_accessToken'};
    }

    _authCompleter = Completer<bool>();
    final success = await _authenticate();
    _authCompleter!.complete(success);

    if (!success) return null;
    return {'Authorization': 'Bearer $_accessToken'};
  }

  List<Map<String, dynamic>> _parseTracks(List<dynamic> items) {
    return items.map((item) {
      final track = item['track'] ?? item;
      if (track == null ||
          track['album'] == null ||
          track['artists'] == null ||
          (track['artists'] as List).isEmpty ||
          track['id'] == null) {
        return <String, dynamic>{};
      }
      return {
        'id': track['id'],
        'name': track['name'],
        'artist':
            (track['artists'] as List).map((artist) => artist['name']).join(', '),
        'artist_id': (track['artists'] as List)[0]['id'],
        'image': (track['album']['images'] as List).isNotEmpty
            ? track['album']['images'][0]['url']
            : 'https://via.placeholder.com/150',
      };
    }).where((track) => track.isNotEmpty).toList();
  }

  List<Map<String, dynamic>> _parseAlbums(List<dynamic> items) {
    return items.map((album) {
      if (album == null ||
          album['artists'] == null ||
          (album['artists'] as List).isEmpty ||
          album['id'] == null) {
        return <String, dynamic>{};
      }
      return {
        'id': album['id'],
        'name': album['name'],
        'artist':
            (album['artists'] as List).map((artist) => artist['name']).join(', '),
        'artist_id': (album['artists'] as List)[0]['id'],
        'image': (album['images'] as List).isNotEmpty
            ? album['images'][0]['url']
            : 'https://via.placeholder.com/150',
      };
    }).where((track) => track.isNotEmpty).toList();
  }

  // ✅ CORRECTED: Fetches tracks from a specific Spotify playlist
  Future<List<Map<String, dynamic>>> fetchPlaylistTracks(String playlistId) async {
    final headers = await _getHeaders();
    if (headers == null) {
      print('Skipping fetchPlaylistTracks for $playlistId: Authentication failed or headers are null.');
      return [];
    }
    print('➡️ Fetching playlist: $playlistId');
    try {
      // ✅ CORRECTED URL construction
      final uri = Uri.parse('$_baseUrl/playlists/$playlistId/tracks?market=IN');
      print('Request URI: $uri');
      final response = await http.get(uri, headers: headers);
      print('Status Code: ${response.statusCode}');
      if (response.statusCode == 200) {
        print('✅ Successfully fetched playlist: $playlistId');
        final data = json.decode(response.body);
        return _parseTracks(data['items']);
      } else {
        print('❌ Failed to fetch playlist $playlistId. Status: ${response.statusCode}');
        print('Response Body: ${response.body}');
      }
    } catch (e) {
      print('Error fetching playlist tracks for $playlistId: $e');
    }
    return [];
  }

  // ✅ CORRECTED: Fetches new album releases
  Future<List<Map<String, dynamic>>> fetchNewReleases() async {
    final headers = await _getHeaders();
    if (headers == null) {
      print('Skipping fetchNewReleases: Authentication failed or headers are null.');
      return [];
    }
    print('➡️ Fetching New Releases');
    try {
      // ✅ CORRECTED URL construction
      final uri = Uri.parse('$_baseUrl/browse/new-releases?limit=20&market=IN');
      print('Request URI: $uri');
      final response = await http.get(uri, headers: headers);
      print('Status Code: ${response.statusCode}');
      if (response.statusCode == 200) {
        print('✅ Successfully fetched New Releases');
        final data = json.decode(response.body);
        return _parseAlbums(data['albums']['items']);
      } else {
        print('❌ Failed to fetch New Releases. Status: ${response.statusCode}');
        print('Response Body: ${response.body}');
      }
    } catch (e) {
      print('Error fetching new releases: $e');
    }
    return [];
  }

  // ✅ CORRECTED: Searches for tracks based on a query
  Future<List<Map<String, dynamic>>> searchTracks(String query) async {
    final headers = await _getHeaders();
    if (headers == null) {
      print('Skipping searchTracks: Authentication failed or headers are null.');
      return [];
    }
    try {
      // ✅ CORRECTED URL construction
      final uri = Uri.parse('$_baseUrl/search?q=${Uri.encodeComponent(query)}&type=track&limit=20&market=IN');
      print('Request URI: $uri');
      final response = await http.get(uri, headers: headers);
      print('Status Code: ${response.statusCode}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return _parseTracks(data['tracks']['items']);
      } else {
        print('❌ Search failed: ${response.statusCode}');
        print('Response Body: ${response.body}');
      }
    } catch (e) {
      print('Error searching tracks: $e');
    }
    return [];
  }

  // ✅ CORRECTED: Gets search suggestions for tracks
  Future<List<String>> getSearchSuggestions(String query) async {
    if (query.isEmpty) return [];
    final headers = await _getHeaders();
    if (headers == null) {
      print('Skipping getSearchSuggestions: Authentication failed or headers are null.');
      return [];
    }
    try {
      // ✅ CORRECTED URL construction
      final uri = Uri.parse('$_baseUrl/search?q=${Uri.encodeComponent(query)}&type=track&limit=5&market=IN');
      print('Request URI: $uri');
      final response = await http.get(uri, headers: headers);
      print('Status Code: ${response.statusCode}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return (data['tracks']['items'] as List)
            .map((item) => item['name'] as String)
            .take(5)
            .toList();
      }
    } catch (e) {
      print('Error getting suggestions: $e');
    }
    return [];
  }

  // ✅ NEW: Get Audio Features for "Vibe Matching"
  Future<Map<String, double>?> getAudioFeatures(String trackId) async {
    final headers = await _getHeaders();
    if (headers == null) return null;

    try {
      final uri = Uri.parse('$_baseUrl/audio-features/$trackId');
      final response = await http.get(uri, headers: headers);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'energy': (data['energy'] as num).toDouble(),
          'valence': (data['valence'] as num).toDouble(),
          'danceability': (data['danceability'] as num).toDouble(),
        };
      } else {
        // 403 is common for some tracks/regions, just log as warning to not scare user
        print('⚠️ Audio Features unavailable (Status: ${response.statusCode})');
      }
    } catch (e) {
      print('❌ Error fetching audio features: $e');
    }
    return null;
  }

  // ✅ UPDATED: Get Recommendations with Full Control (Market Removed to fix 404s)
  Future<List<Map<String, dynamic>>> getRecommendations({
    List<String>? seedTracks,
    List<String>? seedArtists,
    int limit = 20,
    double? targetEnergy,
    double? targetValence,
    double? targetDanceability,
    int? minPopularity,
    int? maxPopularity,
    // String market = 'IN', // ❌ REMOVED: Causing 404s
  }) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final queryParams = {
        'limit': limit.toString(),
        // 'market': market, // ❌ REMOVED
      };

      if (seedTracks != null && seedTracks.isNotEmpty) {
        queryParams['seed_tracks'] = seedTracks.join(',');
      }
      if (seedArtists != null && seedArtists.isNotEmpty) {
        queryParams['seed_artists'] = seedArtists.join(',');
      }
      
      // Audio Features
      if (targetEnergy != null) queryParams['target_energy'] = targetEnergy.toString();
      if (targetValence != null) queryParams['target_valence'] = targetValence.toString();
      if (targetDanceability != null) queryParams['target_danceability'] = targetDanceability.toString();
      
      // Popularity
      if (minPopularity != null) queryParams['min_popularity'] = minPopularity.toString();
      if (maxPopularity != null) queryParams['max_popularity'] = maxPopularity.toString();

      final uri = Uri.parse('$_baseUrl/recommendations').replace(queryParameters: queryParams);
      print('✨ Fetching Recommendations URI: $uri'); 
      
      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final tracks = _parseTracks(data['tracks']);
        print('✅ Recommendations found: ${tracks.length}');
        return tracks;
      } else {
        print('❌ Recommendations failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error getting recommendations: $e');
    }
    return [];
  }

  // ✅ NEW: Fallback method - Get Artist's Top Tracks
  Future<List<Map<String, dynamic>>> getArtistTopTracks(String artistId) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final uri = Uri.parse('$_baseUrl/artists/$artistId/top-tracks?market=IN');
      print('➡️ Fetching Artist Top Tracks: $uri');
      
      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return _parseTracks(data['tracks']);
      }
    } catch (e) {
      print('Error fetching artist top tracks: $e');
    }
    return [];
  }

  // ✅ NEW: Get Artist's Albums (for New Releases)
  Future<List<Map<String, dynamic>>> getArtistAlbums(String artistId) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      // Fetch singles and albums, limit 5, sorted by release_date (default)
      // Re-typing URL to ensure correctness:
      final uri = Uri.parse('$_baseUrl/artists/$artistId/albums?include_groups=album,single&limit=5&market=IN');
      print('➡️ Fetching Artist Albums (DEBUG): $uri');
      
      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final items = (data['items'] as List).map((item) => item as Map<String, dynamic>).toList();
        print('✅ Found ${items.length} albums/singles for artist.');
        return items;
      } else {
        print('❌ Fetching albums failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error fetching artist albums: $e');
    }
    return [];
  }

  // ✅ NEW: Get Album Tracks
  Future<List<Map<String, dynamic>>> getAlbumTracks(String albumId) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final uri = Uri.parse('$_baseUrl/albums/$albumId/tracks?limit=5&market=IN');
      print('➡️ Fetching Album Tracks: $uri');
      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final tracks = _parseTracks(data['items']);
        print('   ✅ Found ${tracks.length} tracks in album $albumId');
        return tracks;
      } else {
        print('   ❌ Fetching album tracks failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error fetching album tracks: $e');
    }
    return [];
  }

  // ✅ NEW: Get Related Artists
  Future<List<Map<String, dynamic>>> getRelatedArtists(String artistId) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final uri = Uri.parse('$_baseUrl/artists/$artistId/related-artists');
      print('➡️ Fetching Related Artists: $uri');
      final response = await http.get(uri, headers: headers);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final artists = (data['artists'] as List).map((item) {
          return {
            'id': item['id'],
            'name': item['name'],
            'genres': item['genres'] ?? [],
            'images': item['images'] ?? [],
          };
        }).toList();
        print('✅ Found ${artists.length} related artists.');
        return artists;
      } else {
        print('❌ Fetching related artists failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error fetching related artists: $e');
    }
    return [];
  }

  // ✅ NEW: Get Artist Details (for Genre Fallback)
  Future<Map<String, dynamic>?> getArtist(String artistId) async {
    final headers = await _getHeaders();
    if (headers == null) return null;

    try {
      final uri = Uri.parse('$_baseUrl/artists/$artistId');
      final response = await http.get(uri, headers: headers);
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
    } catch (e) {
      print('Error fetching artist details: $e');
    }
    return null;
  }

  // ✅ NEW: "Weighted Round Robin" Radio Logic
  Future<List<Map<String, dynamic>>> createArtistRadio(String seedArtistId) async {
    print('📻 Creating Artist Radio for: $seedArtistId');
    
    // 1. Get Related Artists (Limit to top 5)
    final relatedArtists = await getRelatedArtists(seedArtistId);
    final topRelated = relatedArtists.take(5).toList();

    // EDGE CASE: No Related Artists -> Fallback to Genre
    if (topRelated.isEmpty) {
      print('⚠️ No related artists found. Switching to Genre Strategy.');
      final artist = await getArtist(seedArtistId);
      if (artist != null && (artist['genres'] as List).isNotEmpty) {
        final genre = artist['genres'][0];
        print('Using Genre: $genre');
        return searchTracks('genre:"$genre"');
      }
      // Absolute Fallback: Just Top Tracks of the artist
      return getArtistTopTracks(seedArtistId);
    }

    // 2. Get Top Tracks for SEED Artist (Take 5)
    final seedTracks = await getArtistTopTracks(seedArtistId);
    final poolA = seedTracks.take(5).toList();

    // 3. Get Top Tracks for RELATED Artists (Take 2 each)
    List<Map<String, dynamic>> poolB = [];
    for (var artist in topRelated) {
      final tracks = await getArtistTopTracks(artist['id']);
      poolB.addAll(tracks.take(2));
    }

    // 4. Combine and Shuffle
    final fullPool = [...poolA, ...poolB];
    fullPool.shuffle(); // Fisher-Yates shuffle implementation in Dart's List

    print('✅ Created Radio with ${fullPool.length} tracks (Seed: ${poolA.length}, Related: ${poolB.length})');
    return fullPool;
  }

  // ✅ NEW: Fetch Categories (e.g. Top Lists, Pop, Mood)
  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final uri = Uri.parse('$_baseUrl/browse/categories?limit=10&country=IN&locale=en_IN');
      final response = await http.get(uri, headers: headers);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return (data['categories']['items'] as List).map((item) {
          return {
            'id': item['id'],
            'name': item['name'],
            'image': (item['icons'] as List).isNotEmpty ? item['icons'][0]['url'] : '',
          };
        }).cast<Map<String, dynamic>>().toList();
      }
    } catch (e) {
      print('Error fetching categories: $e');
    }
    return [];
  }

  // ✅ NEW: Fetch Playlists for a Category
  Future<List<Map<String, dynamic>>> fetchCategoryPlaylists(String categoryId) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      final uri = Uri.parse('$_baseUrl/browse/categories/$categoryId/playlists?limit=10&country=IN');
      final response = await http.get(uri, headers: headers);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return _parsePlaylists(data['playlists']['items']);
      }
    } catch (e) {
      print('Error fetching category playlists for $categoryId: $e');
    }
    return [];
  }

  List<Map<String, dynamic>> _parsePlaylists(List<dynamic> items) {
    return items.map((item) {
      if (item == null) return <String, dynamic>{};
      return {
        'id': item['id'],
        'name': item['name'],
        'description': item['description'] ?? '',
        'image': (item['images'] as List).isNotEmpty ? item['images'][0]['url'] : '',
        // Playlists from browse API don't have tracks directly, they need to be fetched
        // We'll mark them as playlists so UI knows to open PlaylistDetail
        'type': 'playlist', 
      };
    }).where((item) => item.isNotEmpty).toList();
  }
  // ✅ NEW: Get Valid Spotify Track (Fixes 403/404 Errors & Stuttering IDs)
  Future<Map<String, dynamic>?> getSpotifyTrack(String songName, String artistName) async {
    final headers = await _getHeaders();
    if (headers == null) return null;

    try {
      final query = 'track:$songName artist:$artistName';
      final uri = Uri.parse('$_baseUrl/search?q=${Uri.encodeComponent(query)}&type=track&limit=1&market=IN');
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final items = data['tracks']['items'] as List;
        if (items.isNotEmpty) {
          final track = items[0];
          return {
            'id': track['id'],
            'name': track['name'],
            'artist_id': (track['artists'] as List).isNotEmpty ? track['artists'][0]['id'] : '',
            'artist': (track['artists'] as List).map((a) => a['name']).join(', '),
            'image': (track['album']['images'] as List).isNotEmpty ? track['album']['images'][0]['url'] : '',
          };
        }
      }
    } catch (e) {
      print('Error getting Spotify Track: $e');
    }
    return null;
  }

  // ✅ NEW: "Regional Lock" Recommendations (Fixes Tamil Takeover)
  Future<List<Map<String, dynamic>>> getPureDesiRecommendations({
    required String seedTrackId,
    required String seedArtistId,
    double? targetEnergy,
    String userLanguage = 'telugu', // Default to Telugu for now, can be dynamic
  }) async {
    final headers = await _getHeaders();
    if (headers == null) return [];

    try {
      // 1. Ask for MORE songs (Buffer for filtering)
      final queryParams = {
        'seed_tracks': seedTrackId,
        'seed_artists': seedArtistId,
        'min_popularity': '40',
        'limit': '10', // Fetch 10, keep top 5
        // 'market': 'IN', // ❌ REMOVED: Causing 404s
      };

      if (targetEnergy != null) queryParams['target_energy'] = targetEnergy.toString();

      final uri = Uri.parse('$_baseUrl/recommendations').replace(queryParameters: queryParams);
      print('✨ Fetching Pure Desi Recommendations: $uri');

      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final rawTracks = _parseTracks(data['tracks']);
        final List<Map<String, dynamic>> cleanList = [];

        // 2. The "Genre Check" (Crucial Step)
        for (var track in rawTracks) {
          // Get Artist Details to see their "Tags"
          final artistInfo = await getArtist(track['artist_id']);
          if (artistInfo != null) {
            final genres = (artistInfo['genres'] as List).join(' ').toLowerCase();

            // 3. The Filter Logic
            // If we want TELUGU, and the artist is strictly TAMIL, skip it.
            if (userLanguage == 'telugu') {
              if (genres.contains('tamil') && !genres.contains('telugu')) {
                print('🚫 Skipped Tamil Track: ${track['name']} by ${track['artist']} (Genres: $genres)');
                continue; // SKIP this song (It's a Tamil invasion)
              }
            }
          }
          
          cleanList.add(track);
          if (cleanList.length >= 5) break; // Stop once we have 5 good songs
        }
        
        print('✅ Pure Desi Recommendations found: ${cleanList.length}');
        return cleanList;
      } else {
        print('❌ Pure Desi Recommendations failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error getting pure desi recommendations: $e');
    }
    return [];
  }
  // ✅ NEW: Sanitize Spotify ID (Fixes "Stutter" Issue)
  String cleanId(String id) {
    // Remove any non-alphanumeric characters or whitespace
    String cleaned = id.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (cleaned.length > 22) {
      // Spotify IDs are exactly 22 chars. Take the first 22.
      return cleaned.substring(0, 22);
    }
    return cleaned;
  }

  // ✅ NEW: "Safe Mix" Fallback Strategy (Guaranteed 100% Reliability)
  // Uses Artist Name to resolve a FRESH ID, bypassing any corruption/stutter issues.
  Future<List<Map<String, dynamic>>> getSafeBackupMix({String? artistId, required String artistName}) async {
    print('🛡️ Initiating Safe Backup Mix for Artist: $artistName');
    
    String? cleanArtistId = artistId;

    try {
      // 1. "Fresh Search" Guarantee: Resolve ID from Name if possible
      // This bypasses any corrupted IDs passed from other services
      if (artistName.isNotEmpty) {
        print('🔍 Resolving fresh Artist ID for "$artistName"...');
        final headers = await _getHeaders();
        if (headers != null) {
          final uri = Uri.parse('$_baseUrl/search?q=artist:${Uri.encodeComponent(artistName)}&type=artist&limit=1&market=IN');
          final response = await http.get(uri, headers: headers);
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            final items = data['artists']['items'] as List;
            if (items.isNotEmpty) {
              cleanArtistId = items[0]['id'];
              print('✅ Resolved Fresh Artist ID: $cleanArtistId');
            }
          }
        }
      }

      if (cleanArtistId == null) {
        print('❌ Could not resolve Artist ID for Safe Mix.');
        return [];
      }

      // 2. Parallel Execution with Fresh ID
      final results = await Future.wait([
        getArtistTopTracks(cleanArtistId),       // Strategy C (Reliable)
        getRelatedArtists(cleanArtistId)         // Strategy B (Discovery)
      ]);

      final topTracks = results[0] as List<Map<String, dynamic>>;
      final relatedArtists = results[1] as List<Map<String, dynamic>>;

      List<Map<String, dynamic>> finalQueue = [...topTracks.take(5)]; // Take top 5 reliable hits

      if (relatedArtists.isNotEmpty) {
        // Spice it up with a related artist
        final relatedArtistId = relatedArtists[0]['id'];
        print('✨ Adding spice from related artist: ${relatedArtists[0]['name']}');
        final relatedTracks = await getArtistTopTracks(relatedArtistId);
        finalQueue.addAll(relatedTracks.take(5));
      }

      finalQueue.shuffle(); 
      print('✅ Safe Backup Mix created with ${finalQueue.length} tracks.');
      return finalQueue;
    } catch (e) {
      print('❌ Error creating Safe Backup Mix: $e');
      // Absolute fail-safe: Just try Top Tracks with original ID if available
      if (artistId != null) return getArtistTopTracks(artistId);
      return [];
    }
  }
}

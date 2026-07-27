import 'package:flutter/material.dart';
import '../services/spotify_service.dart';
import 'package:hive_flutter/hive_flutter.dart';

class SpotifyProvider with ChangeNotifier {
  final SpotifyService _service;

  SpotifyProvider({required SpotifyService spotifyService})
      : _service = spotifyService;

  Map<String, List<Map<String, dynamic>>> _sections = {};
  Map<String, List<Map<String, dynamic>>> get sections => _sections;

  bool _loading = true;
  bool get isLoading => _loading;

  // ✅ FIXED: Added New Releases and removed duplicate
  static const Map<String, String> _playlistSections = {
    'New Releases': 'NEW_RELEASES', // Special key for fetchNewReleases()
    'Recommended For You': 'RECOMMENDED_FOR_YOU', // Special key for fetchRecommendations()
    'Top 50 - Global': '37i9dQZEVXbMDoHDwVN2tF',
    'Best of New Hits 2025 | INDIA': '4VxLLwRnF6c7sY6FrKWFgK',
    'India Top 50': '2iBlLqQ3c78xI30xvX4YGM',
    'Viral 50 India': '6Rq9KAvMDxeT2vGY8rqXwC',
    'Today\'s Top Hits India': '4gNKqIAP1TAA0psJmNnyYE',
    'Rock/Electronic/Industrial Mix': '6EWEqhfK6bIpmhQ5rQM4N3',
    'Best IDs of 2024': '37i9dQZF1DX1ydNo6TM2M7',
    'New Discoveries': '14s2duEKAaFThD5MPteVV9',
    'i-D\'s Best New Music': '24ZiJp4ZWkhG1n055mbkIA',
    'Pop Rising': '37i9dQZF1DWUa8ZRTfalHk',
    'India Top 40': '3Ovo3cDhUg4ad8MSpkeIfn',
    'Trending India | English': '3vaFOIAhoVXb1nnw0uhylC',
    'RapCaviar': '37i9dQZF1DX0XUsuxWHRQd',
    'Today\'s Bollywood Hits': '37i9dQZF1DX0XUfTFmNBRM',
  };

  Future<void> loadHomeSections() async {
    _loading = true;
    notifyListeners();

    try {
      print('🔄 Starting to load ${_playlistSections.length} sections...');
      
      // ✅ FIXED: Individual error handling for each section
      final List<Future<MapEntry<String, List<Map<String, dynamic>>>>> futures = [];
      
      for (final entry in _playlistSections.entries) {
        if (entry.value == 'NEW_RELEASES') {
          futures.add(_fetchNewReleasesEntry(entry.key));
        } else if (entry.value == 'RECOMMENDED_FOR_YOU') {
          futures.add(_fetchRecommendedEntry(entry.key));
        } else {
          futures.add(_fetchPlaylistEntry(entry.key, entry.value));
        }
      }

      final results = await Future.wait(futures);
      
      // ✅ FIXED: Filter out empty results
      final newSections = Map.fromEntries(
        results.where((entry) => entry.value.isNotEmpty)
      );

      if (newSections.isNotEmpty) {
        _sections = newSections;
        // 💾 Cache the results
        try {
          var box = await Hive.openBox('home_cache');
          await box.put('sections', _sections);
          print('💾 Cached ${_sections.length} sections');
        } catch (e) {
          print('⚠️ Failed to cache sections: $e');
        }
      } else {
        throw Exception('No sections loaded');
      }
      
      print('✅ Successfully loaded ${_sections.length} sections with content');
      
    } catch (e) {
      print('❌ Error loading home sections: $e');
      // 📦 Load from cache on error
      try {
        var box = await Hive.openBox('home_cache');
        if (box.containsKey('sections')) {
          final cached = box.get('sections');
          _sections = (cached as Map).map((key, value) {
            return MapEntry(
              key.toString(),
              (value as List).map((item) => Map<String, dynamic>.from(item as Map)).toList(),
            );
          });
          print('📦 Loaded ${_sections.length} sections from cache');
        }
      } catch (cacheError) {
        print('❌ Failed to load from cache: $cacheError');
        _sections = {};
      }
    }

    _loading = false;
    notifyListeners();
  }

  // ✅ NEW: Individual playlist fetch with error handling
  Future<MapEntry<String, List<Map<String, dynamic>>>> _fetchPlaylistEntry(
    String sectionName, 
    String playlistId
  ) async {
    try {
      final tracks = await _service.fetchPlaylistTracks(playlistId);
      if (tracks.isNotEmpty) {
        print('✅ Loaded $sectionName: ${tracks.length} tracks');
      } else {
        print('⚠️ $sectionName returned no tracks');
      }
      return MapEntry(sectionName, tracks);
    } catch (e) {
      print('❌ Failed to fetch $sectionName: $e');
      return MapEntry(sectionName, <Map<String, dynamic>>[]);
    }
  }

  // ✅ NEW: New Releases fetch with error handling
  Future<MapEntry<String, List<Map<String, dynamic>>>> _fetchNewReleasesEntry(
    String sectionName
  ) async {
    try {
      final albums = await _service.fetchNewReleases();
      if (albums.isNotEmpty) {
        print('✅ Loaded $sectionName: ${albums.length} albums');
      } else {
        print('⚠️ $sectionName returned no albums');
      }
      return MapEntry(sectionName, albums);
    } catch (e) {
      print('❌ Failed to fetch $sectionName: $e');
      return MapEntry(sectionName, <Map<String, dynamic>>[]);
    }
  }

  // ✅ NEW: Recommended For You fetch with dynamic seeding
  Future<MapEntry<String, List<Map<String, dynamic>>>> _fetchRecommendedEntry(
    String sectionName
  ) async {
    try {
      // 1. Get a seed track from "India Top 50" (2iBlLqQ3c78xI30xvX4YGM)
      // We use a fixed playlist to get a reliable seed, but pick a random track from it
      final topTracks = await _service.fetchPlaylistTracks('2iBlLqQ3c78xI30xvX4YGM');
      
      if (topTracks.isNotEmpty) {
        // Pick a random track as seed
        topTracks.shuffle();
        final seedTrack = topTracks.first;
        
        print('🎲 Recommended Seed: ${seedTrack['name']} by ${seedTrack['artist']}');
        
        final recommendations = await _service.getRecommendations(
          seedTracks: [seedTrack['id']],
          limit: 20,
        );

        if (recommendations.isNotEmpty) {
           print('✅ Loaded $sectionName: ${recommendations.length} tracks');
           return MapEntry(sectionName, recommendations);
        }
      }
      
      print('⚠️ $sectionName returned no tracks (Seed failed)');
      return MapEntry(sectionName, <Map<String, dynamic>>[]);
    } catch (e) {
      print('❌ Failed to fetch $sectionName: $e');
      return MapEntry(sectionName, <Map<String, dynamic>>[]);
    }
  }
}
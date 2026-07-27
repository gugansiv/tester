import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/playback_modes.dart';
import '../services/spotify_service.dart';
import 'youtube_service.dart';
import 'history_service.dart';
import 'audio_player_service.dart';
import 'jiosaavn_service.dart';
import 'library_service.dart';
import 'download_service.dart';
import 'lyrics_service.dart';
import '../models/lyric_model.dart';

class PlayerService with ChangeNotifier, WidgetsBindingObserver {
  final SpotifyService _spotifyService;
  final LibraryService _libraryService;
  final DownloadService _downloadService;
  final YoutubeSearchService _youtubeSearchService = YoutubeSearchService();
  final JioSaavnService _jioSaavnService = JioSaavnService();
  final HistoryService _historyService = HistoryService();
  final AudioPlayerService _audioPlayerService;

  PlayerService({
    required SpotifyService spotifyService,
    required AudioPlayerService audioPlayerService,
    required LibraryService libraryService,
    required DownloadService downloadService,
  })  : _spotifyService = spotifyService,
        _audioPlayerService = audioPlayerService,
        _libraryService = libraryService,
        _downloadService = downloadService {
    _setupAudioPlayerListeners();
    _setupCustomActionListeners();
    WidgetsBinding.instance.addObserver(this);
    _restoreState(); // ✅ Restore state on startup
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      print('📱 App detached, saving state...');
      _saveState(); // ✅ Save state before exit
      _audioPlayerService.stop();
    } else if (state == AppLifecycleState.paused) {
      _saveState(); // ✅ Save state on background
    }
  }

  // ✅ NEW: Save State to Hive
  Future<void> _saveState() async {
    try {
      var box = await Hive.openBox('player_state');
      
      if (_currentTrack != null) {
        await box.put('currentTrack', _currentTrack);
        await box.put('position', _audioPlayerService.position.inSeconds);
      }
      
      if (_playbackQueue.isNotEmpty) {
        // Convert List<Map> to List<dynamic> for Hive
        await box.put('queue', _playbackQueue);
        await box.put('queueIndex', _currentQueueIndex);
      }
      
      await box.put('isShuffle', _isShuffleActive);
      await box.put('repeatMode', _repeatMode.index);
      
      print('💾 Player State Saved: ${_currentTrack?['name']} at ${_audioPlayerService.position.inSeconds}s');
    } catch (e) {
      print('❌ Error saving player state: $e');
    }
  }

  // State Variables
  Map<String, dynamic>? _currentTrack;
  bool _isLoading = false;
  bool _isFetchingRecommendations = false; // ✅ New flag
  List<Map<String, dynamic>> _playbackQueue = [];
  int _currentQueueIndex = -1;
  bool _isShuffleActive = false;
  RepeatMode _repeatMode = RepeatMode.off;
  List<int> _shuffledIndices = [];
  String _currentMood = 'Dynamic';
  Duration _restoredPosition = Duration.zero; // ✅ New variable

  // Getters
  AudioPlayerService get audioPlayer => _audioPlayerService;
  Map<String, dynamic>? get currentTrack => _currentTrack;
  bool get isLoading => _isLoading;
  List<Map<String, dynamic>> get playbackQueue => _playbackQueue;
  int get currentQueueIndex => _currentQueueIndex;
  bool get isShuffleActive => _isShuffleActive;
  RepeatMode get repeatMode => _repeatMode;
  DownloadService get downloadService => _downloadService;
  String get currentMood => _currentMood;

  // ✅ NEW: Restore State from Hive
  Future<void> _restoreState() async {
    try {
      var box = await Hive.openBox('player_state');
      
      if (box.containsKey('queue')) {
        final queueData = box.get('queue');
        if (queueData is List) {
          _playbackQueue = queueData.map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      
      if (box.containsKey('queueIndex')) {
        _currentQueueIndex = box.get('queueIndex') ?? 0;
      }

      if (box.containsKey('currentTrack')) {
        final trackData = box.get('currentTrack');
        if (trackData is Map) {
          _currentTrack = Map<String, dynamic>.from(trackData);
          
          // Restore UI immediately
          notifyListeners();
          
          // Restore Audio Player (Paused)
          final positionSeconds = box.get('position', defaultValue: 0);
          _restoredPosition = Duration(seconds: positionSeconds); // ✅ Save for resume
          
          print('♻️ Player State Restored: ${_currentTrack?['name']} at $positionSeconds s');
        }
      }
      
      _isShuffleActive = box.get('isShuffle', defaultValue: false);
      if (_isShuffleActive) _generateShuffledIndices();
      
      final repeatIndex = box.get('repeatMode', defaultValue: 0);
      _repeatMode = RepeatMode.values[repeatIndex];
      
      notifyListeners();
    } catch (e) {
      print('❌ Error restoring player state: $e');
    }
  }

  void _setupAudioPlayerListeners() {
    _audioPlayerService.playerStateStream.listen((playerState) {
      if (playerState.processingState == ProcessingState.completed) {
        print('🎵 Track finished, skipping to next...');
        skipToNext(isAuto: true);
      }
      notifyListeners();
    });
  }

  void _setupCustomActionListeners() {
    _audioPlayerService.customActionStream.listen((action) {
      if (action == 'like' || action == 'unlike') {
        if (_currentTrack != null) {
          _libraryService.toggleLike(_currentTrack!);
          _audioPlayerService.setLiked(_libraryService.isLiked(_currentTrack!['id']));
          notifyListeners();
        }
      }
    });

    // Listen for Lockscreen/Notification Skip Events
    _audioPlayerService.skipStream.listen((action) {
      if (action == 'next') {
        print('⏭️ Lockscreen Next Pressed');
        skipToNext();
      } else if (action == 'previous') {
        print('⏮️ Lockscreen Previous Pressed');
        skipToPrevious();
      }
    });
  }

  // Public Methods

  void setMood(String mood) {
    _currentMood = mood;
    notifyListeners();
    print('✨ Mood set to: $mood');
  }

  void toggleShuffle() {
    _isShuffleActive = !_isShuffleActive;
    print('🔀 Shuffle ${_isShuffleActive ? 'ON' : 'OFF'}');
    if (_isShuffleActive) {
      _generateShuffledIndices();
    } else {
      _shuffledIndices.clear();
    }
    notifyListeners();
  }

  void _generateShuffledIndices() {
    _shuffledIndices = List.generate(_playbackQueue.length, (i) => i);
    _shuffledIndices.shuffle();
    // Ensure current song is first if playing
    if (_currentQueueIndex != -1 && _currentQueueIndex < _playbackQueue.length) {
      _shuffledIndices.remove(_currentQueueIndex);
      _shuffledIndices.insert(0, _currentQueueIndex);
    }
  }

  void playNext(Map<String, dynamic> song) {
    if (_playbackQueue.isEmpty) {
      playQueue([song], 0);
      return;
    }
    final insertIndex = _currentQueueIndex + 1;
    _playbackQueue.insert(insertIndex, song);
    if (_isShuffleActive) _generateShuffledIndices();
    notifyListeners();
    print('✅ Added "${song['name']}" to play next');
  }

  void addToQueue(Map<String, dynamic> song) {
    if (_playbackQueue.isEmpty) {
      playQueue([song], 0);
      return;
    }
    _playbackQueue.add(song);
    if (_isShuffleActive) _generateShuffledIndices();
    notifyListeners();
    print('✅ Added "${song['name']}" to queue');
  }

  String getQueueInfo() {
    if (_playbackQueue.isEmpty) return 'Queue is empty';
    return 'Queue: ${_currentQueueIndex + 1}/${_playbackQueue.length} tracks';
  }

  void toggleRepeat() {
    if (_repeatMode == RepeatMode.off) {
      _repeatMode = RepeatMode.all;
    } else if (_repeatMode == RepeatMode.all) {
      _repeatMode = RepeatMode.one;
    } else {
      _repeatMode = RepeatMode.off;
    }
    print('🔁 Repeat Mode: $_repeatMode');
    notifyListeners();
  }

  Future<void> playQueue(List<Map<String, dynamic>> queue, int index) async {
    _playbackQueue = queue;
    _currentQueueIndex = index;
    if (_isShuffleActive) _generateShuffledIndices();
    notifyListeners();
    await _playSongInternal(queue[index]);
  }

  // ✅ NEW: Play a single track and enable Autoplay (Smart Queue)
  Future<void> playTrack(Map<String, dynamic> track) async {
    _playbackQueue = [track];
    _currentQueueIndex = 0;
    _shuffledIndices.clear(); // Reset shuffle for single track
    notifyListeners();
    
    // 1. Start playing the track immediately
    await _playSongInternal(track);

    // 2. Fetch recommendations in the background to populate the queue
    _isFetchingRecommendations = false; // ✅ Force reset to ensure new fetch happens
    _fetchRecommendationsAndAppend(track);
  }

  Future<void> _fetchRecommendationsAndAppend(Map<String, dynamic> seedTrack) async {
    if (_isFetchingRecommendations) return;
    _isFetchingRecommendations = true;
    
    final seedTrackId = seedTrack['id'];
    final seedArtistId = seedTrack['artist_id'];
    print('✨ Fetching Recommendations... Seed: ${seedTrack['name']}');
    
    try {
      // 🌟 STRATEGY 1: YouTube Infinite Radio (Priority)
      // This provides the best "Radio" experience with similar songs.
      String? youtubeVideoId = seedTrack['youtubeId']; // Check if we already have it
      
      if (youtubeVideoId == null) {
         // If playing from Spotify/Saavn, we might not have the YT ID yet.
         // Resolve it now to start the Radio.
         final query = '${seedTrack['name']} ${seedTrack['artist']}';
         print('🔍 Resolving YouTube ID for Radio: $query');
         youtubeVideoId = await _youtubeSearchService.getVideoId(query);
      }

      if (youtubeVideoId != null) {
        print('📻 Fetching YouTube Radio for Video ID: $youtubeVideoId');
        final radioTracks = await _youtubeSearchService.getRadioTracks(youtubeVideoId);
        
        if (radioTracks.isNotEmpty) {
           print('✅ YouTube Radio: Found ${radioTracks.length} tracks');
           
           // Append to queue
           for (var track in radioTracks) {
             // Avoid duplicates
             if (track['id'] == _currentTrack?['id']) continue;
             if (_playbackQueue.any((t) => t['id'] == track['id'])) continue;

             _playbackQueue.add({
               'id': track['id'],
               'name': track['title'],
               'artist': track['artist'],
               'image': track['image'],
               'duration': track['duration'],
               'source': 'youtube', // Mark as YouTube source
               'youtubeId': track['id'], // Store for next radio step
             });
           }
           
           print('✅ Smart Queue: Added ${radioTracks.length} tracks from YouTube Radio');
           notifyListeners();
           _isFetchingRecommendations = false;
           return; // 🛑 EXIT EARLY - Success!
        } else {
           print('⚠️ YouTube Radio returned 0 tracks. Falling back to Hybrid Mix...');
        }
      }

      // 🌟 STRATEGY 2: Hybrid Spotify + JioSaavn Mix (Fallback)
      // ... (Existing Logic) ...
      
      // 0. Ensure we have a valid Spotify ID (Fixes 403 Errors)
      String? validSeedTrackId = seedTrackId;
      String? validSeedArtistId = seedArtistId;

      // Always try to refresh the ID if it looks suspicious or if we want to be safe
      // But to save API calls, we only do it if missing or short
      if (seedTrackId == null || seedTrackId.length < 20) { 
         print('⚠️ Invalid/Missing Spotify ID. Searching for clean Track & Artist ID...');
         final spotifyTrack = await _spotifyService.getSpotifyTrack(seedTrack['name'], seedTrack['artist']);
         
         if (spotifyTrack != null) {
           validSeedTrackId = spotifyTrack['id'];
           validSeedArtistId = spotifyTrack['artist_id'];
           print('✅ Resolved Valid IDs -> Track: $validSeedTrackId, Artist: $validSeedArtistId');
         }
      }

      if (validSeedTrackId == null) {
        print('❌ Could not find valid Spotify ID for ${seedTrack['name']}. Aborting recommendations.');
        _isFetchingRecommendations = false;
        return;
      }

      // 1. Get the "Vibe" (Audio Features)
      final audioFeatures = await _spotifyService.getAudioFeatures(validSeedTrackId);
      final energy = audioFeatures?['energy'];
      final valence = audioFeatures?['valence'];
      final danceability = audioFeatures?['danceability'];

      print('🧬 Vibe DNA: Energy=$energy, Valence=$valence, Dance=$danceability');

      List<Map<String, dynamic>> recommendations = [];

      // 2. Fetch "Pure Desi" Recommendations (Regional Lock)
      if (validSeedArtistId != null) {
         final cleanArtistId = _spotifyService.cleanId(validSeedArtistId);
         recommendations = await _spotifyService.getPureDesiRecommendations(
           seedTrackId: validSeedTrackId,
           seedArtistId: cleanArtistId,
           targetEnergy: energy,
           userLanguage: 'telugu', 
         );
      } else {
         recommendations = await _spotifyService.getRecommendations(
            seedTracks: [validSeedTrackId],
            targetEnergy: energy,
            minPopularity: 40,
            limit: 5,
         );
      }

      // ✅ NEW: Fetch JioSaavn Recommendations (Contextual)
      List<Map<String, dynamic>> saavnRecommendations = [];
      try {
        saavnRecommendations = await _jioSaavnService.getRecommendations('${seedTrack['name']} ${seedTrack['artist']}');
        print('🇮🇳 JioSaavn Recommendations: Found ${saavnRecommendations.length} tracks');
      } catch (e) {
        print('⚠️ JioSaavn Recommendations failed: $e');
      }

      // 3. Hybrid Mixer: Interleave Results
      List<Map<String, dynamic>> hybridQueue = [];
      int spotifyIdx = 0;
      int saavnIdx = 0;
      
      // Mix 1:1 (Spotify, Saavn, Spotify, Saavn...)
      while (spotifyIdx < recommendations.length || saavnIdx < saavnRecommendations.length) {
        if (spotifyIdx < recommendations.length) {
          hybridQueue.add(recommendations[spotifyIdx]);
          spotifyIdx++;
        }
        if (saavnIdx < saavnRecommendations.length) {
          hybridQueue.add(saavnRecommendations[saavnIdx]);
          saavnIdx++;
        }
      }
      
      recommendations = hybridQueue; // Replace with mixed list

      // 4. Fallback: If Recommendations fail (404/Empty), use Safe Backup Mix
      if (recommendations.isEmpty) {
        print('⚠️ Recommendations failed/empty. Initiating Safe Backup Mix...');
        
        // Use the new robust fallback strategy with "Fresh Search" guarantee
        // We pass the artist name so it can resolve a fresh ID if the current one is bad
        final backupTracks = await _spotifyService.getSafeBackupMix(
          artistId: validSeedArtistId,
          artistName: seedTrack['artist'] ?? '', 
        );
        
        if (backupTracks.isNotEmpty) {
          print('✅ Safe Backup Mix provided ${backupTracks.length} tracks.');
          recommendations = backupTracks;
        }
      }

      if (recommendations.isNotEmpty) {
        // Filter out duplicates (songs already in queue or history)
        // ... (existing filtering logic if any, or just add)
        
        // Add to queue
        for (var track in recommendations) {
          // Basic check to avoid immediate duplicate of current song
          if (track['id'] == _currentTrack?['id']) continue;
          
          _playbackQueue.add({
            'id': track['id'],
            'name': track['name'],
            'artist': track['artist'],
            'image': track['image'],
            'artist_id': track['artist_id'],
          });
        }
        print('✅ Smart Queue: Added ${recommendations.length} tracks');
        notifyListeners();
      } else {
        print('❌ Smart Queue: No recommendations could be fetched.');
      }
    } catch (e) {
      print('❌ Error fetching smart queue recommendations: $e');
    } finally {
      _isFetchingRecommendations = false;
    }
  }

  Future<void> _playSongInternal(Map<String, dynamic> track) async {
    if (_currentTrack?['id'] == track['id'] && _audioPlayerService.isPlaying) {
      print('🎵 Track already playing: ${track['name']}');
      return;
    }

    print('🎵 Loading track: ${track['name']} by ${track['artist']}');
    _isLoading = true;
    _currentTrack = track;
    notifyListeners();
    
    // 🎵 Fetch Lyrics in Background
    _fetchLyrics('${track['name']} ${track['artist']}');

    try {
      // REMOVED: await _historyService.addToHistory(track); - Moved to SearchScreen
      final query = '${track['name']} ${track['artist']}';
      
      // Sync Liked State
      bool isLiked = _libraryService.isLiked(track['id']);
      _audioPlayerService.setLiked(isLiked);

      // Update System Notification (Lockscreen)
      await _audioPlayerService.setMediaItem(MediaItem(
        id: track['id'] ?? query,
        album: "UnSpot Stream",
        title: track['name'] ?? "Unknown Title",
        artist: track['artist'] ?? "Unknown Artist",
        artUri: Uri.parse(track['image'] ?? ""),
        duration: null, // Will be updated by stream
      ));

      // 0. Check Offline Download ✅
      final localPath = await _downloadService.getLocalFilePath(track['id']);
      if (localPath != null) {
        print('📂 Playing from local download: $localPath');
        try {
           await _audioPlayerService.setUrl(localPath);
           _isLoading = false;
           notifyListeners();
           _audioPlayerService.play();
           _saveState();
           return;
        } catch (e) {
           print('❌ Local file playback failed: $e. Falling back to online...');
        }
      }

      // 1. Try JioSaavn First (Layer 1 - Faster, Higher Quality)
      try {
        print("🔍 Searching JioSaavn for '$query'...");
        final saavnUrl = await _jioSaavnService.getAudioStreamUrl(query);
        if (saavnUrl != null) {
           print('✅ Playing from JioSaavn: $saavnUrl');
           await _audioPlayerService.setUrl(saavnUrl);
           _isLoading = false;
           notifyListeners();
           _audioPlayerService.play();
           _saveState();
           return; // Success!
        }
      } catch (e) {
         print('⚠️ JioSaavn Playback Failed: $e. Falling back to YouTube...');
      }

      // 2. Fallback to YouTube (Layer 2)
      try {
        final youtubeVideoId = await _youtubeSearchService.getVideoId(query);
        if (youtubeVideoId != null) {
           final ytUrl = await _youtubeSearchService.getAudioStreamUrl(youtubeVideoId);
           if (ytUrl != null) {
              print('✅ Playing from YouTube: $ytUrl');
              await _audioPlayerService.setUrl(ytUrl);
              _isLoading = false;
              notifyListeners();
              _audioPlayerService.play();
              _saveState();
              return; // Success!
           }
        }
      } catch (e) {
        print('⚠️ YouTube Playback Failed: $e');
      }
      
      // 3. Final Fallback: Piped (Layer 3 - if not already covered by YoutubeService)
      // YoutubeService already tries Piped, so if we are here, everything failed.

      print('❌ Audio URL not found or playback failed for "${track['name']}" from all sources.');
      _isLoading = false;
      notifyListeners(); 

    } catch (e) {
      print('❌ Error playing track: $e');
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> pause() async {
    await _audioPlayerService.pause();
    _saveState(); // ✅ Save on pause
    notifyListeners();
  }

  Future<void> resume() async {
    // ✅ Check if player is idle (e.g. after restart)
    if (_audioPlayerService.processingState == ProcessingState.idle && _currentTrack != null) {
      print('▶️ Resuming from idle state (Restoring track)...');
      await _playSongInternal(_currentTrack!);
      
      if (_restoredPosition != Duration.zero) {
        print('⏩ Seeking to restored position: ${_restoredPosition.inSeconds}s');
        await seek(_restoredPosition);
        _restoredPosition = Duration.zero; // Reset
      }
    } else {
      await _audioPlayerService.play();
    }
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    await _audioPlayerService.seek(position);
  }

  Future<void> skipToNext({bool isAuto = false}) async {
    if (_repeatMode == RepeatMode.one && isAuto) {
      await _playSongInternal(_playbackQueue[_currentQueueIndex]);
      return;
    }

    if (_isShuffleActive) {
      // Find current index in shuffled list
      final currentShuffledIndex = _shuffledIndices.indexOf(_currentQueueIndex);
      if (currentShuffledIndex != -1 && currentShuffledIndex < _shuffledIndices.length - 1) {
        // Play next in shuffled list
        final nextRealIndex = _shuffledIndices[currentShuffledIndex + 1];
        _currentQueueIndex = nextRealIndex;
        await _playSongInternal(_playbackQueue[_currentQueueIndex]);
        return;
      }
    } else {
      if (_currentQueueIndex < _playbackQueue.length - 1) {
        _currentQueueIndex++;
        await _playSongInternal(_playbackQueue[_currentQueueIndex]);
        return;
      }
    }

    // If we reached here, we are at end of queue (shuffled or normal)
    if (_repeatMode == RepeatMode.all) {
      _currentQueueIndex = _isShuffleActive ? _shuffledIndices[0] : 0;
      await _playSongInternal(_playbackQueue[_currentQueueIndex]);
    } else {
      print('⏹️ End of queue reached');
      // Try to fetch recommendations if queue is empty/finished
      await _handleEndOfQueue();
    }
  }

  Future<void> _handleEndOfQueue() async {
    print('📻 End of queue reached, checking for recommendations...');
    
    // 1. Wait for existing fetch to complete
    int retries = 0;
    while (_isFetchingRecommendations && retries < 20) {
      print('⏳ Waiting for recommendations to load... ($retries)');
      await Future.delayed(const Duration(milliseconds: 500));
      retries++;
      
      // Check if queue got populated while we waited
      if (_playbackQueue.length > _currentQueueIndex + 1) {
         print('✅ Queue populated while waiting! Skipping to next.');
         skipToNext();
         return;
      }
    }

    // 2. If still empty, try to fetch (if not already fetching)
    if (_playbackQueue.length <= _currentQueueIndex + 1) {
      final lastTrackId = _currentTrack?['id'];
      final lastArtistId = _currentTrack?['artist_id'];

      if (lastTrackId != null || lastArtistId != null) {
         await _fetchRecommendationsAndAppend(_currentTrack!);
         
         // If we successfully added tracks, play the next one
         if (_playbackQueue.length > _currentQueueIndex + 1) {
           skipToNext();
           return;
         }
      } 
    }

    // 3. Final check
    if (_playbackQueue.length <= _currentQueueIndex + 1) {
      print('🛑 Playback ended (No recommendations found). Keeping current track visible.');
      // Do NOT clear _currentTrack. Just let it sit there.
      // _currentTrack = null; 
      // _currentQueueIndex = -1;
      notifyListeners();
    }
  }

  Future<void> skipToPrevious() async {
    if (_audioPlayerService.position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }

    if (_isShuffleActive) {
      final currentShuffledIndex = _shuffledIndices.indexOf(_currentQueueIndex);
      if (currentShuffledIndex > 0) {
        final prevRealIndex = _shuffledIndices[currentShuffledIndex - 1];
        _currentQueueIndex = prevRealIndex;
        await _playSongInternal(_playbackQueue[_currentQueueIndex]);
        return;
      }
    } else {
      if (_currentQueueIndex > 0) {
        _currentQueueIndex--;
        await _playSongInternal(_playbackQueue[_currentQueueIndex]);
        return;
      }
    }
    
    await seek(Duration.zero);
  }

  @override
  void dispose() {
    _saveState(); // ✅ Save on dispose
    WidgetsBinding.instance.removeObserver(this);
    _youtubeSearchService.dispose();
    super.dispose();
  }

  // ✅ NEW: Lyrics Support
  final LyricsService _lyricsService = LyricsService();
  List<Lyric> _lyrics = [];
  List<Lyric> get lyrics => _lyrics;

  Future<void> _fetchLyrics(String query) async {
    _lyrics = []; // Clear previous lyrics
    notifyListeners();

    try {
      String? videoId;
      
      // Check if query looks like a Video ID (11 chars, no spaces)
      if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(query)) {
        videoId = query;
      } else {
        // Search for the video ID
        print('🔍 Searching YouTube for lyrics video ID: $query');
        videoId = await _youtubeSearchService.getVideoId(query);
      }

      if (videoId != null) {
        print('📝 Fetching lyrics for Video ID: $videoId');
        final fetchedLyrics = await _lyricsService.getLyrics(videoId);
        if (fetchedLyrics.isNotEmpty) {
          _lyrics = fetchedLyrics;
          print('✅ Lyrics loaded: ${_lyrics.length} lines');
          notifyListeners();
        } else {
          print('⚠️ No lyrics found for $videoId');
        }
      }
    } catch (e) {
      print('❌ Error fetching lyrics: $e');
    }
  }
}

import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart'; // ✅ Import AudioSession

class AudioPlayerService extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  
  // Custom Actions Stream
  final _customActionController = StreamController<String>.broadcast();
  Stream<String> get customActionStream => _customActionController.stream;

  // Skip Events Stream
  final _skipController = StreamController<String>.broadcast();
  Stream<String> get skipStream => _skipController.stream;

  bool _isLiked = false;

  AudioPlayerService() {
    _init();
  }

  Future<void> _init() async {
    // ✅ Configure AudioSession for Music Playback
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    // Propagate playback state to AudioService
    _player.playbackEventStream.listen(_broadcastState);
    
    // Propagate duration to AudioService
    _player.durationStream.listen((duration) {
      final index = _player.currentIndex;
      final newQueue = queue.value;
      if (index != null && index < newQueue.length) {
        final oldMediaItem = newQueue[index];
        final newMediaItem = oldMediaItem.copyWith(duration: duration);
        newQueue[index] = newMediaItem;
        queue.add(newQueue);
        mediaItem.add(newMediaItem);
      }
    });

    // Handle processing state for buffering/loading
    // Note: We DO NOT call stop() on completed anymore. 
    // PlayerService handles the logic to play the next song.
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        // Do nothing, let PlayerService handle it.
      }
    });
  }

  // --- Public API for PlayerService ---
  
  // Expose just_audio streams for internal UI use if needed (though AudioHandler streams are preferred)
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;
  
  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  ProcessingState get processingState => _player.processingState;

  bool _isDisposed = false;

  // Helper to set the current media item manually (called from PlayerService)
  Future<void> setMediaItem(MediaItem item) async {
    if (_isDisposed) return;
    try {
      mediaItem.add(item);
      // Also update queue if needed, or just set it as the single item
      queue.add([item]);
    } catch (e) {
      print("⚠️ AudioPlayerService: Error setting media item: $e");
    }
  }

  Future<void> setUrl(String url) async {
    if (_isDisposed) return;
    try {
      // Reverting caching for now as it caused playback issues (stuck at 0s)
      await _player.setUrl(url);
    } catch (e) {
      print("❌ AudioPlayerService: Error setting URL: $e");
      throw e;
    }
  }

  void setLiked(bool isLiked) {
    if (_isDisposed) return;
    _isLiked = isLiked;
    // Re-broadcast state to update controls
    if (playbackState.hasValue) {
      try {
        final currentState = playbackState.value;
        playbackState.add(currentState.copyWith(
          controls: [
            MediaControl.skipToPrevious,
            if (_player.playing) MediaControl.pause else MediaControl.play,
            MediaControl.skipToNext,
            _isLiked ? _unlikeControl : _likeControl,
          ],
        ));
      } catch (e) {
        print("⚠️ AudioPlayerService: Error updating liked state: $e");
      }
    }
  }

  static final _likeControl = MediaControl.custom(
    androidIcon: 'drawable/ic_action_heart_outline',
    label: 'Like',
    name: 'like',
  );

  static final _unlikeControl = MediaControl.custom(
    androidIcon: 'drawable/ic_action_heart_filled',
    label: 'Unlike',
    name: 'unlike',
  );

  @override
  Future<void> onCustomAction(String name, Map<String, dynamic>? extras) async {
    if (name == 'like' || name == 'unlike') {
      _customActionController.add(name);
    }
  }

  // --- BaseAudioHandler Overrides ---

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> skipToNext() async {
    _skipController.add('next');
  }

  @override
  Future<void> skipToPrevious() async {
    _skipController.add('previous');
  }

  // Broadcast the state to the system
  void _broadcastState(PlaybackEvent event) {
    if (_isDisposed) return;
    try {
      final playing = _player.playing;
      final queueIndex = event.currentIndex;
      
      playbackState.add(playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          _isLiked ? _unlikeControl : _likeControl, // Toggle Like Button
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: queueIndex,
      ));
    } catch (e) {
      print("⚠️ AudioPlayerService: Error broadcasting state: $e");
    }
  }
  
  // Custom dispose method (not an override)
  Future<void> dispose() async {
    _isDisposed = true;
    _customActionController.close();
    _skipController.close();
    await _player.dispose();
  }
}

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:rxdart/rxdart.dart';

// Enum to represent player states reported by native side
enum NativePlayerState {
  unstarted,
  ended,
  playing,
  paused,
  buffering,
  cued,
  ready,
  error,
  unknown,
  loading,
}

class NativePlayerService {
  static const MethodChannel _methodChannel = MethodChannel('com.unspot.player_channel');
  static const EventChannel _eventChannel = EventChannel('com.unspot.player_events');

  final _playerStateController = BehaviorSubject<NativePlayerState>.seeded(NativePlayerState.unstarted);
  final _positionController = BehaviorSubject<Duration>.seeded(Duration.zero);
  final _durationController = BehaviorSubject<Duration?>.seeded(null);
  final _errorController = StreamController<String>.broadcast();

  Stream<NativePlayerState> get playerStateStream => _playerStateController.stream;
  Stream<Duration> get positionStream => _positionController.stream;
  Stream<Duration?> get durationStream => _durationController.stream;
  Stream<String> get errorStream => _errorController.stream;
  NativePlayerState? get currentPlayerState => _playerStateController.valueOrNull;

  bool _isPlayerReady = false;

  NativePlayerService() {
    _eventChannel.receiveBroadcastStream().listen(_onEvent, onError: _onError);
  }

  void _onEvent(dynamic event) {
    // This is the print statement you should have added.
    // If you haven't, please add it now for future debugging.
    print("DEBUG: Native Event Received: $event"); 
    
    final Map<String, dynamic> map = Map<String, dynamic>.from(event);
    final String eventType = map['event'];

    switch (eventType) {
      case 'ready':
        _isPlayerReady = true;
        _playerStateController.add(NativePlayerState.ready);
        break;
      case 'stateChange':
        final String state = map['state'];
        _playerStateController.add(_stringToNativePlayerState(state));
        break;
      case 'error':
        final String? errorReason = map['errorReason'];
        _errorController.add(errorReason ?? 'Unknown native player error');
        _playerStateController.add(NativePlayerState.error);
        break;
      
      // --- FIX: MORE ROBUST PARSING ---
      case 'positionUpdate':
        if (map['positionSeconds'] is double) {
          final double positionSeconds = map['positionSeconds'];
          _positionController.add(Duration(milliseconds: (positionSeconds * 1000).round()));
        }
        break;
      case 'durationUpdate':
        if (map['durationSeconds'] is double) {
          final double durationSeconds = map['durationSeconds'];
          _durationController.add(Duration(milliseconds: (durationSeconds * 1000).round()));
        }
        break;
      // --- END FIX ---
        
      default:
        print('Unknown native event: $eventType - $map');
    }
  }

  void _onError(Object error) {
    print('Error from native event channel: $error');
    _errorController.add('Native Event Channel Error: $error');
    _playerStateController.add(NativePlayerState.error);
  }

  NativePlayerState _stringToNativePlayerState(String stateString) {
    switch (stateString) {
      case 'unstarted': return NativePlayerState.unstarted;
      case 'ended': return NativePlayerState.ended;
      case 'playing': return NativePlayerState.playing;
      case 'paused': return NativePlayerState.paused;
      case 'buffering': return NativePlayerState.buffering;
      case 'cued': return NativePlayerState.cued;
      case 'error': return NativePlayerState.error;
      case 'loading': return NativePlayerState.loading;
      default: return NativePlayerState.unknown;
    }
  }

  Future<void> loadVideo(String videoId, {double startSeconds = 0.0}) async {
    _playerStateController.add(NativePlayerState.loading);
    if (!_isPlayerReady) {
      await playerStateStream.firstWhere((state) => state == NativePlayerState.ready);
    }
    try {
      await _methodChannel.invokeMethod('loadVideo', {'videoId': videoId, 'startSeconds': startSeconds});
    } on PlatformException catch (e) {
      print('PlatformException loading video: ${e.message}');
      _errorController.add('Load Video Error: ${e.message}');
      _playerStateController.add(NativePlayerState.error);
    }
  }

  Future<void> play() async {
    try {
      await _methodChannel.invokeMethod('play');
    } on PlatformException catch (e) {
      print('PlatformException playing: ${e.message}');
      _errorController.add('Play Error: ${e.message}');
      _playerStateController.add(NativePlayerState.error);
    }
  }
  Future<void> playFromAlternate(Map<String, String> altTrack) async {
  final videoUrl = altTrack['url'];
  if (videoUrl == null || videoUrl.isEmpty) {
    _errorController.add('Invalid alternate video URL');
    return;
  }

  final videoId = _extractYouTubeVideoId(videoUrl);
  if (videoId == null) {
    _errorController.add('Unable to extract video ID');
    return;
  }

  await loadVideo(videoId);
  await play();
}

/// Extracts YouTube Video ID from standard YouTube URLs
String? _extractYouTubeVideoId(String url) {
  final regex = RegExp(
    r'(?:(?:v=)|(?:youtu\.be/)|(?:embed/))([A-Za-z0-9_-]{11})',
    caseSensitive: false,
  );
  final match = regex.firstMatch(url);
  return match != null ? match.group(1) : null;
}


  Future<void> pause() async {
    try {
      await _methodChannel.invokeMethod('pause');
    } on PlatformException catch (e) {
      print('PlatformException pausing: ${e.message}');
      _errorController.add('Pause Error: ${e.message}');
      _playerStateController.add(NativePlayerState.error);
    }
  }

  Future<void> seekTo(Duration position) async {
    try {
      await _methodChannel.invokeMethod('seekTo', {'positionSeconds': position.inSeconds.toDouble()});
    } on PlatformException catch (e) {
      print('PlatformException seeking: ${e.message}');
      _errorController.add('Seek Error: ${e.message}');
    }
  }

  void dispose() {
    _playerStateController.close();
    _positionController.close();
    _durationController.close();
    _errorController.close();
  }
}

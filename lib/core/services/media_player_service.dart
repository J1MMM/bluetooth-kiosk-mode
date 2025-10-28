import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';
import '../../features/content_library/content_library.dart';

/// Enum representing different media player states
enum MediaPlayerState { idle, loading, loaded, playing, paused, stopped, error }

/// Media player state data
class MediaPlayerStateData {
  final MediaPlayerState state;
  final MediaModel? currentMedia;
  final String? errorMessage;
  final Duration position;
  final Duration duration;
  final bool isVideo;

  const MediaPlayerStateData({
    required this.state,
    this.currentMedia,
    this.errorMessage,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isVideo = false,
  });

  MediaPlayerStateData copyWith({
    MediaPlayerState? state,
    MediaModel? currentMedia,
    String? errorMessage,
    Duration? position,
    Duration? duration,
    bool? isVideo,
  }) {
    return MediaPlayerStateData(
      state: state ?? this.state,
      currentMedia: currentMedia ?? this.currentMedia,
      errorMessage: errorMessage ?? this.errorMessage,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      isVideo: isVideo ?? this.isVideo,
    );
  }

  bool get isPlaying => state == MediaPlayerState.playing;
  bool get isLoading => state == MediaPlayerState.loading;
  bool get hasError => state == MediaPlayerState.error;
  bool get hasMedia => currentMedia != null;
}

/// Centralized Media Player Service
/// Handles audio and video playback with proper state management
class MediaPlayerService extends ChangeNotifier {
  static final MediaPlayerService _instance = MediaPlayerService._internal();
  factory MediaPlayerService() => _instance;
  MediaPlayerService._internal();

  // Player instances
  AudioPlayer? _audioPlayer;
  VideoPlayerController? _videoController;

  // State management
  MediaPlayerStateData _stateData = const MediaPlayerStateData(
    state: MediaPlayerState.idle,
  );

  // Volume management
  double _volume = 0.7; // Default volume (70%)
  bool _isMuted = false;
  double _previousVolume = 0.7;

  // Stream subscriptions
  StreamSubscription? _audioPositionSubscription;
  StreamSubscription? _audioDurationSubscription;
  StreamSubscription? _audioPlayerStateSubscription;

  // Getters
  MediaPlayerStateData get stateData => _stateData;
  MediaPlayerState get state => _stateData.state;
  MediaModel? get currentMedia => _stateData.currentMedia;
  bool get isPlaying => _stateData.isPlaying;
  bool get isLoading => _stateData.isLoading;
  bool get hasError => _stateData.hasError;
  bool get isVideo => _stateData.isVideo;
  Duration get position => _stateData.position;
  Duration get duration => _stateData.duration;

  // Get controllers for UI widgets
  AudioPlayer? get audioPlayer => _audioPlayer;
  VideoPlayerController? get videoController => _videoController;

  // Volume getters
  double get volume => _volume;
  bool get isMuted => _isMuted;

  /// Load and prepare media for playback
  Future<void> loadMedia(MediaModel media) async {
    try {
      // Update state to loading
      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.loading,
          currentMedia: media,
          errorMessage: null,
          isVideo: media.type == MediaType.movie,
        ),
      );

      // Stop and dispose previous media
      await _disposeCurrentPlayer();

      // Initialize new player based on media type
      if (media.type == MediaType.movie) {
        await _initializeVideoPlayer(media);
      } else {
        await _initializeAudioPlayer(media);
      }

      // Update state to loaded
      _updateState(_stateData.copyWith(state: MediaPlayerState.loaded));
    } catch (e) {
      String errorMessage = 'Failed to load media';

      // Provide more specific error messages
      if (e.toString().contains('network')) {
        errorMessage = 'Network error - Check your connection';
      } else if (e.toString().contains('format')) {
        errorMessage = 'Unsupported media format';
      } else if (e.toString().contains('404')) {
        errorMessage = 'Media not found';
      } else {
        errorMessage = 'Failed to load media: ${e.toString()}';
      }

      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.error,
          errorMessage: errorMessage,
        ),
      );
    }
  }

  /// Play current media
  Future<void> play() async {
    try {
      if (_stateData.currentMedia == null) return;

      if (_stateData.isVideo && _videoController != null) {
        await _videoController!.play();
      } else if (_audioPlayer != null) {
        await _audioPlayer!.play();
      }

      _updateState(_stateData.copyWith(state: MediaPlayerState.playing));
    } catch (e) {
      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.error,
          errorMessage: 'Failed to play media: ${e.toString()}',
        ),
      );
    }
  }

  /// Pause current media
  Future<void> pause() async {
    try {
      if (_stateData.isVideo && _videoController != null) {
        await _videoController!.pause();
      } else if (_audioPlayer != null) {
        await _audioPlayer!.pause();
      }

      _updateState(_stateData.copyWith(state: MediaPlayerState.paused));
    } catch (e) {
      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.error,
          errorMessage: 'Failed to pause media: ${e.toString()}',
        ),
      );
    }
  }

  /// Stop current media and reset to idle state
  Future<void> stop() async {
    try {
      if (_stateData.isVideo && _videoController != null) {
        await _videoController!.pause();
        await _videoController!.seekTo(Duration.zero);
      } else if (_audioPlayer != null) {
        await _audioPlayer!.stop();
      }

      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.stopped,
          position: Duration.zero,
        ),
      );
    } catch (e) {
      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.error,
          errorMessage: 'Failed to stop media: ${e.toString()}',
        ),
      );
    }
  }

  /// Seek to specific position
  Future<void> seekTo(Duration position) async {
    try {
      if (_stateData.isVideo && _videoController != null) {
        await _videoController!.seekTo(position);
      } else if (_audioPlayer != null) {
        await _audioPlayer!.seek(position);
      }

      _updateState(_stateData.copyWith(position: position));
    } catch (e) {
      _updateState(
        _stateData.copyWith(
          state: MediaPlayerState.error,
          errorMessage: 'Failed to seek: ${e.toString()}',
        ),
      );
    }
  }

  /// Toggle play/pause
  Future<void> togglePlayPause() async {
    if (_stateData.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  /// Set volume (0.0 to 1.0)
  Future<void> setVolume(double volume) async {
    try {
      // Clamp volume between 0.0 and 1.0
      _volume = volume.clamp(0.0, 1.0);

      // Update the actual players
      if (_audioPlayer != null) {
        await _audioPlayer!.setVolume(_volume);
      }
      if (_videoController != null) {
        await _videoController!.setVolume(_volume);
      }

      // Update mute state
      _isMuted = _volume == 0.0;

      notifyListeners();
    } catch (e) {
      debugPrint('Failed to set volume: $e');
    }
  }

  /// Toggle mute/unmute
  Future<void> toggleMute() async {
    if (_isMuted) {
      // Unmute: restore previous volume
      await setVolume(_previousVolume > 0.0 ? _previousVolume : 0.7);
    } else {
      // Mute: save current volume and set to 0
      _previousVolume = _volume;
      await setVolume(0.0);
    }
  }

  /// Clear current media and return to idle
  Future<void> clearMedia() async {
    await _disposeCurrentPlayer();
    _updateState(const MediaPlayerStateData(state: MediaPlayerState.idle));
  }

  /// Initialize audio player
  Future<void> _initializeAudioPlayer(MediaModel media) async {
    _audioPlayer = AudioPlayer();

    // Set up listeners before loading
    _audioPositionSubscription = _audioPlayer!.positionStream.listen((
      position,
    ) {
      _updateState(_stateData.copyWith(position: position));
    });

    _audioDurationSubscription = _audioPlayer!.durationStream.listen((
      duration,
    ) {
      if (duration != null) {
        _updateState(_stateData.copyWith(duration: duration));
      }
    });

    _audioPlayerStateSubscription = _audioPlayer!.playerStateStream.listen((
      playerState,
    ) {
      // Update playing state based on audio player state
      if (playerState.playing && _stateData.state != MediaPlayerState.playing) {
        _updateState(_stateData.copyWith(state: MediaPlayerState.playing));
      } else if (!playerState.playing &&
          _stateData.state == MediaPlayerState.playing) {
        _updateState(_stateData.copyWith(state: MediaPlayerState.paused));
      }
    });

    // Load the audio URL
    await _audioPlayer!.setUrl(media.url);

    // Set initial volume
    await _audioPlayer!.setVolume(_volume);
  }

  /// Initialize video player
  Future<void> _initializeVideoPlayer(MediaModel media) async {
    _videoController = VideoPlayerController.networkUrl(Uri.parse(media.url));

    await _videoController!.initialize();

    // Set up listener for position updates
    _videoController!.addListener(_onVideoPlayerUpdate);

    // Get duration after initialization
    _updateState(
      _stateData.copyWith(duration: _videoController!.value.duration),
    );

    // Set initial volume
    await _videoController!.setVolume(_volume);
  }

  /// Handle video player updates
  void _onVideoPlayerUpdate() {
    if (_videoController != null && _videoController!.value.isInitialized) {
      final value = _videoController!.value;

      // Update position
      _updateState(_stateData.copyWith(position: value.position));

      // Update playing state
      final isPlaying = value.isPlaying;
      if (isPlaying && _stateData.state != MediaPlayerState.playing) {
        _updateState(_stateData.copyWith(state: MediaPlayerState.playing));
      } else if (!isPlaying && _stateData.state == MediaPlayerState.playing) {
        _updateState(_stateData.copyWith(state: MediaPlayerState.paused));
      }
    }
  }

  /// Dispose current player and clean up resources
  Future<void> _disposeCurrentPlayer() async {
    // Cancel audio subscriptions
    await _audioPositionSubscription?.cancel();
    await _audioDurationSubscription?.cancel();
    await _audioPlayerStateSubscription?.cancel();

    _audioPositionSubscription = null;
    _audioDurationSubscription = null;
    _audioPlayerStateSubscription = null;

    // Dispose audio player
    if (_audioPlayer != null) {
      await _audioPlayer!.stop();
      await _audioPlayer!.dispose();
      _audioPlayer = null;
    }

    // Dispose video controller
    if (_videoController != null) {
      _videoController!.removeListener(_onVideoPlayerUpdate);
      await _videoController!.pause();
      await _videoController!.dispose();
      _videoController = null;
    }
  }

  /// Update internal state and notify listeners
  void _updateState(MediaPlayerStateData newState) {
    _stateData = newState;
    notifyListeners();
  }

  /// Dispose service and clean up all resources
  @override
  void dispose() {
    _disposeCurrentPlayer();
    super.dispose();
  }
}

import 'package:video_player/video_player.dart';

/// Abstract interface for video playback service
abstract class VideoService {
  Future<void> initialize(String url);
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  bool get isInitialized;
  bool get isPlaying;
  Duration get position;
  Duration get duration;
  double get aspectRatio;
  Stream<VideoPlayerValue> get valueStream;
  Future<void> dispose();
}

/// Concrete implementation of VideoService using video_player
class VideoPlayerService implements VideoService {
  VideoPlayerController? _controller;

  @override
  Future<void> initialize(String url) async {
    try {
      await dispose(); // Dispose previous controller if exists
      _controller = VideoPlayerController.network(url);
      await _controller!.initialize();
    } catch (e) {
      throw VideoServiceException('Failed to initialize video: $e');
    }
  }

  @override
  Future<void> play() async {
    try {
      if (_controller != null && _controller!.value.isInitialized) {
        await _controller!.play();
      } else {
        throw VideoServiceException('Video not initialized');
      }
    } catch (e) {
      throw VideoServiceException('Failed to play video: $e');
    }
  }

  @override
  Future<void> pause() async {
    try {
      if (_controller != null && _controller!.value.isInitialized) {
        await _controller!.pause();
      }
    } catch (e) {
      throw VideoServiceException('Failed to pause video: $e');
    }
  }

  @override
  Future<void> seekTo(Duration position) async {
    try {
      if (_controller != null && _controller!.value.isInitialized) {
        await _controller!.seekTo(position);
      }
    } catch (e) {
      throw VideoServiceException('Failed to seek video: $e');
    }
  }

  @override
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  @override
  bool get isPlaying => _controller?.value.isPlaying ?? false;

  @override
  Duration get position => _controller?.value.position ?? Duration.zero;

  @override
  Duration get duration => _controller?.value.duration ?? Duration.zero;

  @override
  double get aspectRatio => _controller?.value.aspectRatio ?? 16 / 9;

  @override
  Stream<VideoPlayerValue> get valueStream =>
      _controller?.value != null
          ? Stream.periodic(
            const Duration(milliseconds: 100),
            (_) => _controller!.value,
          )
          : Stream.empty();

  @override
  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }

  /// Get the video player controller for direct widget use
  VideoPlayerController? get controller => _controller;

  /// Skip forward by specified duration
  Future<void> skipForward(Duration duration) async {
    final currentPosition = position;
    final totalDuration = this.duration;
    final newPosition = currentPosition + duration;

    if (newPosition < totalDuration) {
      await seekTo(newPosition);
    } else {
      await seekTo(totalDuration);
    }
  }

  /// Skip backward by specified duration
  Future<void> skipBackward(Duration duration) async {
    final currentPosition = position;
    final newPosition = currentPosition - duration;

    if (newPosition > Duration.zero) {
      await seekTo(newPosition);
    } else {
      await seekTo(Duration.zero);
    }
  }

  /// Set playback speed
  Future<void> setPlaybackSpeed(double speed) async {
    if (_controller != null && _controller!.value.isInitialized) {
      await _controller!.setPlaybackSpeed(speed);
    }
  }

  /// Get current playback speed
  double get playbackSpeed => _controller?.value.playbackSpeed ?? 1.0;
}

/// Custom exception for video service errors
class VideoServiceException implements Exception {
  final String message;

  const VideoServiceException(this.message);

  @override
  String toString() => 'VideoServiceException: $message';
}

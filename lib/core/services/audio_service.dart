import 'package:just_audio/just_audio.dart';

/// Abstract interface for audio playback service
abstract class AudioService {
  Future<void> play(String url);
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<bool> get playingStream;
  Future<void> dispose();
}

/// Concrete implementation of AudioService using just_audio
class JustAudioService implements AudioService {
  late final AudioPlayer _audioPlayer;

  JustAudioService() {
    _audioPlayer = AudioPlayer();
  }

  @override
  Future<void> play(String url) async {
    try {
      await _audioPlayer.setUrl(url);
      await _audioPlayer.play();
    } catch (e) {
      throw AudioServiceException('Failed to play audio: $e');
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _audioPlayer.pause();
    } catch (e) {
      throw AudioServiceException('Failed to pause audio: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _audioPlayer.stop();
    } catch (e) {
      throw AudioServiceException('Failed to stop audio: $e');
    }
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _audioPlayer.seek(position);
    } catch (e) {
      throw AudioServiceException('Failed to seek audio: $e');
    }
  }

  @override
  Stream<Duration> get positionStream => _audioPlayer.positionStream;

  @override
  Stream<Duration?> get durationStream => _audioPlayer.durationStream;

  @override
  Stream<bool> get playingStream => _audioPlayer.playingStream;

  @override
  Future<void> dispose() async {
    await _audioPlayer.dispose();
  }

  /// Skip to next track (if playlist is supported)
  Future<void> seekToNext() async {
    if (_audioPlayer.hasNext) {
      await _audioPlayer.seekToNext();
    }
  }

  /// Skip to previous track (if playlist is supported)
  Future<void> seekToPrevious() async {
    if (_audioPlayer.hasPrevious) {
      await _audioPlayer.seekToPrevious();
    }
  }

  /// Skip forward by specified duration
  Future<void> skipForward(Duration duration) async {
    final currentPosition = _audioPlayer.position;
    final totalDuration = _audioPlayer.duration ?? Duration.zero;
    final newPosition = currentPosition + duration;

    if (newPosition < totalDuration) {
      await seek(newPosition);
    } else {
      await seek(totalDuration);
    }
  }

  /// Skip backward by specified duration
  Future<void> skipBackward(Duration duration) async {
    final currentPosition = _audioPlayer.position;
    final newPosition = currentPosition - duration;

    if (newPosition > Duration.zero) {
      await seek(newPosition);
    } else {
      await seek(Duration.zero);
    }
  }
}

/// Custom exception for audio service errors
class AudioServiceException implements Exception {
  final String message;

  const AudioServiceException(this.message);

  @override
  String toString() => 'AudioServiceException: $message';
}

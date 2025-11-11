import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import '../../features/content_library/content_library.dart';
import 'download_service.dart';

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
  File? _downloadedVideoFile;
  int _loadGeneration = 0;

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
    final int myGeneration = ++_loadGeneration;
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
      _downloadedVideoFile = null;

      // Check if file is downloaded locally and use local path if available
      MediaModel mediaToLoad = media;
      try {
        final downloadService = DownloadService.instance;
        // Extract filename from URL or use media ID
        final fileName = _extractFileNameFromUrl(media.url) ?? '${media.id}.mp4';
        final localPath = await downloadService.getLocalFilePath(media.id, fileName);
        
        if (localPath != null && await File(localPath).exists()) {
          debugPrint('Using local file for playback: $localPath');
          // Create a new MediaModel with local file path
          mediaToLoad = MediaModel(
            id: media.id,
            title: media.title,
            description: media.description,
            duration: media.duration,
            type: media.type,
            url: localPath, // Use local file path
            isPlaying: media.isPlaying,
          );
        }
      } catch (e) {
        debugPrint('Error checking for local file, using remote URL: $e');
        // Continue with remote URL if local file check fails
      }

      // Initialize new player based on media type
      if (mediaToLoad.type == MediaType.movie) {
        await _initializeVideoPlayer(mediaToLoad, myGeneration);
      } else {
        await _initializeAudioPlayer(mediaToLoad);
      }

      // Update state to loaded
      if (myGeneration == _loadGeneration) {
        _updateState(_stateData.copyWith(state: MediaPlayerState.loaded));
      }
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

    // Load source: remote URL vs local file path
    final uri = Uri.tryParse(media.url);
    if (_isAssetPath(media.url)) {
      final file = await _copyAssetToTemp(_normalizeAssetPath(media.url));
      await _audioPlayer!.setFilePath(file.path);
    } else if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      await _audioPlayer!.setUrl(media.url);
    } else if (uri != null && uri.scheme == 'file') {
      await _audioPlayer!.setFilePath(uri.toFilePath());
    } else {
      // Treat as plain filesystem path
      await _audioPlayer!.setFilePath(media.url);
    }

    // Set initial volume
    await _audioPlayer!.setVolume(_volume);
  }

  /// Initialize video player
  Future<void> _initializeVideoPlayer(MediaModel media, int generation) async {
    try {
      await _initializeNetworkVideoPlayer(media, generation);
    } catch (error) {
      if (_shouldAttemptFileFallback(error)) {
        debugPrint(
          'Falling back to local download for ${media.title} due to video stream error.',
        );
        await _initializeVideoPlayerFromFile(media, generation);
      } else {
        rethrow;
      }
    }
  }

  Future<void> _initializeNetworkVideoPlayer(MediaModel media, int generation) async {
    final url = media.url;
    final uri = Uri.tryParse(url);
    final bool isRemote = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final bool isLocalFile = _isLocalFilePath(url);

    final VideoPlayerController controller;
    if (_isAssetPath(url)) {
      final file = await _copyAssetToTemp(_normalizeAssetPath(url));
      controller = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: false,
          mixWithOthers: true,
        ),
      );
    } else if (isLocalFile) {
      // Handle local file paths (e.g., /storage/emulated/0/...)
      final file = File(url);
      if (!await file.exists()) {
        throw Exception('Local file does not exist: $url');
      }
      controller = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: false,
          mixWithOthers: true,
        ),
      );
    } else if (isRemote) {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: false,
          mixWithOthers: true,
        ),
      );
    } else if (uri != null && uri.scheme == 'file') {
      controller = VideoPlayerController.file(
        File(uri.toFilePath()),
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: false,
          mixWithOthers: true,
        ),
      );
    } else {
      // Fallback: treat as file path
      controller = VideoPlayerController.file(
        File(url),
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: false,
          mixWithOthers: true,
        ),
      );
    }

    await controller.initialize();
    await controller.setVolume(_volume);
    if (generation == _loadGeneration) {
      _attachVideoController(controller);
    } else {
      // Stale init; dispose controller
      await controller.dispose();
    }
  }

  Future<void> _initializeVideoPlayerFromFile(MediaModel media, int generation) async {
    if (kIsWeb) {
      throw PlatformException(
        code: 'VideoError',
        message: 'Offline fallback is not supported on web.',
      );
    }

    _downloadedVideoFile = await _downloadMediaToTemp(media);
    final controller = VideoPlayerController.file(
      _downloadedVideoFile!,
      videoPlayerOptions: VideoPlayerOptions(
        allowBackgroundPlayback: false,
        mixWithOthers: true,
      ),
    );

    await controller.initialize();
    await controller.setVolume(_volume);
    if (generation == _loadGeneration) {
      _attachVideoController(controller);
    } else {
      await controller.dispose();
    }
  }

  void _attachVideoController(VideoPlayerController controller) {
    _videoController = controller;
    _videoController!.addListener(_onVideoPlayerUpdate);
    
    // Add error listener to detect file deletion
    _videoController!.addListener(_onVideoPlayerError);
    
    final duration = _videoController!.value.duration;
    if (duration != Duration.zero) {
      _updateState(_stateData.copyWith(duration: duration));
    }
  }

  /// Handle video player errors (e.g., file deleted during playback)
  void _onVideoPlayerError() {
    if (_videoController != null && _videoController!.value.hasError) {
      final error = _videoController!.value.errorDescription;
      debugPrint('Video player error: $error');
      
      // Check if error is due to file not found or file deleted
      if (error != null && 
          (error.toString().contains('FileNotFoundException') ||
           error.toString().contains('No such file') ||
           error.toString().contains('does not exist'))) {
        // File was likely deleted, stop and clear media
        debugPrint('File appears to have been deleted, stopping playback');
        stop().then((_) {
          clearMedia();
        }).catchError((e) {
          debugPrint('Error stopping player after file deletion: $e');
        });
      }
    }
  }

  Future<File> _downloadMediaToTemp(MediaModel media) async {
    final uri = Uri.parse(media.url);
    final client = http.Client();

    try {
      final request = http.Request('GET', uri);
      final response = await client.send(request);

      if (response.statusCode >= 400) {
        throw HttpException(
          'Failed to download media: HTTP ${response.statusCode}',
          uri: uri,
        );
      }

      final tempDir = await getTemporaryDirectory();
      final sanitizedId = media.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final filePath =
          '${tempDir.path}/${sanitizedId}_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final file = File(filePath);
      final sink = file.openWrite();
      await response.stream.pipe(sink);
      await sink.flush();
      await sink.close();

      return file;
    } finally {
      client.close();
    }
  }

  bool _isAssetPath(String path) {
    if (path.startsWith('asset://')) return true;
    if (path.startsWith('assets/')) return true;
    final uri = Uri.tryParse(path);
    return uri != null && uri.scheme == 'asset';
  }

  String _normalizeAssetPath(String path) {
    if (path.startsWith('asset://')) return path.replaceFirst('asset://', '');
    if (path.startsWith('asset:')) return path.replaceFirst('asset:', '');
    return path;
  }

  /// Check if the URL is a local file path
  bool _isLocalFilePath(String path) {
    if (path.isEmpty) return false;
    // Check for absolute paths (Unix/Linux/Android)
    if (path.startsWith('/')) return true;
    // Check for Windows paths (C:\ or \\)
    if (path.length >= 2 && path[1] == ':') return true;
    if (path.startsWith('\\\\')) return true;
    return false;
  }

  /// Extract filename from URL
  String? _extractFileNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments;
      if (pathSegments.isNotEmpty) {
        return pathSegments.last;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<File> _copyAssetToTemp(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final tempDir = await getTemporaryDirectory();
    final fileName = assetPath.split('/').last;
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsBytes(
      byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
      flush: true,
    );
    return file;
  }

  bool _shouldAttemptFileFallback(Object error) {
    if (kIsWeb) return false;

    if (error is PlatformException) {
      final message = error.message?.toLowerCase() ?? '';
      final details = error.details?.toString().toLowerCase() ?? '';
      if (message.contains('source error') ||
          details.contains('source error') ||
          message.contains('exoplaybackexception') ||
          details.contains('exoplaybackexception')) {
        return true;
      }
    }

    final errorString = error.toString().toLowerCase();
    return errorString.contains('exoplaybackexception') &&
        errorString.contains('source error');
  }

  /// Handle video player updates
  void _onVideoPlayerUpdate() {
    if (_videoController != null && _videoController!.value.isInitialized) {
      final value = _videoController!.value;

      // Check for errors first
      if (value.hasError) {
        _onVideoPlayerError();
        return;
      }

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
      _videoController!.removeListener(_onVideoPlayerError);
      await _videoController!.pause();
      await _videoController!.dispose();
      _videoController = null;
    }

    if (_downloadedVideoFile != null) {
      try {
        if (await _downloadedVideoFile!.exists()) {
          await _downloadedVideoFile!.delete();
        }
      } catch (e) {
        debugPrint('Failed to delete temp video file: $e');
      } finally {
        _downloadedVideoFile = null;
      }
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

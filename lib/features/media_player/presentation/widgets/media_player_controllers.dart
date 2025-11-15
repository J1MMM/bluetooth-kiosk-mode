import 'package:flutter/material.dart';
import 'dart:async';
import 'package:video_player/video_player.dart';
import '../../../content_library/content_library.dart';
import '../../../../core/services/media_player_service.dart';
import 'controller_buttons.dart';
import 'controller_seekbar.dart';
import 'inline_volume_control.dart';

class MediaPlayerSection extends StatefulWidget {
  final MediaModel media;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final bool fullWidth; // When true, video fills entire available space

  const MediaPlayerSection({
    super.key,
    required this.media,
    this.onNext,
    this.onPrevious,
    this.fullWidth = false,
  });

  @override
  State<MediaPlayerSection> createState() => _MediaPlayerSectionState();
}

class _MediaPlayerSectionState extends State<MediaPlayerSection> {
  late MediaPlayerService _mediaPlayerService;
  bool _showVideoControls = false;
  Timer? _controlsHideTimer;

  @override
  void initState() {
    super.initState();
    _mediaPlayerService = MediaPlayerService();
    // Defer media loading to after build completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMedia();
    });
  }

  @override
  void didUpdateWidget(MediaPlayerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.url != widget.media.url ||
        oldWidget.media.id != widget.media.id) {
      // Defer media loading to after build completes
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadMedia();
      });
    }
  }

  /// Load media using the centralized service
  Future<void> _loadMedia() async {
    await _mediaPlayerService.loadMedia(widget.media);
    // Auto-play after loading (optional)
    if (_mediaPlayerService.state == MediaPlayerState.loaded) {
      await _mediaPlayerService.play();
    }
  }

  @override
  void dispose() {
    _controlsHideTimer?.cancel();
    // Don't dispose the service as it's a singleton
    // The service manages its own lifecycle
    super.dispose();
  }

  void _toggleControlsVisibility() {
    setState(() {
      _showVideoControls = true;
    });
    _scheduleHideControls();
  }

  void _scheduleHideControls() {
    _controlsHideTimer?.cancel();
    _controlsHideTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _showVideoControls = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _mediaPlayerService,
      builder: (context, child) {
        final stateData = _mediaPlayerService.stateData;

        return Column(
          children: [
            Expanded(child: _buildMediaDisplay(stateData)),
            const SizedBox(height: 6),
            _buildMediaInfo(stateData),
            if (!stateData.hasError && stateData.hasMedia) ...[
              _buildSeekBar(stateData),
              const SizedBox(height: 4),
              // Add inline volume control for audio media
              if (!stateData.isVideo)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: InlineVolumeControl(
                    mediaPlayerService: _mediaPlayerService,
                    width: double.infinity,
                    showLabel: true,
                    activeColor: Theme.of(context).primaryColor,
                  ),
                ),
              const SizedBox(height: 4),
              _buildPlayControls(stateData),
            ],
          ],
        );
      },
    );
  }

  /// Build the media display area (video player or audio icon)
  Widget _buildMediaDisplay(MediaPlayerStateData stateData) {
    // print('Building media display with state: $stateData');
    if (stateData.hasError) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
              const SizedBox(height: 16),
              Text(
                'Playback Error',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  stateData.errorMessage ?? 'Unknown error occurred',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red.shade600),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadMedia,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade100,
                  foregroundColor: Colors.red.shade700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (stateData.isLoading) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12.0),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Loading media...', style: TextStyle(fontSize: 16)),
            ],
          ),
        ),
      );
    }

    if (stateData.isVideo && stateData.hasMedia) {
      final videoController = _mediaPlayerService.videoController;
      return videoController != null && videoController.value.isInitialized
          ? ClipRRect(
            borderRadius: widget.fullWidth
                ? const BorderRadius.only(
                    topLeft: Radius.circular(12.0),
                    topRight: Radius.circular(12.0),
                  )
                : BorderRadius.circular(12.0),
            child: Stack(
              fit: widget.fullWidth ? StackFit.expand : StackFit.loose,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleControlsVisibility,
                  child: widget.fullWidth
                      ? SizedBox.expand(
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: videoController.value.size.width,
                              height: videoController.value.size.height,
                              child: VideoPlayer(videoController),
                            ),
                          ),
                        )
                      : AspectRatio(
                          aspectRatio: videoController.value.aspectRatio,
                          child: VideoPlayer(videoController),
                        ),
                ),
                // Floating volume slider (YouTube-like): appears on tap, hidden while playing
                if (!videoController.value.isPlaying || _showVideoControls)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: InlineVolumeControl(
                          mediaPlayerService: _mediaPlayerService,
                          width: 220,
                          activeColor: Colors.white,
                          showLabel: false,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          )
          : Container(
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
    }

    // Audio media display
    return Container(
      decoration: BoxDecoration(
        color: Colors.black12,
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: const Center(
        child: Icon(Icons.music_note_rounded, size: 60, color: Colors.grey),
      ),
    );
  }

  /// Build media info section
  Widget _buildMediaInfo(MediaPlayerStateData stateData) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          widget.media.title,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        if (stateData.isLoading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Preparing stream...',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        if (stateData.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Failed to load stream',
              style: TextStyle(fontSize: 12, color: Colors.red.shade600),
            ),
          ),
      ],
    );
  }

  /// Build seek bar
  Widget _buildSeekBar(MediaPlayerStateData stateData) {
    return SeekBar(
      currentPosition: stateData.position,
      totalDuration: stateData.duration,
      onChanged: (newPos) => _mediaPlayerService.seekTo(newPos),
    );
  }

  /// Build play controls
  Widget _buildPlayControls(MediaPlayerStateData stateData) {
    // Use service state for consistent reactive updates
    final isPlaying = stateData.isPlaying;
    
    if (stateData.isVideo) {
      final videoController = _mediaPlayerService.videoController;
      return videoController != null
          ? PlayControls(
              videoController: videoController,
              onNext: widget.onNext,
              onPrevious: widget.onPrevious,
              mediaPlayerService: _mediaPlayerService,
              isPlaying: isPlaying, // Use service state
            )
          : const SizedBox.shrink();
    } else {
      final audioPlayer = _mediaPlayerService.audioPlayer;
      return audioPlayer != null
          ? PlayControls(
              audioPlayer: audioPlayer,
              onNext: widget.onNext,
              onPrevious: widget.onPrevious,
              mediaPlayerService: _mediaPlayerService,
              isPlaying: isPlaying, // Use service state
            )
          : const SizedBox.shrink();
    }
  }
}

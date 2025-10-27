import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:soundbar_kiosk_app/core/constants/app_colors.dart';
import 'package:soundbar_kiosk_app/core/constants/app_sizes.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../../../content_library/content_library.dart';
import '../../media_player.dart';

class MediaPlayerSection extends StatefulWidget {
  final MediaModel media;

  const MediaPlayerSection({super.key, required this.media});

  @override
  State<MediaPlayerSection> createState() => _MediaPlayerSectionState();
}

class _MediaPlayerSectionState extends State<MediaPlayerSection> {
  // Audio
  AudioPlayer? _audioPlayer;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double volumeValue = 50.0; // default 0–100

  // Video
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;

  bool get isVideo => widget.media.type == MediaType.movie;

  @override
  void initState() {
    super.initState();
    if (isVideo) {
      _initVideoPlayer();
    } else {
      _initAudioPlayer();
    }
  }

  @override
  void didUpdateWidget(MediaPlayerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.url != widget.media.url) {
      _disposeAll();
      if (isVideo) {
        _initVideoPlayer();
      } else {
        _initAudioPlayer();
      }
    }
  }

  void _initAudioPlayer() {
    _audioPlayer = AudioPlayer();
    _audioPlayer!.setUrl(widget.media.url).then((_) {
      _audioPlayer!.play();
    });

    _audioPlayer!.positionStream.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });

    _audioPlayer!.durationStream.listen((dur) {
      if (mounted) setState(() => _duration = dur ?? Duration.zero);
    });
  }

  void _initVideoPlayer() {
    _videoPlayerController = VideoPlayerController.networkUrl(
      Uri.parse(widget.media.url),
    );

    _videoPlayerController!.initialize().then((_) {
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: false,
        aspectRatio: 16 / 9,
        allowFullScreen: true,
        allowPlaybackSpeedChanging: true,
        allowMuting: true,
        showControls: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.playedColor,
          handleColor: AppColors.handleColor,
          backgroundColor: AppColors.backgroundColor,
          bufferedColor: AppColors.bufferedColor,
        ),
      );
      if (mounted) setState(() {});
    });
  }

  void _disposeAll() {
    _audioPlayer?.stop();
    _audioPlayer?.dispose();
    _audioPlayer = null;

    _videoPlayerController?.dispose();
    _chewieController?.dispose();
    _videoPlayerController = null;
    _chewieController = null;
  }

  @override
  void dispose() {
    _disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 🎬 VIDEO MODE
    if (isVideo) {
      return Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: _chewieController != null &&
                  _chewieController!.videoPlayerController.value.isInitialized
              ? Stack(
                  children: [
                    Chewie(controller: _chewieController!),
                  ],
                )
              : const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    // 🎵 AUDIO MODE
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Header (Music Icon + Title)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingL),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.lightGrey,
                  borderRadius: BorderRadius.circular(AppSizes.radiusS),
                ),
                padding: const EdgeInsets.all(AppSizes.paddingXL),
                child: const Icon(Icons.music_note_rounded),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.media.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    widget.media.description,
                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Seek bar
        SeekBar(
          currentPosition: _position,
          totalDuration: _duration,
          onChanged: (newPos) {
            _audioPlayer?.seek(newPos);
          },
        ),

        // Controls
        PlayControls(audioPlayer: _audioPlayer!),

        // Volume slider
        VolumeSlider(
          value: volumeValue,
          max: 100,
          onChanged: (value) {
            setState(() => volumeValue = value);
            _audioPlayer?.setVolume(value / 100);
          },
          onChangeEnd: (value) {
            _audioPlayer?.setVolume(value / 100);
          },
        ),
      ],
    );
  }
}

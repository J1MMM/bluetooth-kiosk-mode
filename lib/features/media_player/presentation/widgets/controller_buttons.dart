import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

class PlayControls extends StatelessWidget {
  final AudioPlayer? audioPlayer;
  final VideoPlayerController? videoController;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;

  const PlayControls({super.key, this.audioPlayer, this.videoController, this.onNext, this.onPrevious});

  bool get isAudio => audioPlayer != null;

  @override
  Widget build(BuildContext context) {
    if (isAudio) {
      return StreamBuilder<bool>(
        stream: audioPlayer!.playingStream,
        builder: (context, snapshot) {
          final isPlaying = snapshot.data ?? false;

          return _buildControlRow(isPlaying, () {
            isPlaying ? audioPlayer!.pause() : audioPlayer!.play();
          });
        },
      );
    } else if (videoController != null) {
      final isPlaying = videoController!.value.isPlaying;

      return _buildControlRow(isPlaying, () {
        isPlaying ? videoController!.pause() : videoController!.play();
      });
    } else {
      return const SizedBox(); // Nothing to render
    }
  }

  Widget _buildControlRow(bool isPlaying, VoidCallback onTogglePlayPause) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // ⏮️ Skip Previous
        IconButton(
          iconSize: 26,
          icon: const Icon(Icons.skip_previous),
          onPressed: () {
            if (onPrevious != null) {
              onPrevious!();
              return;
            }
            if (isAudio && audioPlayer!.hasPrevious) {
              audioPlayer!.seekToPrevious();
            }
          },
        ),

        // ⏪ Rewind 10s
        IconButton(
          iconSize: 22,
          icon: const Icon(Icons.replay_10),
          onPressed: () async {
            final position =
                isAudio
                    ? audioPlayer!.position
                    : videoController!.value.position;

            final target = position - const Duration(seconds: 10);
            final safeTarget = target > Duration.zero ? target : Duration.zero;

            if (isAudio) {
              await audioPlayer!.seek(safeTarget);
            } else {
              videoController!.seekTo(safeTarget);
            }
          },
        ),

        // ▶️ / ⏸️ Play/Pause
        IconButton(
          iconSize: 40,
          icon: Icon(isPlaying ? Icons.pause_circle : Icons.play_circle),
          onPressed: onTogglePlayPause,
        ),

        // ⏩ Forward 10s
        IconButton(
          iconSize: 22,
          icon: const Icon(Icons.forward_10),
          onPressed: () async {
            final duration =
                isAudio
                    ? audioPlayer!.duration ?? Duration.zero
                    : videoController!.value.duration;

            final position =
                isAudio
                    ? audioPlayer!.position
                    : videoController!.value.position;

            final target = position + const Duration(seconds: 10);
            final safeTarget = target < duration ? target : duration;

            if (isAudio) {
              await audioPlayer!.seek(safeTarget);
            } else {
              videoController!.seekTo(safeTarget);
            }
          },
        ),

        // ⏭️ Skip Next
        IconButton(
          iconSize: 26,
          icon: const Icon(Icons.skip_next),
          onPressed: () {
            if (onNext != null) {
              onNext!();
              return;
            }
            if (isAudio && audioPlayer!.hasNext) {
              audioPlayer!.seekToNext();
            }
          },
        ),
      ],
    );
  }
}

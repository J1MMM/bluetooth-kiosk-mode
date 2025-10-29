import 'package:flutter/material.dart';
import '../../../../core/services/media_player_service.dart';

/// Simple inline volume control that can be placed anywhere
class InlineVolumeControl extends StatelessWidget {
  final MediaPlayerService mediaPlayerService;
  final double width;
  final bool showLabel;
  final Color? activeColor;

  const InlineVolumeControl({
    super.key,
    required this.mediaPlayerService,
    this.width = 120,
    this.showLabel = false,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: mediaPlayerService,
      builder: (context, child) {
        final volume = mediaPlayerService.volume;
        final isMuted = mediaPlayerService.isMuted;

        return Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Volume icon
              GestureDetector(
                onTap: () => mediaPlayerService.toggleMute(),
                child: Icon(
                  _getVolumeIcon(volume, isMuted),
                  size: 14,
                  color:
                      isMuted
                          ? Colors.red
                          : activeColor ?? Theme.of(context).primaryColor,
                ),
              ),

              // Slider
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 1.5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 4,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 8,
                    ),
                    activeTrackColor:
                        activeColor ?? Theme.of(context).primaryColor,
                    inactiveTrackColor: Colors.white.withOpacity(0.3),
                    thumbColor: activeColor ?? Theme.of(context).primaryColor,
                    overlayColor: (activeColor ??
                            Theme.of(context).primaryColor)
                        .withOpacity(0.2),
                  ),
                  child: Slider(
                    value: volume,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (value) {
                      mediaPlayerService.setVolume(value);
                    },
                  ),
                ),
              ),

              // Volume percentage (optional)
              if (showLabel)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    '${(volume * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  IconData _getVolumeIcon(double volume, bool isMuted) {
    if (isMuted || volume == 0.0) {
      return Icons.volume_off;
    } else if (volume < 0.3) {
      return Icons.volume_mute;
    } else if (volume < 0.7) {
      return Icons.volume_down;
    } else {
      return Icons.volume_up;
    }
  }
}

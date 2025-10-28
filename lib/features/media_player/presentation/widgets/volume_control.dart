import 'package:flutter/material.dart';
import '../../../../core/services/media_player_service.dart';

class VolumeControl extends StatefulWidget {
  final MediaPlayerService mediaPlayerService;

  const VolumeControl({super.key, required this.mediaPlayerService});

  @override
  State<VolumeControl> createState() => _VolumeControlState();
}

class _VolumeControlState extends State<VolumeControl>
    with TickerProviderStateMixin {
  late AnimationController _expandController;
  late AnimationController _fadeController;
  late Animation<double> _expandAnimation;
  late Animation<double> _fadeAnimation;

  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();

    _expandController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeInOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
  }

  @override
  void dispose() {
    _expandController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _toggleExpand() {
    setState(() {
      _isExpanded = !_isExpanded;
    });

    if (_isExpanded) {
      _expandController.forward();
      _fadeController.forward();
    } else {
      _expandController.reverse();
      _fadeController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.mediaPlayerService,
      builder: (context, child) {
        final volume = widget.mediaPlayerService.volume;
        final isMuted = widget.mediaPlayerService.isMuted;

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Volume button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(25),
                  onTap: () {
                    widget.mediaPlayerService.toggleMute();
                  },
                  onLongPress: _toggleExpand,
                  child: Container(
                    width: 50,
                    height: 50,
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      _getVolumeIcon(volume, isMuted),
                      color: isMuted ? Colors.red : Colors.grey.shade700,
                      size: 24,
                    ),
                  ),
                ),
              ),

              // Expandable slider
              SizeTransition(
                sizeFactor: _expandAnimation,
                axis: Axis.horizontal,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Container(
                    width: 120,
                    height: 50,
                    padding: const EdgeInsets.only(right: 16),
                    child: Center(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 16,
                          ),
                          activeTrackColor: Theme.of(context).primaryColor,
                          inactiveTrackColor: Colors.grey.shade300,
                          thumbColor: Theme.of(context).primaryColor,
                          overlayColor: Theme.of(
                            context,
                          ).primaryColor.withOpacity(0.2),
                        ),
                        child: Slider(
                          value: volume,
                          min: 0.0,
                          max: 1.0,
                          divisions: 20,
                          onChanged: (value) {
                            widget.mediaPlayerService.setVolume(value);
                          },
                        ),
                      ),
                    ),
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

/// Alternative compact volume control for when space is limited
class CompactVolumeControl extends StatelessWidget {
  final MediaPlayerService mediaPlayerService;

  const CompactVolumeControl({super.key, required this.mediaPlayerService});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: mediaPlayerService,
      builder: (context, child) {
        final volume = mediaPlayerService.volume;
        final isMuted = mediaPlayerService.isMuted;

        return PopupMenuButton<double>(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              _getVolumeIcon(volume, isMuted),
              color: isMuted ? Colors.red : Colors.grey.shade700,
              size: 20,
            ),
          ),
          itemBuilder:
              (context) => [
                PopupMenuItem<double>(
                  enabled: false,
                  child: StatefulBuilder(
                    builder:
                        (context, setState) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Volume',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                                Text(
                                  '${(volume * 100).round()}%',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: Slider(
                                value: volume,
                                min: 0.0,
                                max: 1.0,
                                divisions: 20,
                                onChanged: (value) {
                                  mediaPlayerService.setVolume(value);
                                  setState(() {});
                                },
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                TextButton.icon(
                                  onPressed:
                                      () => mediaPlayerService.toggleMute(),
                                  icon: Icon(
                                    isMuted
                                        ? Icons.volume_off
                                        : Icons.volume_up,
                                    size: 16,
                                  ),
                                  label: Text(isMuted ? 'Unmute' : 'Mute'),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                  ),
                ),
              ],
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

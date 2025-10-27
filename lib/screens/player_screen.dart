import 'package:flutter/material.dart';
import '../core/core.dart';
import '../features/content_library/content_library.dart';
import '../features/device_management/device_management.dart';
import '../features/media_player/media_player.dart';
import '../features/null_display/null_display.dart';

class PlayerScreen extends StatefulWidget {
  // static const routeName = '/PlayerDemo';

  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late List<DeviceModel> devices;
  late List<MediaModel> media;
  late List<MediaModel> allMedia; // Store all media for filtering
  MediaModel? activeMedia;

  // Current filter state
  MediaType? _currentFilter; // null means "All Content"

  // Data sources
  final _deviceDataSource = SampleDeviceDataSource();
  final _mediaDataSource = SampleMediaDataSource();

  @override
  void initState() {
    super.initState();
    devices = _deviceDataSource.getAllDevices();
    allMedia = _mediaDataSource.getAllMedia();
    media = List.from(allMedia); // Start with all media displayed
  }

  void _toggleStatus(int index) {
    setState(() {
      final currentDevice = devices[index];
      DeviceStatus newStatus;
      switch (currentDevice.status) {
        case DeviceStatus.connect:
          newStatus = DeviceStatus.connected;
          break;
        case DeviceStatus.connected:
          newStatus = DeviceStatus.connect;
          break;
        case DeviceStatus.offline:
          newStatus = DeviceStatus.connect;
          break;
      }
      devices[index] = currentDevice.copyWith(status: newStatus);
    });
  }

  void _togglePlay(int index) {
    setState(() {
      final selected = media[index];
      final newStatus = !selected.isPlaying;

      // Reset all media items in allMedia list
      allMedia = allMedia.map((m) => m.copyWith(isPlaying: false)).toList();

      // Find and update the selected media in allMedia
      final selectedIndex = allMedia.indexWhere((m) => m.id == selected.id);
      if (selectedIndex != -1) {
        allMedia[selectedIndex] = allMedia[selectedIndex].copyWith(
          isPlaying: newStatus,
        );
      }

      // Update the filtered media list
      _applyCurrentFilter();

      // Set or unset the active media
      activeMedia =
          newStatus && selectedIndex != -1 ? allMedia[selectedIndex] : null;
    });
  }

  void _filterContent(MediaType? filterType) {
    setState(() {
      _currentFilter = filterType;
      _applyCurrentFilter();
    });
  }

  void _applyCurrentFilter() {
    if (_currentFilter == null) {
      // Show all content
      media = List.from(allMedia);
    } else {
      // Filter by type
      media = allMedia.where((item) => item.type == _currentFilter).toList();
    }
  }

  IconData _getMediaType(MediaType type) {
    switch (type) {
      case MediaType.music:
        return Icons.music_note_rounded;
      case MediaType.movie:
        return Icons.local_movies_rounded;
      case MediaType.dialogue:
        return Icons.voice_chat;
    }
  }

  (String title, Color bgColor, Color fgColor) _getChipData(MediaType type) {
    switch (type) {
      case MediaType.music:
        return (
          AppStrings.mediaTypeMusic,
          AppColors.musicBackground,
          AppColors.musicForeground,
        );
      case MediaType.movie:
        return (
          AppStrings.mediaTypeMovie,
          AppColors.movieBackground,
          AppColors.movieForeground,
        );
      case MediaType.dialogue:
        return (
          AppStrings.mediaTypeDialogue,
          AppColors.dialogueBackground,
          AppColors.dialogueForeground,
        );
    }
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = activeMedia?.type == MediaType.movie;

    // Detect if this is a "mobile" layout
    final isMobile = MediaQuery.of(context).size.width < AppSizes.tabletBreakpoint;

    return BaseLayout(
      connectionContent: Expanded(
        child: ListView.builder(
          itemCount: devices.length,
          itemBuilder: (context, index) {
            final device = devices[index];
            String buttonText;
            Color backgroundColor;
            Color foregroundColor;

            switch (device.status) {
              case DeviceStatus.connect:
                buttonText = 'connect';
                backgroundColor = const Color.fromARGB(255, 226, 226, 226);
                foregroundColor = Colors.black;
                break;
              case DeviceStatus.connected:
                buttonText = 'connected';
                backgroundColor = const Color(0xFF030211);
                foregroundColor = Colors.white;
                break;
              case DeviceStatus.offline:
                buttonText = 'offline';
                backgroundColor = const Color.fromARGB(255, 203, 203, 203);
                foregroundColor = const Color.fromARGB(255, 119, 119, 119);
                break;
            }

            return AvailableDeviceContainer(
              deviceName: device.name,
              deviceFeat: device.features,
              onPressed: () => _toggleStatus(index),
              connectionButton: buttonText,
              bgcolor: backgroundColor,
              fgcolor: foregroundColor,
            );
          },
        ),
      ),

      // 🎬 Media Player Section (for music and video on mobile)
      mediaPlayerContent: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.paddingM,
          vertical: AppSizes.paddingM,
        ),
        child: activeMedia != null
            ? (isVideo && !isMobile
                ? const PauseDisplay()
                : MediaPlayerSection(media: activeMedia!))
            : const SelectMediaDisplay(),
      ),

      contentLibraryMenu: ContentLibraryMenu(
        allContent: () => _filterContent(null),
        movieContent: () => _filterContent(MediaType.movie),
        musicContent: () => _filterContent(MediaType.music),
        dialogueContent: () => _filterContent(MediaType.dialogue),
        selectedFilter: _currentFilter,
      ),

      mediaContent: Expanded(
        child: (isVideo && !isMobile && activeMedia != null)
          ? Container(
              color: const Color(0xFF030211),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChewieVideoPlayerSection(
                    media: activeMedia!,
                    onExit: () {
                      setState(() {
                        activeMedia = null;
                        media = media.map((m) => m.copyWith(isPlaying: false)).toList();
                      });
                    },
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: media.length,
              itemBuilder: (context, index) {
                final item = media[index];
                final isPlaying = item.isPlaying;
                final (chipTitle, chipBgColor, chipFgColor) = _getChipData(item.type);

                return MediaContentContainer(
                  mediaIcons: _getMediaType(item.type),
                  mediaTitle: item.title,
                  chipTitle: chipTitle,
                  chipIcon: _getMediaType(item.type),
                  chipBgColor: chipBgColor,
                  chipFgColor: chipFgColor,
                  mediaDesc: item.description,
                  mediaDuration: _formatDuration(item.duration),
                  buttonIcons:
                      isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  buttonText: isPlaying ? 'Stop' : 'Play',
                  bgcolor: isPlaying
                      ? const Color.fromARGB(255, 226, 226, 226)
                      : const Color(0xFF030211),
                  fgcolor: isPlaying ? const Color(0xFF030211) : Colors.white,
                  onPressed: () => _togglePlay(index),
                );
              },
            ),
      ),
    );
  }
}

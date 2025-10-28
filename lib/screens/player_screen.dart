import 'package:flutter/material.dart';
import '../core/core.dart';
import '../core/services/media_player_service.dart';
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
  List<MediaModel> media = [];
  List<MediaModel> allMedia = []; // Store all media for filtering
  MediaModel? activeMedia;
  bool isLoadingMedia = true;
  String? errorMessage;

  // Current filter state
  MediaType? _currentFilter; // null means "All Content"

  // Services
  final _deviceDataSource = SampleDeviceDataSource();
  final _cloudMediaDataSource = CloudMediaDataSource();
  final _sampleMediaDataSource = SampleMediaDataSource(); // Fallback
  late MediaPlayerService _mediaPlayerService;

  @override
  void initState() {
    super.initState();
    devices = _deviceDataSource.getAllDevices();
    _mediaPlayerService = MediaPlayerService();
    _loadMediaData();
  }

  /// Load media data from cloud API with fallback to sample data
  Future<void> _loadMediaData() async {
    setState(() {
      isLoadingMedia = true;
      errorMessage = null;
    });

    try {
      // Try to load from cloud API
      allMedia = await _cloudMediaDataSource.getAllMedia();
      media = List.from(allMedia); // Start with all media displayed

      setState(() {
        isLoadingMedia = false;
      });
    } catch (e) {
      print('Failed to load cloud media, using sample data: $e');

      // Fallback to sample data
      try {
        allMedia = _sampleMediaDataSource.getAllMedia();
        media = List.from(allMedia);

        setState(() {
          isLoadingMedia = false;
          errorMessage = 'Using offline data - Cloud API unavailable';
        });
      } catch (fallbackError) {
        setState(() {
          isLoadingMedia = false;
          errorMessage = 'Failed to load media data';
        });
      }
    }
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

  void _togglePlay(int index) async {
    final selected = media[index];
    final wasPlaying = selected.isPlaying;

    // Always stop current media first to ensure proper state termination
    if (_mediaPlayerService.currentMedia != null) {
      await _mediaPlayerService.stop();
    }

    setState(() {
      // Reset all media items to not playing
      allMedia = allMedia.map((m) => m.copyWith(isPlaying: false)).toList();

      // Update the filtered media list to reflect changes
      _applyCurrentFilter();

      if (!wasPlaying) {
        // Find and update the selected media to playing
        final selectedIndex = allMedia.indexWhere((m) => m.id == selected.id);
        if (selectedIndex != -1) {
          allMedia[selectedIndex] = allMedia[selectedIndex].copyWith(
            isPlaying: true,
          );

          // Update the filtered media list
          _applyCurrentFilter();

          // Set active media
          activeMedia = allMedia[selectedIndex];
        }
      } else {
        // Media was playing, now stopped
        activeMedia = null;
      }
    });

    // Load new media in the service if we're starting playback
    if (!wasPlaying && activeMedia != null) {
      // The MediaPlayerSection will handle loading and playing the media
      // through the service when it receives the new activeMedia
    }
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

  /// Refresh media data from cloud API
  Future<void> _refreshMediaData() async {
    _cloudMediaDataSource.clearCache();
    await _loadMediaData();
  }

  /// Build media content with loading states
  Widget _buildMediaContent() {
    if (isLoadingMedia) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading media content...'),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.warning_amber_rounded, size: 48, color: Colors.orange),
            SizedBox(height: 16),
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.orange),
            ),
            SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _refreshMediaData,
              icon: Icon(Icons.refresh),
              label: Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (media.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.library_music_outlined, size: 48, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'No media found for the selected filter',
              style: TextStyle(color: Colors.grey),
            ),
            SizedBox(height: 16),
            TextButton(
              onPressed: () => _filterContent(null),
              child: Text('Show All Content'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshMediaData,
      child: ListView.builder(
        itemCount: media.length,
        itemBuilder: (context, index) {
          final item = media[index];
          final isPlaying = item.isPlaying;
          final (chipTitle, chipBgColor, chipFgColor) = _getChipData(item.type);

          // Check if this item is currently being processed by the media service
          final isCurrentMedia =
              _mediaPlayerService.currentMedia?.id == item.id;
          final serviceState = _mediaPlayerService.stateData;
          final itemIsLoading = isCurrentMedia && serviceState.isLoading;
          final itemHasError = isCurrentMedia && serviceState.hasError;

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
            bgcolor:
                isPlaying
                    ? Color.fromARGB(255, 226, 226, 226)
                    : Color(0xFF030211),
            fgcolor: isPlaying ? Color(0xFF030211) : Colors.white,
            isLoading: itemIsLoading,
            hasError: itemHasError,
            onPressed: () => _togglePlay(index),
          );
        },
      ),
    );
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
  void dispose() {
    _cloudMediaDataSource.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = activeMedia?.type == MediaType.movie;

    // Detect if this is a "mobile" layout
    final isMobile =
        MediaQuery.of(context).size.width < AppSizes.tabletBreakpoint;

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
        child:
            activeMedia != null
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
        child: ListenableBuilder(
          listenable: _mediaPlayerService,
          builder: (context, child) => _buildMediaContent(),
        ),
      ),
    );
  }
}

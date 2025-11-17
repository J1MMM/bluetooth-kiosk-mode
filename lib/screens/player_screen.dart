import 'package:flutter/material.dart';
import '../core/core.dart';
import '../core/services/demo_bluetooth_service.dart';
import '../core/services/content_refresh_service.dart';
import '../features/content_library/content_library.dart';
import '../features/device_management/device_management.dart';
import '../features/media_player/media_player.dart';
import '../features/null_display/null_display.dart';
import '../features/content_library/data/datasources/local_media_data_source.dart';

class PlayerScreen extends StatefulWidget {
  // static const routeName = '/PlayerDemo';

  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  List<MediaModel> media = [];
  List<MediaModel> allMedia = []; // Store all media for filtering
  MediaModel? activeMedia;
  bool isLoadingMedia = true;
  String? errorMessage;

  // Current filter state
  MediaType? _currentFilter; // null means "All Content"

  // Tab navigation state (0 = Devices, 1 = Media Library)
  int _selectedTab = 0;

  // Track previous connection state to detect transitions
  bool _wasConnected = false;

  // Track if we're in the middle of switching devices (to preserve playback)
  bool _isSwitchingDevice = false;

  // Note: Removed tab navigation - now using BaseLayout directly

  // Services
  final _localMediaDataSource = LocalMediaDataSource();
  final _sampleMediaDataSource = SampleMediaDataSource(); // Fallback
  late MediaPlayerService _mediaPlayerService;
  late DemoBluetoothService _bluetoothService;
  final _contentRefreshService = ContentRefreshService();

  @override
  void initState() {
    super.initState();
    _mediaPlayerService = MediaPlayerService();
    _bluetoothService = DemoBluetoothService();

    // Listen to Bluetooth service for status changes
    _bluetoothService.addListener(_onBluetoothStateChanged);

    // Listen to content refresh service for refresh notifications
    _contentRefreshService.addListener(_onContentRefreshRequested);

    _loadMediaData();

    // Auto-scan for devices on app start with delay
    _initBluetoothOnStart();
  }

  /// Handle content refresh request
  void _onContentRefreshRequested() {
    debugPrint('Content refresh requested - reloading media data');
    _refreshMediaData();
  }

  Future<void> _initBluetoothOnStart() async {
    // Small delay to let the app fully initialize
    print("Start Delay before Bluetooth Scan");
    await Future.delayed(const Duration(seconds: 2));

    try {
      print("Initiating Bluetooth Scan on App Start");
      // Auto-scan for devices if permissions are granted
      await _bluetoothService.scanDevices();
      debugPrint('Bluetooth scan started on app init');

      // Check for connected devices and initialize connection state
      if (_bluetoothService.isConnected) {
        final connectedDevice = _bluetoothService.connectedDevices.first;
        debugPrint(
          'Already connected to: ${connectedDevice.name} (${connectedDevice.address})',
        );
        // Set initial connection state to prevent unwanted tab switching
        _wasConnected = true;
      } else {
        debugPrint('No device currently connected');
        _wasConnected = false;
      }
    } catch (e) {
      debugPrint('Startup Bluetooth scan failed: $e');
    }
  }

  /// Load media data from local folder with fallback to sample data
  Future<void> _loadMediaData() async {
    setState(() {
      isLoadingMedia = true;
      errorMessage = null;
    });

    try {
      // Try to load from local folder
      allMedia = await _localMediaDataSource.getAllMediaFromDefault();

      // Restore playback state from media player service
      _restorePlaybackState();

      setState(() {
        isLoadingMedia = false;
        _applyCurrentFilter();
      });
    } catch (e) {
      print('Failed to load local media, using sample data: $e');

      // Fallback to sample data
      try {
        allMedia = _sampleMediaDataSource.getAllMedia();

        // Restore playback state from media player service
        _restorePlaybackState();

        setState(() {
          isLoadingMedia = false;
          errorMessage = 'Using bundled sample data - Local folder unavailable';
          _applyCurrentFilter();
        });
      } catch (fallbackError) {
        setState(() {
          isLoadingMedia = false;
          errorMessage = 'Failed to load local media data';
        });
      }
    }
  }

  /// Handle Bluetooth state changes
  void _onBluetoothStateChanged() {
    final isNowConnected = _bluetoothService.isConnected;
    final isConnecting = _bluetoothService.connectingAddress != null;

    // Removed automatic tab switching - user stays on current tab
    // Playback continues uninterrupted during device switch

    // If device disconnects while playing, stop media
    // BUT: Don't stop if we're in the middle of switching devices
    // OR if we're currently connecting/pairing to a device
    // This allows seamless handover between devices and prevents interruption
    // when pairing an unpaired device
    if (!isNowConnected &&
        activeMedia != null &&
        !_isSwitchingDevice &&
        !isConnecting) {
      _stopCurrentMedia();
    }

    // If we were switching and now we're connected, clear the switching flag
    if (_isSwitchingDevice && isNowConnected) {
      _isSwitchingDevice = false;
      debugPrint('Device switch completed - media continues playing');
    }

    // Update the previous connection state
    _wasConnected = isNowConnected;

    // Trigger UI update to reflect connection state changes
    setState(() {});
  }

  /// Stop current media and reset state
  Future<void> _stopCurrentMedia() async {
    if (_mediaPlayerService.currentMedia != null) {
      await _mediaPlayerService.stop();
    }

    setState(() {
      allMedia = allMedia.map((m) => m.copyWith(isPlaying: false)).toList();
      _applyCurrentFilter();
      activeMedia = null;
    });
  }

  void _togglePlay(int index) async {
    // Check if device is connected before allowing media playback
    // if (!_bluetoothService.isConnected) {
    //   _showDeviceRequiredDialog();
    //   return;
    // }

    final selected = media[index];
    final currentMediaInService = _mediaPlayerService.currentMedia;
    final serviceState = _mediaPlayerService.stateData;
    final isCurrentMedia = currentMediaInService?.id == selected.id;
    final isServicePlaying = serviceState.isPlaying;
    final isServicePaused = serviceState.state == MediaPlayerState.paused;

    debugPrint(
      'Toggle play for ${selected.title}, isCurrentMedia: $isCurrentMedia, isServicePlaying: $isServicePlaying, isServicePaused: $isServicePaused',
    );

    // If this is the current media and it's playing, pause it
    if (isCurrentMedia && isServicePlaying) {
      debugPrint('Pausing current media: ${selected.title}');
      await _mediaPlayerService.pause();
      setState(() {
        // Update all media items to reflect paused state
        allMedia =
            allMedia
                .map(
                  (m) => m.id == selected.id ? m.copyWith(isPlaying: false) : m,
                )
                .toList();
        _applyCurrentFilter();
        // Keep activeMedia so it can be resumed
      });
      return;
    }

    // If this is the current media and it's paused, resume playback
    if (isCurrentMedia && isServicePaused) {
      debugPrint('Resuming paused media: ${selected.title}');
      await _mediaPlayerService.play();
      setState(() {
        // Update all media items to reflect playing state
        allMedia =
            allMedia
                .map(
                  (m) => m.id == selected.id ? m.copyWith(isPlaying: true) : m,
                )
                .toList();
        _applyCurrentFilter();
        activeMedia = selected;
      });
      return;
    }

    // If this is a different media or no media is loaded, stop current and load new
    if (currentMediaInService != null && !isCurrentMedia) {
      debugPrint('Stopping current media and loading new: ${selected.title}');
      await _mediaPlayerService.stop();
    }

    setState(() {
      // Reset all media items to not playing
      allMedia = allMedia.map((m) => m.copyWith(isPlaying: false)).toList();

      // Update the filtered media list to reflect changes
      _applyCurrentFilter();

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
    });

    // Load new media in the service
    if (activeMedia != null) {
      debugPrint('Loading media: ${activeMedia!.title}');
      // Defer media loading to after build completes to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _mediaPlayerService.loadMedia(activeMedia!);
        // Auto-play after loading
        await _mediaPlayerService.play();
      });
    }
  }

  void _playNext() async {
    if (media.isEmpty || activeMedia == null) return;
    final currentIndex = media.indexWhere((m) => m.id == activeMedia!.id);
    if (currentIndex == -1) return;
    final nextIndex = (currentIndex + 1) % media.length;
    await _playAtIndex(nextIndex);
  }

  void _playPrevious() async {
    if (media.isEmpty || activeMedia == null) return;
    final currentIndex = media.indexWhere((m) => m.id == activeMedia!.id);
    if (currentIndex == -1) return;
    final prevIndex = (currentIndex - 1 + media.length) % media.length;
    await _playAtIndex(prevIndex);
  }

  Future<void> _playAtIndex(int index) async {
    if (index < 0 || index >= media.length) return;
    // Stop current media first
    if (_mediaPlayerService.currentMedia != null) {
      await _mediaPlayerService.stop();
    }

    final selected = media[index];
    setState(() {
      // Reset all
      allMedia = allMedia.map((m) => m.copyWith(isPlaying: false)).toList();
      // Mark selected
      final selectedAllIndex = allMedia.indexWhere((m) => m.id == selected.id);
      if (selectedAllIndex != -1) {
        allMedia[selectedAllIndex] = allMedia[selectedAllIndex].copyWith(
          isPlaying: true,
        );
      }
      _applyCurrentFilter();
      activeMedia = selected;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _mediaPlayerService.loadMedia(selected);
    });
  }

  /// Show dialog when device connection is required
  void _showDeviceRequiredDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Device Required'),
            content: const Text(
              'Please connect to a Bluetooth device before playing media.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  void _filterContent(MediaType? filterType) {
    setState(() {
      _currentFilter = filterType;
      _applyCurrentFilter();
    });
  }

  void _applyCurrentFilter() {
    if (_currentFilter == null) {
      // Show all content with movies first, then music, then others
      media = List.from(allMedia);
      media.sort((a, b) {
        int rank(MediaType t) {
          if (t == MediaType.movie) return 0;
          if (t == MediaType.music) return 1;
          return 2; // any other types last
        }

        final r = rank(a.type).compareTo(rank(b.type));
        if (r != 0) return r;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    } else {
      // Filter by type
      media = allMedia.where((item) => item.type == _currentFilter).toList();
    }
  }

  /// Refresh media data from local folder
  Future<void> _refreshMediaData() async {
    await _loadMediaData();
  }

  /// Restore playback state from media player service
  /// Updates isPlaying flag on media items based on current service state
  void _restorePlaybackState() {
    final currentMedia = _mediaPlayerService.currentMedia;
    final isPlaying = _mediaPlayerService.isPlaying;

    if (currentMedia != null) {
      // Update the media item's isPlaying state based on service state
      for (int i = 0; i < allMedia.length; i++) {
        if (allMedia[i].id == currentMedia.id) {
          allMedia[i] = MediaModel(
            id: allMedia[i].id,
            title: allMedia[i].title,
            description: allMedia[i].description,
            duration: allMedia[i].duration,
            type: allMedia[i].type,
            url: allMedia[i].url,
            isPlaying: isPlaying, // Set based on service state
          );
          // Update activeMedia if it matches
          if (activeMedia?.id == currentMedia.id) {
            activeMedia = allMedia[i];
          }
          break;
        }
      }
    } else {
      // No media playing, ensure all items have isPlaying = false
      for (int i = 0; i < allMedia.length; i++) {
        if (allMedia[i].isPlaying) {
          allMedia[i] = MediaModel(
            id: allMedia[i].id,
            title: allMedia[i].title,
            description: allMedia[i].description,
            duration: allMedia[i].duration,
            type: allMedia[i].type,
            url: allMedia[i].url,
            isPlaying: false,
          );
        }
      }
      if (activeMedia != null && activeMedia!.isPlaying) {
        activeMedia = MediaModel(
          id: activeMedia!.id,
          title: activeMedia!.title,
          description: activeMedia!.description,
          duration: activeMedia!.duration,
          type: activeMedia!.type,
          url: activeMedia!.url,
          isPlaying: false,
        );
      }
    }
  }

  /// Handle tab change
  void _onTabChanged(int index) {
    setState(() {
      _selectedTab = index;
    });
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
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: media.length,
        itemBuilder: (context, index) {
          final item = media[index];
          final (chipTitle, chipBgColor, chipFgColor) = _getChipData(item.type);

          // Check if this item is currently being processed by the media service
          final isCurrentMedia =
              _mediaPlayerService.currentMedia?.id == item.id;
          final serviceState = _mediaPlayerService.stateData;
          final itemIsLoading = isCurrentMedia && serviceState.isLoading;
          final itemHasError = isCurrentMedia && serviceState.hasError;

          // Use service state for isPlaying if this is the current media
          // Otherwise use the item's isPlaying property
          final isPlaying =
              isCurrentMedia ? serviceState.isPlaying : item.isPlaying;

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

  Future<void> _pairAndConnect(DemoBluetoothDevice device) async {
    final existing = _bluetoothService.allDevices.firstWhere(
      (d) => d.address == device.address,
      orElse: () => device,
    );

    debugPrint("========== Connect START ==========");
    debugPrint("Target: ${existing.name} (${existing.address})");

    // If already paired, jump straight to connect
    if (existing.isPaired) {
      debugPrint("Already paired → connect directly");
      _bluetoothService.setConnecting(device.address);

      await _bluetoothService.connectA2dp(device.address);
      return;
    }

    // Pair first
    debugPrint("Pairing...");
    final paired = await _bluetoothService.pairDevice(device.address);

    if (!paired) {
      debugPrint("❌ Pairing failed");
      return;
    }

    // Wait for REAL OS paired signal
    debugPrint("Waiting for OS to finish pairing…");

    final ok = await _bluetoothService.waitForA2dpReady(device.address);
    if (!ok) {
      debugPrint("❌ A2DP not ready");
      return;
    }

    debugPrint("Pairing done → connecting");

    _bluetoothService.setConnecting(device.address);
    await _bluetoothService.connectA2dp(device.address);
  }

  void _setSwitchingTimeout() {
    Future.delayed(const Duration(seconds: 10), () {
      if (_isSwitchingDevice) {
        _isSwitchingDevice = false;
        debugPrint('Timeout: clearing _isSwitchingDevice');
      }
    });
  }

  Future<void> _switchToAnotherDevice(DemoBluetoothDevice device) async {


    // Disconnect current device (A) but keep media alive
    final disconnected = await _bluetoothService.disconnect();
    await Future.delayed(Duration(milliseconds: disconnected ? 1000 : 500));
    debugPrint('====================================================================');
    debugPrint('Disconnected: $disconnected');

    // await Future.delayed(Duration(milliseconds: disconnected ? 1000 : 500));

    // Connect new device (B)
    await _pairAndConnect(device);

    // Clear switching flag
    _setSwitchingTimeout();
  }

//   Future<void> _switchToAnotherDevice(DemoBluetoothDevice device) async {
//   debugPrint('Switching devices - letting OS handle A2DP handover');

//   // Simply connect to new device
//   await _bluetoothService.connectA2dp(device.address);

//   _setSwitchingTimeout();
// }




  Future<void> _disconnectAndStopMedia() async {
    await _stopCurrentMedia();

    final disconnected = await _bluetoothService.disconnect();
    if (disconnected) {
      debugPrint('Device disconnected');
      await Future.delayed(const Duration(milliseconds: 1000));
    }
    // Refresh device list
    await _bluetoothService.scanDevices();
  }

  /// Handle device actions using demo Bluetooth service
  Future<void> _handleDemoDeviceAction(DemoBluetoothDevice device) async {
    try {
      // ⛔ Prevent switching while A2DP is still switching
      // if (_bluetoothService.isSwitching) {
      //   debugPrint("⛔ Ignored — A2DP still switching...");
      //   return;
      // }

      final connectedAddress = _bluetoothService.connectedAddress;
      final isSameDevice = connectedAddress == device.address;
      final isSwitching =
          connectedAddress != null && connectedAddress != device.address;

      // ------------------------------------------------------------
      // 1. If the device is already connected → Disconnect it
      // ------------------------------------------------------------
      if (isSameDevice) {
        debugPrint('====================================================================');
        debugPrint('Device already connected → disconnecting and stopping media');
        await _disconnectAndStopMedia();
        return;
      }

      // Mark that we are switching/pairing to avoid triggering stop media callbacks
      _isSwitchingDevice = true;

      // ------------------------------------------------------------
      // 2. If switching between two devices
      //    (Device A → Device B)
      // ------------------------------------------------------------
      if (isSwitching) {
        debugPrint('====================================================================');
        debugPrint('Switching devices → switching to another device');
        await _switchToAnotherDevice(device);
        return;
      }

      // ------------------------------------------------------------
      // 3. No device connected yet → Pair + Connect normally
      // ------------------------------------------------------------
      debugPrint('====================================================================');
      debugPrint('No device connected yet → Pairing + Connecting normally');
      await _pairAndConnect(device);

      // Clear switching flag safely
      _setSwitchingTimeout();
    } catch (e) {
      _isSwitchingDevice = false;
      _bluetoothService.setConnecting(null); // Clear connecting state on error
      debugPrint('Device action error: $e');
    }
    debugPrint('====================================================================');
    debugPrint('Device action completed');
  }

  @override
  void dispose() {
    _bluetoothService.removeListener(_onBluetoothStateChanged);
    _contentRefreshService.removeListener(_onContentRefreshRequested);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = activeMedia?.type == MediaType.movie;

    // Detect if this is a "mobile" layout
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < AppSizes.tabletBreakpoint;
    final isTabletLandscape =
        size.width >= AppSizes.tabletBreakpoint && size.width > size.height;

    return ListenableBuilder(
      listenable: _bluetoothService,
      builder: (context, _) {
        return BaseLayout(
          selectedTab: _selectedTab,
          onTabChanged: _onTabChanged,
          onScanDevices: () async {
            await _bluetoothService.scanDevices();
          },
          isScanning: _bluetoothService.isScanning,
          connectionContent: ListenableBuilder(
            listenable: _bluetoothService,
            builder: (context, child) {
              final allDevices = _bluetoothService.allDevices;

              // Show permission error state
              if (_bluetoothService.status.toLowerCase().contains(
                'permission',
              )) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.security, size: 48, color: Colors.orange),
                      const SizedBox(height: 12),
                      const Text(
                        'Bluetooth Permissions Required',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () async {
                          await _bluetoothService.ensurePermissions();
                        },
                        child: const Text('Grant Permissions'),
                      ),
                    ],
                  ),
                );
              }

              // Scanning state is now shown in the button, not blocking the page

              // Show empty state
              if (allDevices.isEmpty) {
                return Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.bluetooth_searching,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No Devices Found',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        // ElevatedButton(
                        //   onPressed: () async {
                        //     await _bluetoothService.scanDevices();
                        //   },
                        //   child: const Text('Scan for Devices'),
                        // ),
                      ],
                    ),
                  ),
                );
              }

              // Show real Bluetooth devices
              return Expanded(
                child: ListView.builder(
                  itemCount: allDevices.length,
                  itemBuilder: (context, index) {
                    final device = allDevices[index];
                    final isConnected =
                        device.address == _bluetoothService.connectedAddress;
                    final isConnecting = _bluetoothService.isConnectingTo(
                      device.address,
                    );
                    String buttonText;
                    Color backgroundColor;
                    Color foregroundColor;

                    // Determine button state based on device status
                    if (isConnected) {
                      buttonText = 'connected';
                      backgroundColor = const Color(0xFF030211);
                      foregroundColor = Colors.white;
                    } else if (device.isPaired) {
                      buttonText = 'connect';
                      backgroundColor = const Color.fromARGB(
                        255,
                        226,
                        226,
                        226,
                      );
                      foregroundColor = Colors.black;
                    } else {
                      buttonText = 'pair';
                      backgroundColor = Colors.blue.shade600;
                      foregroundColor = Colors.white;
                    }

                    return AvailableDeviceContainer(
                      deviceName: device.name,
                      deviceFeat:
                          device.isPaired
                              ? 'Paired Bluetooth Device'
                              : 'Available Bluetooth Device',
                      onPressed: () => _handleDemoDeviceAction(device),
                      connectionButton: buttonText,
                      bgcolor: backgroundColor,
                      fgcolor: foregroundColor,
                      isLoading: isConnecting,
                    );
                  },
                ),
              );
            },
          ),

          // 🎬 Media Player Section (for music and video on mobile only)
          mediaPlayerContent:
              !isTabletLandscape
                  ? ListenableBuilder(
                    listenable: Listenable.merge([
                      _bluetoothService,
                      _mediaPlayerService,
                    ]),
                    builder: (context, child) {
                      // print('Rebuilding Media Player Content, activeMedia: $activeMedia');
                      // print(
                      //   'Bluetooth connected: ${_bluetoothService.isConnected}, '
                      //   'MediaPlayer currentMedia: ${_mediaPlayerService.currentMedia}',
                      // );
                      // print("isMobile: $isMobile, isVideo: $isVideo");
                      return activeMedia != null
                          ? MediaPlayerSection(
                              media: activeMedia!,
                              onNext: _playNext,
                              onPrevious: _playPrevious,
                              fullWidth: true, // Full width and no border radius on mobile
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSizes.paddingM,
                                vertical: AppSizes.paddingM,
                              ),
                              child: _buildNoDeviceOrMediaDisplay(),
                            );
                    },
                  )
                  : const SizedBox.shrink(), // hide player here in tablet landscape (shows in mediaContent instead)

          contentLibraryMenu: ContentLibraryMenu(
            allContent: () => _filterContent(null),
            movieContent: () => _filterContent(MediaType.movie),
            musicContent: () => _filterContent(MediaType.music),
            selectedFilter: _currentFilter,
            expandButtons: !isTabletLandscape, // Don't expand buttons on tablet landscape
          ),
          mediaContent: ListenableBuilder(
            listenable: _mediaPlayerService,
            builder: (context, child) {
              // When tablet landscape and media is playing → show player here (video or music)
              if (isTabletLandscape && activeMedia != null) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Media player that fills entire space (video or music)
                    MediaPlayerSection(
                      media: activeMedia!,
                      onNext: _playNext,
                      onPrevious: _playPrevious,
                      fullWidth: true, // Enable full width for tablet landscape
                    ),
                    // Close button for both video and music
                    Positioned(
                      top: AppSizes.paddingM,
                      right: AppSizes.paddingM,
                      child: IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: AppSizes.iconS,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          padding: const EdgeInsets.all(AppSizes.paddingS),
                          minimumSize: const Size(AppSizes.iconS, AppSizes.iconS),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(() {
                            activeMedia = null;
                            _mediaPlayerService.stop();
                          });
                        },
                      ),
                    ),
                  ],
                );
              }

              // Otherwise, show normal content list/grid
              return _buildMediaContent();
            },
          ),
        );
      },
    );
  }

  /// Build display when no device is connected or no media selected
  Widget _buildNoDeviceOrMediaDisplay() {
    if (!_bluetoothService.isConnected) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bluetooth_disabled,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No Device Connected',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Connect to a Bluetooth device to start playing media',
              style: TextStyle(color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else {
      return const SelectMediaDisplay();
    }
  }
}

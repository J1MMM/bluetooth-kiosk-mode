import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:soundbar_kiosk_app/core/core.dart';
import 'package:soundbar_kiosk_app/core/services/download_service.dart';
import 'package:soundbar_kiosk_app/core/services/content_refresh_service.dart';
import 'package:soundbar_kiosk_app/core/services/media_player_service.dart';

enum DeviceConnectionStatus { connected, available, offline }

enum StorageType { local, drive }

enum FileType { audio, video, image, document }

/// Model for cloud files from API
class CloudFile {
  final String id;
  final String name;
  final String mimeType;
  final int size;
  final String modifiedTime;
  final String downloadLink;
  final String streamLink;
  final bool isMusic;

  CloudFile({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.modifiedTime,
    required this.downloadLink,
    required this.streamLink,
    required this.isMusic,
  });

  factory CloudFile.fromJson(Map<String, dynamic> json, bool isMusic) {
    return CloudFile(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      mimeType: json['mimeType'] ?? '',
      size: json['size'] ?? 0,
      modifiedTime: json['modifiedTime'] ?? '',
      downloadLink: json['downloadLink'] ?? '',
      streamLink: json['streamLink'] ?? '',
      isMusic: isMusic,
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024)
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

/// Large modal popup for admin settings with PIN access
class AdminSettingsModal extends StatefulWidget {
  const AdminSettingsModal({super.key});

  @override
  State<AdminSettingsModal> createState() => _AdminSettingsModalState();

  /// Shows the admin settings modal with PIN verification
  static Future<void> show(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const AdminSettingsModal();
      },
    );
  }
}

class _AdminSettingsModalState extends State<AdminSettingsModal> {
  bool _isPinVerified = false;
  final TextEditingController _pinController = TextEditingController();
  final String _adminPin =
      '1234'; // Mock PIN - in production this should be more secure
  final KioskService _kioskService = KioskService();

  // Content Library state
  List<CloudFile> _cloudFiles = [];
  bool _isLoadingContent = false;
  Set<String> _downloadingFiles = {};
  Map<String, double> _downloadProgress = {};
  final DownloadService _downloadService = DownloadService.instance;
  final MediaPlayerService _mediaPlayerService = MediaPlayerService();

  Timer? _progressUpdateTimer;

  @override
  void initState() {
    super.initState();
    // Load content when PIN is verified
    // Start periodic progress updates for active downloads
    _startProgressUpdates();
  }

  @override
  void dispose() {
    _progressUpdateTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  /// Start periodic updates for download progress
  void _startProgressUpdates() {
    _progressUpdateTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      // Update progress for active downloads
      _updateDownloadProgress();
    });
  }

  /// Update download progress for active downloads by checking file sizes
  Future<void> _updateDownloadProgress() async {
    if (_downloadingFiles.isEmpty) return;

    bool hasUpdates = false;
    final updatedProgress = Map<String, double>.from(_downloadProgress);

    for (final fileId in _downloadingFiles) {
      try {
        final file = _cloudFiles.firstWhere((f) => f.id == fileId);
        final downloadsDir = await _downloadService.getDownloadsDirectory();
        final sanitizedFileName =
            file.name
                .replaceAll(RegExp(r'[<>:"|?*]'), '_')
                .replaceAll(RegExp(r'[/\\]'), '_')
                .trim();
        final filePath = p.join(downloadsDir.path, sanitizedFileName);
        final partialFile = File(filePath);

        if (await partialFile.exists()) {
          final currentSize = await partialFile.length();
          final totalSize = file.size;

          if (totalSize > 0 && currentSize > 0) {
            final progress = (currentSize / totalSize).clamp(0.0, 1.0);
            if ((updatedProgress[fileId] ?? 0.0) != progress) {
              updatedProgress[fileId] = progress;
              hasUpdates = true;
            }
          }
        }
      } catch (e) {
        // File not found or error, skip
      }
    }

    if (hasUpdates && mounted) {
      setState(() {
        _downloadProgress = updatedProgress;
      });
    }
  }

  /// Load content from both APIs
  Future<void> _loadContent() async {
    if (_isLoadingContent) return;

    setState(() {
      _isLoadingContent = true;
    });

    try {
      final futures = await Future.wait([
        _fetchMusicFiles(),
        _fetchMovieFiles(),
      ]);

      final musicFiles = futures[0];
      final movieFiles = futures[1];

      // Restore download state for active downloads
      final activeDownloads = _downloadService.activeDownloads;
      final restoredDownloadingFiles = <String>{};
      final restoredDownloadProgress = <String, double>{};

      // Check which files are actively downloading
      for (final file in [...musicFiles, ...movieFiles]) {
        if (activeDownloads.contains(file.id)) {
          restoredDownloadingFiles.add(file.id);

          // Try to estimate progress from partial file size
          try {
            final downloadsDir = await _downloadService.getDownloadsDirectory();
            final sanitizedFileName =
                file.name
                    .replaceAll(RegExp(r'[<>:"|?*]'), '_')
                    .replaceAll(RegExp(r'[/\\]'), '_')
                    .trim();
            final filePath = p.join(downloadsDir.path, sanitizedFileName);
            final partialFile = File(filePath);

            if (await partialFile.exists()) {
              final currentSize = await partialFile.length();
              final totalSize = file.size;

              // Calculate progress if we have both sizes
              if (totalSize > 0 && currentSize > 0) {
                final estimatedProgress = (currentSize / totalSize).clamp(
                  0.0,
                  1.0,
                );
                restoredDownloadProgress[file.id] = estimatedProgress;
              } else {
                // Set a small value to show download is in progress
                restoredDownloadProgress[file.id] = 0.01;
              }
            } else {
              // File doesn't exist yet, set minimal progress
              restoredDownloadProgress[file.id] = 0.01;
            }
          } catch (e) {
            // If we can't estimate, just show minimal progress
            restoredDownloadProgress[file.id] = 0.01;
          }
        }
      }

      setState(() {
        _cloudFiles = [...musicFiles, ...movieFiles];
        _downloadingFiles = restoredDownloadingFiles;
        _downloadProgress = restoredDownloadProgress;
        _isLoadingContent = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingContent = false;
      });
      if (mounted) {
        _showOverlayMessage(
          'Error loading content: $e',
          backgroundColor: Colors.red,
        );
      }
    }
  }

  /// Fetch music files from API
  Future<List<CloudFile>> _fetchMusicFiles() async {
    try {
      final response = await http.get(
        Uri.parse('https://getmusicfiles-7jtctrjmbq-uc.a.run.app'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['files'] != null) {
          return (data['files'] as List)
              .map((file) => CloudFile.fromJson(file, true))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('Error fetching music files: $e');
      return [];
    }
  }

  /// Fetch movie files from API
  Future<List<CloudFile>> _fetchMovieFiles() async {
    try {
      final response = await http.get(
        Uri.parse('https://getmoviefiles-7jtctrjmbq-uc.a.run.app'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['files'] != null) {
          return (data['files'] as List)
              .map((file) => CloudFile.fromJson(file, false))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('Error fetching movie files: $e');
      return [];
    }
  }

  /// Download a file with smart method selection
  Future<void> _downloadFile(CloudFile file) async {
    // Check if already downloading (either in UI state or in DownloadService)
    if (_downloadingFiles.contains(file.id) ||
        _downloadService.activeDownloads.contains(file.id)) {
      return;
    }

    setState(() {
      _downloadingFiles.add(file.id);
      _downloadProgress[file.id] = 0.0;
    });

    try {
      final sizeMB = (file.size / (1024 * 1024)).round();
      debugPrint('Starting download for ${file.name} (${sizeMB}MB)');

      // Use the new smart download method that automatically handles large files
      final localPath = await _downloadService.downloadFileAuto(
        fileId: file.id,
        fileName: file.name,
        streamUrl: file.streamLink, // Try streaming first
        downloadUrl: file.downloadLink, // Fallback for large files
        fileSizeBytes: file.size, // Use actual size for smart selection
        onProgress: (downloaded, total) {
          if (mounted) {
            setState(() {
              _downloadProgress[file.id] = total > 0 ? downloaded / total : 0.0;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _downloadingFiles.remove(file.id);
          _downloadProgress.remove(file.id);
        });

        if (localPath != null) {
          // Verify file actually exists and has content
          final downloadedFile = File(localPath);
          if (await downloadedFile.exists()) {
            final fileSize = await downloadedFile.length();
            final method =
                _downloadService.shouldUseChunkedDownload(file.size)
                    ? 'chunked download'
                    : 'direct download';

            _showOverlayMessage(
              '${file.name} downloaded successfully (${_formatFileSize(fileSize)}) via $method',
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            );

            // Refresh the content library to show the newly downloaded file
            _refreshContentLibrary();
          } else {
            _showOverlayMessage(
              'Download completed but file not found: ${file.name}',
              backgroundColor: Colors.orange,
            );
          }
        } else {
          _showOverlayMessage(
            'Failed to download ${file.name}',
            backgroundColor: Colors.red,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloadingFiles.remove(file.id);
          _downloadProgress.remove(file.id);
        });

        // Don't show error message if download was cancelled
        final errorMessage = e.toString();
        if (!errorMessage.contains('cancelled') &&
            !errorMessage.contains('Download cancelled')) {
          _showOverlayMessage(
            'Error downloading ${file.name}: $e',
            backgroundColor: Colors.red,
          );
        }
      }
    }
  }

  /// Check if file is downloaded
  Future<bool> _isFileDownloaded(CloudFile file) async {
    return await _downloadService.isFileDownloaded(file.id, file.name);
  }

  /// Cancel an active download
  Future<void> _cancelDownload(CloudFile file) async {
    try {
      final cancelled = await _downloadService.cancelDownload(
        file.id,
        file.name,
      );

      if (mounted) {
        setState(() {
          _downloadingFiles.remove(file.id);
          _downloadProgress.remove(file.id);
        });

        if (cancelled) {
          _showOverlayMessage(
            'Download cancelled: ${file.name}',
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          );
        } else {
          _showOverlayMessage(
            'Failed to cancel download: ${file.name}',
            backgroundColor: Colors.red,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showOverlayMessage(
          'Error cancelling download: $e',
          backgroundColor: Colors.red,
        );
      }
    }
  }

  /// Refresh the content library in the main app
  void _refreshContentLibrary() {
    // Notify the content refresh service to trigger a refresh
    ContentRefreshService().refresh();
  }

  /// Show a message using overlay that appears above everything including modals
  void _showOverlayMessage(
    String message, {
    Color backgroundColor = Colors.blue,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder:
          (context) => _OverlayMessageWidget(
            message: message,
            backgroundColor: backgroundColor,
            onDismiss: () {
              overlayEntry.remove();
            },
          ),
    );

    overlay.insert(overlayEntry);

    // Auto-dismiss after duration
    Future.delayed(duration, () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }

  /// Delete a downloaded file locally
  Future<void> _deleteDownloadedFile(CloudFile file) async {
    // Show confirmation dialog using root navigator to appear above the modal
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      useRootNavigator: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Downloaded File'),
          content: Text(
            'Are you sure you want to delete "${file.name}" from your device?\n\n'
            'This will remove the local file, but you can download it again from the cloud.',
          ),
          actions: [
            TextButton(
              onPressed:
                  () => Navigator.of(context, rootNavigator: true).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed:
                  () => Navigator.of(context, rootNavigator: true).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      // Get the local file path that will be deleted (before deletion)
      final localPathToDelete = await _downloadService.getLocalFilePath(
        file.id,
        file.name,
      );

      // Check if the file being deleted is currently playing
      final currentMedia = _mediaPlayerService.currentMedia;
      bool isCurrentlyPlaying = false;

      if (currentMedia != null && localPathToDelete != null) {
        // Check if current media is playing from a local file path (not remote URL)
        final isLocalPath =
            currentMedia.url.startsWith('/') ||
            currentMedia.url.contains('SoundBarMedia') ||
            !currentMedia.url.startsWith('http');

        if (isLocalPath) {
          // Normalize paths for comparison
          try {
            final normalizedCurrentPath = p.normalize(currentMedia.url);
            final normalizedDeletePath = p.normalize(localPathToDelete);

            // Check if paths match (exact match)
            if (normalizedCurrentPath == normalizedDeletePath) {
              isCurrentlyPlaying = true;
            } else {
              // Also check by filename in case paths are formatted differently
              final currentFileName = p.basename(normalizedCurrentPath);
              final deleteFileName = p.basename(normalizedDeletePath);
              if (currentFileName == deleteFileName &&
                  currentFileName.isNotEmpty) {
                isCurrentlyPlaying = true;
              }
            }
          } catch (e) {
            // If path normalization fails, try simple string comparison
            if (currentMedia.url == localPathToDelete ||
                currentMedia.url.endsWith(p.basename(localPathToDelete))) {
              isCurrentlyPlaying = true;
            }
          }
        }
      }

      final deletedPath = await _downloadService.deleteDownloadedFile(
        file.id,
        file.name,
      );

      if (mounted) {
        if (deletedPath != null) {
          // Double-check if the file was actually playing by verifying the path after deletion
          final currentMedia = _mediaPlayerService.currentMedia;
          if (currentMedia != null) {
            // Check if current media URL matches the deleted path
            final currentPath = currentMedia.url;
            final isPlayingDeletedFile =
                currentPath == deletedPath ||
                currentPath == localPathToDelete ||
                (p.basename(currentPath) == p.basename(deletedPath) &&
                    currentPath.contains('SoundBarMedia'));

            // If the deleted file was currently playing, stop and reset the player
            if (isPlayingDeletedFile || isCurrentlyPlaying) {
              try {
                await _mediaPlayerService.stop();
                await _mediaPlayerService.clearMedia();
                debugPrint(
                  'Stopped media player because deleted file was playing: $deletedPath',
                );
              } catch (e) {
                debugPrint('Error stopping media player: $e');
              }
            }
          }

          // Refresh the UI to update download status
          setState(() {});

          // Refresh content library to remove the file from the list
          _refreshContentLibrary();

          _showOverlayMessage(
            '${file.name} deleted from device',
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          );
        } else {
          _showOverlayMessage(
            'Failed to delete ${file.name}',
            backgroundColor: Colors.red,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showOverlayMessage(
          'Error deleting file: $e',
          backgroundColor: Colors.red,
        );
      }
    }
  }

  void _verifyPin() {
    if (_pinController.text == _adminPin) {
      setState(() {
        _isPinVerified = true;
      });
      // Load content when PIN is verified
      _loadContent();
    } else {
      _showOverlayMessage(
        'Invalid PIN. Please try again.',
        backgroundColor: Colors.red,
      );
      _pinController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;
    final isMobile = screenSize.width < 600;
    final isSmallMobile = screenSize.width < 400;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(isTablet ? 40 : (isSmallMobile ? 8 : 16)),
      child: Container(
        width: double.infinity,
        height:
            screenSize.height * (isTablet ? 0.8 : (isSmallMobile ? 0.95 : 0.9)),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(isMobile ? 16 : 24),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isMobile ? 12 : 16),
                  topRight: Radius.circular(isMobile ? 12 : 16),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.admin_panel_settings,
                    color: Colors.white,
                    size: isMobile ? 24 : 28,
                  ),
                  SizedBox(width: isMobile ? 8 : 12),
                  Expanded(
                    child: Text(
                      'Admin Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isMobile ? 20 : 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close,
                      color: Colors.white,
                      size: isMobile ? 24 : 28,
                    ),
                    padding: EdgeInsets.all(isMobile ? 4 : 8),
                    constraints: BoxConstraints(
                      minWidth: isMobile ? 32 : 40,
                      minHeight: isMobile ? 32 : 40,
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child:
                  _isPinVerified ? _buildSettingsContent() : _buildPinEntry(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinEntry() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;
    final isSmallMobile = screenSize.width < 400;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 24 : 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.lock,
            size: isMobile ? 60 : 80,
            color: AppColors.primary.withOpacity(0.7),
          ),
          SizedBox(height: isMobile ? 24 : 32),
          Text(
            'Enter Admin PIN',
            style: TextStyle(
              fontSize: isMobile ? 20 : 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: isMobile ? 12 : 16),
          Text(
            'Please enter the admin PIN to access settings',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isMobile ? 14 : 16,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: isMobile ? 24 : 32),
          SizedBox(
            width:
                isSmallMobile ? screenSize.width * 0.6 : (isMobile ? 180 : 200),
            child: TextField(
              controller: _pinController,
              obscureText: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 4,
              style: TextStyle(
                fontSize: isMobile ? 20 : 24,
                fontWeight: FontWeight.bold,
                letterSpacing: isMobile ? 6 : 8,
              ),
              decoration: InputDecoration(
                counterText: '',
                border: const OutlineInputBorder(),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.primary, width: 2),
                ),
                hintText: '••••',
                hintStyle: TextStyle(letterSpacing: isMobile ? 6 : 8),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 16,
                  vertical: isMobile ? 12 : 16,
                ),
              ),
              onSubmitted: (_) => _verifyPin(),
            ),
          ),
          SizedBox(height: isMobile ? 24 : 32),
          isMobile
              ? Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _verifyPin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        'Verify',
                        style: TextStyle(fontSize: isMobile ? 16 : 18),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancel',
                        style: TextStyle(fontSize: isMobile ? 16 : 18),
                      ),
                    ),
                  ),
                ],
              )
              : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: TextStyle(fontSize: isMobile ? 16 : 18),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _verifyPin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      'Verify',
                      style: TextStyle(fontSize: isMobile ? 16 : 18),
                    ),
                  ),
                ],
              ),
        ],
      ),
    );
  }

  Widget _buildSettingsContent() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildKioskModeSection(),
          SizedBox(height: isMobile ? 24 : 32),
          // Placeholder for future settings sections
          // _buildDeviceManagementSection(),
          // SizedBox(height: isMobile ? 24 : 32),
          _buildContentLibrarySection(),
          SizedBox(height: isMobile ? 24 : 32),
          _buildSystemInformationSection(),
        ],
      ),
    );
  }

  Widget _buildKioskModeSection() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Card(
      elevation: 4,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.fullscreen,
                  color: AppColors.primary,
                  size: isMobile ? 24 : 28,
                ),
                SizedBox(width: isMobile ? 8 : 12),
                Text(
                  'Kiosk Mode',
                  style: TextStyle(
                    fontSize: isMobile ? 18 : 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 12 : 16),
            Text(
              'Kiosk mode prevents users from leaving the application and provides a locked-down experience ideal for public demonstrations.',
              style: TextStyle(
                fontSize: isMobile ? 14 : 16,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: isMobile ? 20 : 24),
            isMobile
                ? Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Status: ${_kioskService.isKioskModeEnabled ? "Enabled" : "Disabled"}',
                                style: TextStyle(
                                  fontSize: isMobile ? 14 : 16,
                                  fontWeight: FontWeight.w500,
                                  color:
                                      _kioskService.isKioskModeEnabled
                                          ? Colors.green
                                          : Colors.orange,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _kioskService.isKioskModeEnabled
                                    ? 'The app is currently in kiosk mode'
                                    : 'Kiosk mode is currently disabled',
                                style: TextStyle(
                                  fontSize: isMobile ? 12 : 14,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _kioskService.isKioskModeEnabled,
                          onChanged: (bool value) async {
                            if (value) {
                              final confirmed =
                                  await _showKioskModeConfirmation();
                              if (confirmed) {
                                final success =
                                    await _kioskService.enableKioskMode();
                                if (success) {
                                  setState(() {});
                                  _showOverlayMessage(
                                    'Kiosk mode enabled',
                                    backgroundColor: Colors.green,
                                  );
                                }
                              }
                            } else {
                              final confirmed =
                                  await _showDisableConfirmation();
                              if (confirmed) {
                                final success =
                                    await _kioskService.disableKioskMode();
                                if (success) {
                                  setState(() {});
                                  _showOverlayMessage(
                                    'Kiosk mode disabled',
                                    backgroundColor: Colors.orange,
                                  );
                                }
                              }
                            }
                          },
                          activeColor: AppColors.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    Column(
                      children: [
                        // SizedBox(
                        //   width: double.infinity,
                        //   child: OutlinedButton(
                        //     onPressed: () async {
                        //       await _kioskService.configureKioskExperience();
                        //       _showOverlayMessage(
                        //         'Kiosk experience configured',
                        //       );
                        //     },
                        //     child: Text(
                        //       'Configure Experience',
                        //       style: TextStyle(fontSize: isMobile ? 14 : 16),
                        //     ),
                        //   ),
                        // ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () async {
                              await _kioskService.emergencyExit();
                              setState(() {});
                              _showOverlayMessage(
                                'Emergency exit completed',
                                backgroundColor: Colors.red,
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              'Emergency Exit',
                              style: TextStyle(fontSize: isMobile ? 14 : 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
                : Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status: ${_kioskService.isKioskModeEnabled ? "Enabled" : "Disabled"}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color:
                                  _kioskService.isKioskModeEnabled
                                      ? Colors.green
                                      : Colors.orange,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _kioskService.isKioskModeEnabled
                                ? 'The app is currently in kiosk mode'
                                : 'Kiosk mode is currently disabled',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _kioskService.isKioskModeEnabled,
                      onChanged: (bool value) async {
                        if (value) {
                          final confirmed = await _showKioskModeConfirmation();
                          if (confirmed) {
                            final success =
                                await _kioskService.enableKioskMode();
                            if (success) {
                              setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Kiosk mode enabled'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          }
                        } else {
                          final confirmed = await _showDisableConfirmation();
                          if (confirmed) {
                            final success =
                                await _kioskService.disableKioskMode();
                            if (success) {
                              setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Kiosk mode disabled'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            }
                          }
                        }
                      },
                      activeColor: AppColors.primary,
                    ),
                  ],
                ),
            if (!isMobile) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await _kioskService.configureKioskExperience();
                        _showOverlayMessage('Kiosk experience configured');
                      },
                      child: const Text('Configure Experience'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await _kioskService.emergencyExit();
                        setState(() {});
                        _showOverlayMessage(
                          'Emergency exit completed',
                          backgroundColor: Colors.red,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Emergency Exit'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  //  Device management section
  Widget _buildDeviceManagementSection() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Card(
      elevation: 4,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            isMobile
                ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.devices,
                          color: AppColors.primary,
                          size: isMobile ? 24 : 28,
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Text(
                          "Device Management",
                          style: TextStyle(
                            fontSize: isMobile ? 18 : 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _addNewDevice,
                        icon: Icon(Icons.add, size: isMobile ? 16 : 18),
                        label: Text(
                          'Add Device',
                          style: TextStyle(fontSize: isMobile ? 14 : 16),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 12 : 16,
                            vertical: isMobile ? 8 : 8,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
                : Row(
                  children: [
                    Icon(Icons.devices, color: AppColors.primary, size: 28),
                    const SizedBox(width: 12),
                    const Text(
                      "Device Management",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: _addNewDevice,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Device'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ],
                ),
            SizedBox(height: isMobile ? 20 : 24),
            Text(
              'Manage connected audio devices and their configurations.',
              style: TextStyle(
                fontSize: isMobile ? 14 : 16,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: isMobile ? 20 : 24),
            _buildDeviceList(),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList() {
    return Column(
      children: [
        _buildDeviceItem(
          deviceName: 'Sony BRAVIA Theater Bar 9 (HT-A9000)',
          status: DeviceConnectionStatus.connected,
          isActive: true,
        ),
        const SizedBox(height: 16),
        _buildDeviceItem(
          deviceName: 'Sony HT-A9M2',
          status: DeviceConnectionStatus.available,
          isActive: false,
        ),
        const SizedBox(height: 16),
        _buildDeviceItem(
          deviceName: 'Sony BT-BAR6',
          status: DeviceConnectionStatus.available,
          isActive: false,
        ),
        const SizedBox(height: 16),
        _buildDeviceItem(
          deviceName: 'Sony HT-A7000',
          status: DeviceConnectionStatus.available,
          isActive: false,
        ),
      ],
    );
  }

  Widget _buildDeviceItem({
    required String deviceName,
    required DeviceConnectionStatus status,
    required bool isActive,
  }) {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lightGrey),
        borderRadius: BorderRadius.circular(12),
        color: AppColors.cardBackground,
      ),
      child:
          isMobile
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Status indicator
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color:
                              status == DeviceConnectionStatus.connected
                                  ? AppColors.success
                                  : AppColors.mediumGrey,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Device info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              deviceName,
                              style: TextStyle(
                                fontSize: isMobile ? 14 : 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _getStatusText(status, isActive),
                              style: TextStyle(
                                fontSize: isMobile ? 12 : 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Configure button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _configureDevice(deviceName),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 12 : 16,
                          vertical: isMobile ? 8 : 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Configure',
                        style: TextStyle(fontSize: isMobile ? 14 : 16),
                      ),
                    ),
                  ),
                ],
              )
              : Row(
                children: [
                  // Status indicator
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color:
                          status == DeviceConnectionStatus.connected
                              ? AppColors.success
                              : AppColors.mediumGrey,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Device info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deviceName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _getStatusText(status, isActive),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Configure button
                  ElevatedButton(
                    onPressed: () => _configureDevice(deviceName),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Configure'),
                  ),
                ],
              ),
    );
  }

  String _getStatusText(DeviceConnectionStatus status, bool isActive) {
    switch (status) {
      case DeviceConnectionStatus.connected:
        return isActive ? 'Connected • Active' : 'Connected';
      case DeviceConnectionStatus.available:
        return 'Available';
      case DeviceConnectionStatus.offline:
        return 'Offline';
    }
  }

  void _addNewDevice() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Add New Device'),
          content: const Text(
            'This feature will allow you to discover and add new audio devices to your system.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
                _showOverlayMessage(
                  'Device discovery started',
                  backgroundColor: AppColors.info,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Start Discovery'),
            ),
          ],
        );
      },
    );
  }

  void _configureDevice(String deviceName) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Configure $deviceName'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Device Configuration Options:'),
              const SizedBox(height: 16),
              _buildConfigOption('Audio Settings', Icons.volume_up),
              const SizedBox(height: 8),
              _buildConfigOption('Connection Settings', Icons.bluetooth),
              const SizedBox(height: 8),
              _buildConfigOption('Advanced Settings', Icons.settings),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
                _showOverlayMessage(
                  'Opening configuration for $deviceName',
                  backgroundColor: AppColors.success,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConfigOption(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  //  Content library section
  Widget _buildContentLibrarySection() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Card(
      elevation: 4,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            isMobile
                ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.library_music,
                          color: AppColors.primary,
                          size: isMobile ? 24 : 28,
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Expanded(
                          child: Text(
                            'Content Library',
                            style: TextStyle(
                              fontSize: isMobile ? 18 : 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _loadContent,
                          icon: Icon(Icons.refresh, size: isMobile ? 20 : 24),
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                )
                : Row(
                  children: [
                    Icon(
                      Icons.library_music,
                      color: AppColors.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Content Library',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _loadContent,
                      icon: const Icon(Icons.refresh, size: 24),
                      color: AppColors.primary,
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
            SizedBox(height: isMobile ? 20 : 24),
            Text(
              'Browse and download content from Google Drive.',
              style: TextStyle(
                fontSize: isMobile ? 14 : 16,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: isMobile ? 20 : 24),
            _buildFileList(),
          ],
        ),
      ),
    );
  }

  Widget _buildFileList() {
    if (_isLoadingContent) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_cloudFiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off,
                size: 48,
                color: AppColors.textSecondary.withOpacity(0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'No content available',
                style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: _loadContent, child: const Text('Refresh')),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _cloudFiles.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _buildFileItem(_cloudFiles[index]);
      },
    );
  }

  Widget _buildFileItem(CloudFile file) {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;
    final isDownloading = _downloadingFiles.contains(file.id);
    final progress = _downloadProgress[file.id] ?? 0.0;

    return FutureBuilder<bool>(
      future: _isFileDownloaded(file),
      builder: (context, snapshot) {
        final isDownloaded = snapshot.data ?? false;

        return Container(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isDownloaded
                      ? Colors.green.withOpacity(0.3)
                      : AppColors.lightGrey,
            ),
          ),
          child:
              isMobile
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // File type icon
                          Container(
                            width: isMobile ? 32 : 40,
                            height: isMobile ? 32 : 40,
                            decoration: BoxDecoration(
                              color:
                                  file.isMusic
                                      ? Colors.purple.withOpacity(0.1)
                                      : Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              file.isMusic
                                  ? Icons.music_note
                                  : Icons.video_library,
                              color: file.isMusic ? Colors.purple : Colors.blue,
                              size: isMobile ? 16 : 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          // File info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  file.name,
                                  style: TextStyle(
                                    fontSize: isMobile ? 14 : 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${file.formattedSize} • ${_formatDate(file.modifiedTime)}',
                                  style: TextStyle(
                                    fontSize: isMobile ? 12 : 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Download status badge
                          if (isDownloaded)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isMobile ? 8 : 12,
                                vertical: isMobile ? 4 : 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.green),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    size: isMobile ? 12 : 14,
                                    color: Colors.green,
                                  ),
                                  SizedBox(width: isMobile ? 4 : 6),
                                  Text(
                                    'Downloaded',
                                    style: TextStyle(
                                      fontSize: isMobile ? 10 : 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      // Download progress
                      if (isDownloading) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: progress,
                          backgroundColor: AppColors.lightGrey,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${(progress * 100).toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontSize: isMobile ? 10 : 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            // Show download method for large files
                            if (_downloadService.shouldUseChunkedDownload(
                              file.size,
                            ))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: Colors.orange.withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  'Chunked',
                                  style: TextStyle(
                                    fontSize: isMobile ? 8 : 10,
                                    color: Colors.orange.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      // Action buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (!isDownloaded && !isDownloading)
                            Tooltip(
                              message:
                                  file.size > 100 * 1024 * 1024
                                      ? 'Download using chunked method (large file)'
                                      : 'Download file',
                              child: IconButton(
                                onPressed: () => _downloadFile(file),
                                icon: Stack(
                                  children: [
                                    Icon(
                                      Icons.download,
                                      size: isMobile ? 18 : 20,
                                    ),
                                    // Add small indicator for large files
                                    if (file.size > 100 * 1024 * 1024)
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: Colors.orange,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 0.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                color:
                                    file.size > 100 * 1024 * 1024
                                        ? Colors.orange.shade700
                                        : AppColors.primary,
                                padding: EdgeInsets.all(isMobile ? 4 : 8),
                                constraints: BoxConstraints(
                                  minWidth: isMobile ? 32 : 40,
                                  minHeight: isMobile ? 32 : 40,
                                ),
                              ),
                            ),
                          if (isDownloaded && !isDownloading)
                            IconButton(
                              onPressed: () => _deleteDownloadedFile(file),
                              icon: Icon(
                                Icons.delete_outline,
                                size: isMobile ? 18 : 20,
                              ),
                              color: Colors.red,
                              padding: EdgeInsets.all(isMobile ? 4 : 8),
                              constraints: BoxConstraints(
                                minWidth: isMobile ? 32 : 40,
                                minHeight: isMobile ? 32 : 40,
                              ),
                              tooltip: 'Delete local file',
                            ),
                          if (isDownloading)
                            IconButton(
                              onPressed: () => _cancelDownload(file),
                              icon: Icon(
                                Icons.cancel,
                                size: isMobile ? 18 : 20,
                              ),
                              color: Colors.red,
                              padding: EdgeInsets.all(isMobile ? 4 : 8),
                              constraints: BoxConstraints(
                                minWidth: isMobile ? 32 : 40,
                                minHeight: isMobile ? 32 : 40,
                              ),
                              tooltip: 'Cancel download',
                            ),
                        ],
                      ),
                    ],
                  )
                  : Row(
                    children: [
                      // File type icon
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color:
                              file.isMusic
                                  ? Colors.purple.withOpacity(0.1)
                                  : Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          file.isMusic ? Icons.music_note : Icons.video_library,
                          color: file.isMusic ? Colors.purple : Colors.blue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 16),
                      // File info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              file.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${file.formattedSize} • ${_formatDate(file.modifiedTime)}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            // Download progress
                            if (isDownloading) ...[
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value: progress,
                                backgroundColor: AppColors.lightGrey,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${(progress * 100).toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  // Show download method for large files
                                  if (_downloadService.shouldUseChunkedDownload(
                                    file.size,
                                  ))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: Colors.orange.withOpacity(0.3),
                                        ),
                                      ),
                                      child: Text(
                                        'Large File - Chunked Download',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.orange.shade700,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Download status badge
                      if (isDownloaded)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.check_circle,
                                size: 14,
                                color: Colors.green,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Downloaded',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(width: 12),
                      // Action buttons
                      if (!isDownloaded && !isDownloading)
                        Tooltip(
                          message:
                              file.size > 100 * 1024 * 1024
                                  ? 'Download using chunked method (large file)'
                                  : 'Download file',
                          child: IconButton(
                            onPressed: () => _downloadFile(file),
                            icon: Stack(
                              children: [
                                const Icon(Icons.download, size: 20),
                                // Add small indicator for large files
                                if (file.size > 50 * 1024 * 1024)
                                  Positioned(
                                    right: 0,
                                    top: 0,
                                    child: Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: Colors.orange,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            color:
                                file.size > 50 * 1024 * 1024
                                    ? Colors.orange.shade700
                                    : AppColors.primary,
                          ),
                        ),
                      if (isDownloaded && !isDownloading)
                        IconButton(
                          onPressed: () => _deleteDownloadedFile(file),
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: Colors.red,
                          tooltip: 'Delete local file',
                        ),
                      if (isDownloading)
                        IconButton(
                          onPressed: () => _cancelDownload(file),
                          icon: const Icon(Icons.cancel, size: 20),
                          color: Colors.red,
                          tooltip: 'Cancel download',
                        ),
                    ],
                  ),
        );
      },
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024)
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  // Widget _buildAddNewContentSection() {
  //   final screenSize = MediaQuery.of(context).size;
  //   final isMobile = screenSize.width < 600;

  //   return Container(
  //     padding: EdgeInsets.all(isMobile ? 16 : 24),
  //     decoration: BoxDecoration(
  //       color: Colors.white,
  //       borderRadius: BorderRadius.circular(12),
  //       border: Border.all(color: AppColors.lightGrey),
  //     ),
  //     child: Column(
  //       children: [
  //         Icon(
  //           Icons.add_circle_outline,
  //           size: isMobile ? 40 : 48,
  //           color: AppColors.primary.withOpacity(0.7),
  //         ),
  //         SizedBox(height: isMobile ? 12 : 16),
  //         Text(
  //           'Add New Content',
  //           style: TextStyle(
  //             fontSize: isMobile ? 16 : 18,
  //             fontWeight: FontWeight.bold,
  //             color: AppColors.textPrimary,
  //           ),
  //         ),
  //         SizedBox(height: isMobile ? 6 : 8),
  //         Text(
  //           'Upload from local storage or sync from Google Drive',
  //           textAlign: TextAlign.center,
  //           style: TextStyle(
  //             fontSize: isMobile ? 12 : 14,
  //             color: AppColors.textSecondary,
  //           ),
  //         ),
  //         SizedBox(height: isMobile ? 20 : 24),
  //         isMobile ? Column(
  //           children: [
  //             SizedBox(
  //               width: double.infinity,
  //               child: ElevatedButton.icon(
  //                 onPressed: _uploadFile,
  //                 icon: Icon(Icons.upload, size: isMobile ? 16 : 18),
  //                 label: Text('Upload File', style: TextStyle(fontSize: isMobile ? 14 : 16)),
  //                 style: ElevatedButton.styleFrom(
  //                   backgroundColor: Colors.white,
  //                   foregroundColor: AppColors.textPrimary,
  //                   side: BorderSide(color: AppColors.lightGrey),
  //                   padding: EdgeInsets.symmetric(vertical: isMobile ? 10 : 12),
  //                 ),
  //               ),
  //             ),
  //             const SizedBox(height: 12),
  //             SizedBox(
  //               width: double.infinity,
  //               child: ElevatedButton.icon(
  //                 onPressed: _importFromDrive,
  //                 icon: Icon(Icons.cloud_upload, size: isMobile ? 16 : 18),
  //                 label: Text('From Drive', style: TextStyle(fontSize: isMobile ? 14 : 16)),
  //                 style: ElevatedButton.styleFrom(
  //                   backgroundColor: AppColors.textPrimary,
  //                   foregroundColor: Colors.white,
  //                   padding: EdgeInsets.symmetric(vertical: isMobile ? 10 : 12),
  //                 ),
  //               ),
  //             ),
  //           ],
  //         ) : Row(
  //           children: [
  //             Expanded(
  //               child: ElevatedButton.icon(
  //                 onPressed: _uploadFile,
  //                 icon: const Icon(Icons.upload, size: 18),
  //                 label: const Text('Upload File'),
  //                 style: ElevatedButton.styleFrom(
  //                   backgroundColor: Colors.white,
  //                   foregroundColor: AppColors.textPrimary,
  //                   side: BorderSide(color: AppColors.lightGrey),
  //                   padding: const EdgeInsets.symmetric(vertical: 12),
  //                 ),
  //               ),
  //             ),
  //             const SizedBox(width: 16),
  //             Expanded(
  //               child: ElevatedButton.icon(
  //                 onPressed: _importFromDrive,
  //                 icon: const Icon(Icons.cloud_upload, size: 18),
  //                 label: const Text('From Drive'),
  //                 style: ElevatedButton.styleFrom(
  //                   backgroundColor: AppColors.textPrimary,
  //                   foregroundColor: Colors.white,
  //                   padding: const EdgeInsets.symmetric(vertical: 12),
  //                 ),
  //               ),
  //             ),
  //           ],
  //         ),
  //       ],
  //     ),
  //   );
  // }

  //  System information section
  Widget _buildSystemInformationSection() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.primary, size: 28),
                const SizedBox(width: 12),
                const Text(
                  'System Information',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                // const Spacer(),
                // ElevatedButton.icon(
                //   onPressed: _refreshSystemInfo,
                //   icon: const Icon(Icons.refresh, size: 18),
                //   label: const Text('Refresh'),
                //   style: ElevatedButton.styleFrom(
                //     backgroundColor: AppColors.primary,
                //     foregroundColor: Colors.white,
                //     padding: const EdgeInsets.symmetric(
                //       horizontal: 16,
                //       vertical: 8,
                //     ),
                //   ),
                // ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Monitor system performance and device status.',
              style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            _buildSystemOverview(),
            const SizedBox(height: 24),
            _buildDeviceSpecs(),
            const SizedBox(height: 24),
            _buildNetworkInfo(),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemOverview() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'System Overview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildInfoItem('App Version', '1.2.3')),
              Expanded(child: _buildInfoItem('Platform', 'Android 14')),
              Expanded(child: _buildInfoItem('Uptime', '2d 14h 32m')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceSpecs() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.memory,
                color: AppColors.primary,
                size: isMobile ? 18 : 20,
              ),
              SizedBox(width: isMobile ? 6 : 8),
              Text(
                'Device Specifications',
                style: TextStyle(
                  fontSize: isMobile ? 14 : 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 12 : 16),
          _buildSpecItem('Device Model', 'Sony BRAVIA Kiosk Terminal'),
          _buildSpecItem('Processor', 'Snapdragon 8 Gen 2'),
          _buildSpecItem('RAM', '8 GB'),
          _buildSpecItem('Storage', '256 GB (Available: 180 GB)'),
          _buildSpecItem('Display', '10.1" 1920x1200'),
          _buildSpecItem('Audio Output', '7.1.2 Channel System'),
        ],
      ),
    );
  }

  Widget _buildNetworkInfo() {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isMobile
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.wifi,
                        color: AppColors.primary,
                        size: isMobile ? 18 : 20,
                      ),
                      SizedBox(width: isMobile ? 6 : 8),
                      Text(
                        'Network Status',
                        style: TextStyle(
                          fontSize: isMobile ? 14 : 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 6 : 8,
                      vertical: isMobile ? 3 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: isMobile ? 6 : 8,
                          height: isMobile ? 6 : 8,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        SizedBox(width: isMobile ? 3 : 4),
                        Text(
                          'Connected',
                          style: TextStyle(
                            fontSize: isMobile ? 10 : 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
              : Row(
                children: [
                  Icon(Icons.wifi, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Network Status',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Connected',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          SizedBox(height: isMobile ? 12 : 16),
          _buildSpecItem('Wi-Fi Network', 'Sony_Showroom_WiFi'),
          _buildSpecItem('Signal Strength', 'Excellent (-45 dBm)'),
          _buildSpecItem('IP Address', '192.168.1.105'),
          _buildSpecItem('MAC Address', '00:1B:44:11:3A:B7'),
          _buildSpecItem('Bluetooth', 'Enabled (5.2)'),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isMobile ? 10 : 12,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: isMobile ? 12 : 14,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSpecItem(String label, String value) {
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isMobile ? 6 : 8),
      child:
          isMobile
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 14,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              )
              : Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 14,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
    );
  }

  void _refreshSystemInfo() {
    _showOverlayMessage(
      'Refreshing system information...',
      backgroundColor: AppColors.info,
    );
    // In a real app, this would trigger a system info refresh
    setState(() {});
  }

  Widget _buildPlaceholderSection(String title) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Settings for $title will be available in future updates.',
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showKioskModeConfirmation() async {
    return await showDialog<bool>(
          context: context,
          useRootNavigator: true,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Enable Kiosk Mode'),
              content: const Text(
                'This will enable kiosk mode, preventing users from leaving the app. '
                'You can disable it later using the admin settings.',
              ),
              actions: [
                TextButton(
                  onPressed:
                      () =>
                          Navigator.of(context, rootNavigator: true).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed:
                      () =>
                          Navigator.of(context, rootNavigator: true).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Enable'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<bool> _showDisableConfirmation() async {
    return await showDialog<bool>(
          context: context,
          useRootNavigator: true,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Disable Kiosk Mode'),
              content: const Text(
                'This will disable kiosk mode, allowing users to leave the app.',
              ),
              actions: [
                TextButton(
                  onPressed:
                      () =>
                          Navigator.of(context, rootNavigator: true).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed:
                      () =>
                          Navigator.of(context, rootNavigator: true).pop(true),
                  child: const Text('Disable'),
                ),
              ],
            );
          },
        ) ??
        false;
  }
}

/// Custom overlay widget for showing messages above modals
class _OverlayMessageWidget extends StatefulWidget {
  final String message;
  final Color backgroundColor;
  final VoidCallback onDismiss;

  const _OverlayMessageWidget({
    required this.message,
    required this.backgroundColor,
    required this.onDismiss,
  });

  @override
  State<_OverlayMessageWidget> createState() => _OverlayMessageWidgetState();
}

class _OverlayMessageWidgetState extends State<_OverlayMessageWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () {
                      _controller.reverse().then((_) => widget.onDismiss());
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

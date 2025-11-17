import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/media_model.dart';
import '../../domain/entities/media_entity.dart';

/// Scans a specific local folder for audio/video files and returns MediaModel list.
class LocalMediaDataSource {
  /// Default folder to scan on Android external storage
  static const String defaultAndroidFolder =
      '/storage/emulated/0/SoundBarMedia';

  /// Supported file extensions by type
  static const List<String> _audioExt = [
    '.mp3',
    '.m4a',
    '.aac',
    '.wav',
    '.flac',
    '.ogg',
  ];
  static const List<String> _videoExt = [
    '.mp4',
    '.mkv',
    '.webm',
    '.mov',
    '.avi',
  ];

  /// Ensure we have the right permissions for reading local media.
  Future<bool> ensurePermissions() async {
    if (kIsWeb) return true;
    if (!Platform.isAndroid && !Platform.isIOS && !Platform.isWindows)
      return true;

    final List<Permission> toRequest = [];

    if (Platform.isAndroid) {
      // Request only media permissions; storage is not required for app-specific external dir
      toRequest.addAll([Permission.audio, Permission.videos]);
      debugPrint('[LocalMedia] Requesting Android permissions: audio, videos');
    } else if (Platform.isIOS) {
      // iOS sandboxed; assets or app directories don't need special perms
    } else if (Platform.isWindows) {
      // Windows usually fine
    }

    final results = await toRequest.request();
    results.forEach((perm, status) {
      debugPrint('[LocalMedia] Permission $perm => $status');
    });
    final granted = results.values.every((s) => s.isGranted || s.isLimited);
    if (!granted) {
      debugPrint('[LocalMedia] Not all required permissions granted.');
    }
    return granted;
  }

  /// Get default folder path based on platform.
  Future<String> getDefaultFolderPath() async {
    if (Platform.isAndroid) {
      // Use app-specific external storage to avoid SAF friction
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        return p.join(ext.path, 'SoundBarMedia');
      }
      // Fallback if ext is null
      return defaultAndroidFolder;
    }
    // On desktop/dev, use app documents for predictability
    final dir = await getApplicationDocumentsDirectory();
    print('[DEBUG] Application documents folder path: ${dir.path}');

    return p.join(dir.path, 'SoundBarMedia');
  }

  /// Public API: scan default folder
  Future<List<MediaModel>> getAllMediaFromDefault() async {
    final ok = await ensurePermissions();
    if (!ok) {
      // Return empty list so UI can show an empty/permission hint state
      return [];
    }
    final folder = await getDefaultFolderPath();
    debugPrint('[LocalMedia] Scanning default folder: $folder');
    return getAllMediaFromFolder(folder);
  }

  /// Scan a folder and return media
  Future<List<MediaModel>> getAllMediaFromFolder(String folderPath) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) {
      try {
        await dir.create(recursive: true);
        debugPrint('[LocalMedia] Created missing folder at $folderPath');
      } catch (_) {
        // If cannot create, return empty to avoid throwing
        debugPrint('[LocalMedia] Failed to create folder at $folderPath');
        return [];
      }
    }

    int scannedFiles = 0;
    final List<MediaModel> media = [];
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        scannedFiles++;
        final ext = p.extension(entity.path).toLowerCase();
        MediaType? type;
        if (_audioExt.contains(ext)) {
          type = MediaType.music;
        } else if (_videoExt.contains(ext)) {
          type = MediaType.movie;
        }
        if (type != null) {
          final name = p.basenameWithoutExtension(entity.path);
          final fileSizeBytes = await entity.length();
          final estimatedDuration = _estimateDuration(fileSizeBytes, type);
          media.add(
            MediaModel(
              id: entity.path.hashCode.toString(),
              title: _titleFromFilename(name),
              description: 'Local file • ${p.basename(entity.path)}',
              duration: estimatedDuration,
              type: type,
              url: entity.path, // plain file path
            ),
          );
        }
      }
    }

    debugPrint(
      '[LocalMedia] Scan complete. Scanned files: $scannedFiles, found media: ${media.length}',
    );

    // Optional: sort by name
    media.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return media;
  }

  String _titleFromFilename(String name) {
    String title = name.replaceAll('_', ' ').replaceAll('-', ' ');
    return title
        .split(' ')
        .map((w) {
          if (w.isEmpty) return w;
          return w[0].toUpperCase() + w.substring(1).toLowerCase();
        })
        .join(' ')
        .trim();
  }

  Duration _estimateDuration(int sizeBytes, MediaType type) {
    if (type == MediaType.music || type == MediaType.dialogue) {
      // Rough estimate: 1MB ≈ 1 minute for compressed audio
      final minutes = (sizeBytes / (1024 * 1024)).round();
      return Duration(minutes: minutes.clamp(1, 60));
    } else {
      // Video rough estimate: 1MB ≈ 8 seconds
      final seconds = (sizeBytes / (1024 * 1024) * 8).round();
      return Duration(seconds: seconds.clamp(30, 7200)); // 30s..2h
    }
  }
}

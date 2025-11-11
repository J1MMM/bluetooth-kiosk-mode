import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Service to handle downloading and tracking downloaded files
class DownloadService {
  static DownloadService? _instance;
  static DownloadService get instance => _instance ??= DownloadService._();
  
  DownloadService._();

  /// Get the downloads directory
  /// For Android: /storage/emulated/0/Android/data/com.example.soudbar_kiosk_app/files/SoundBarMedia
  Future<Directory> getDownloadsDirectory() async {
    if (kIsWeb) {
      throw UnsupportedError('Downloads not supported on web');
    }
    
    Directory downloadsDir;
    
    if (Platform.isAndroid) {
      // Use external storage directory for Android
      final extDir = await getExternalStorageDirectory();
      if (extDir != null) {
        // extDir should be: /storage/emulated/0/Android/data/com.example.soudbar_kiosk_app/files
        downloadsDir = Directory(p.join(extDir.path, 'SoundBarMedia'));
      } else {
        // Fallback to the exact path specified
        downloadsDir = Directory('/storage/emulated/0/Android/data/com.example.soudbar_kiosk_app/files/SoundBarMedia');
      }
    } else {
      // For other platforms, use application documents directory
      final appDir = await getApplicationDocumentsDirectory();
      downloadsDir = Directory(p.join(appDir.path, 'SoundBarMedia'));
    }
    
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
      debugPrint('Created downloads directory: ${downloadsDir.path}');
    }
    
    return downloadsDir;
  }

  /// Get the local file path for a downloaded file by its ID
  /// Uses mapping file to find files by ID
  Future<String?> getLocalFilePath(String fileId, String fileName) async {
    try {
      final downloadsDir = await getDownloadsDirectory();
      final sanitizedFileName = _sanitizeFileName(fileName);
      
      // First try direct filename lookup
      final directPath = p.join(downloadsDir.path, sanitizedFileName);
      final directFile = File(directPath);
      if (await directFile.exists()) {
        return directFile.path;
      }
      
      // Try to find via mapping file
      final mappingFile = File(p.join(downloadsDir.path, '.file_mappings.json'));
      if (await mappingFile.exists()) {
        try {
          final content = await mappingFile.readAsString();
          final Map<String, dynamic> mappings = json.decode(content);
          final mappedFileName = mappings[fileId] as String?;
          if (mappedFileName != null) {
            final mappedPath = p.join(downloadsDir.path, mappedFileName);
            final mappedFile = File(mappedPath);
            if (await mappedFile.exists()) {
              return mappedFile.path;
            }
          }
        } catch (e) {
          debugPrint('Error reading file mapping: $e');
        }
      }
      
      // Fallback: search directory for files matching the filename
      try {
        await for (final entity in downloadsDir.list()) {
          if (entity is File) {
            final entityName = p.basename(entity.path);
            // Skip mapping file
            if (entityName == '.file_mappings.json') continue;
            // Check if filename matches (case-insensitive)
            if (entityName.toLowerCase() == sanitizedFileName.toLowerCase()) {
              return entity.path;
            }
          }
        }
      } catch (e) {
        debugPrint('Error searching for file: $e');
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting local file path: $e');
      return null;
    }
  }
  
  /// Save file mapping (fileId -> filename) for lookup
  Future<void> _saveFileMapping(String fileId, String fileName, File mappingFile) async {
    try {
      Map<String, dynamic> mappings = {};
      if (await mappingFile.exists()) {
        try {
          final content = await mappingFile.readAsString();
          mappings = json.decode(content) as Map<String, dynamic>;
        } catch (e) {
          debugPrint('Error reading existing mappings: $e');
        }
      }
      mappings[fileId] = fileName;
      await mappingFile.writeAsString(json.encode(mappings));
    } catch (e) {
      debugPrint('Error saving file mapping: $e');
    }
  }

  /// Sanitize filename for filesystem compatibility
  String _sanitizeFileName(String fileName) {
    // Remove or replace characters that are problematic in filenames
    String sanitized = fileName
        .replaceAll(RegExp(r'[<>:"|?*]'), '_') // Replace invalid chars
        .replaceAll(RegExp(r'[/\\]'), '_') // Replace path separators
        .trim();
    
    // Ensure filename is not empty
    if (sanitized.isEmpty) {
      sanitized = 'file_${DateTime.now().millisecondsSinceEpoch}';
    }
    
    return sanitized;
  }

  /// Check if a file is downloaded locally
  Future<bool> isFileDownloaded(String fileId, String fileName) async {
    final localPath = await getLocalFilePath(fileId, fileName);
    return localPath != null;
  }

  /// Download a file from URL
  /// Stores file with original filename for user-friendly access
  /// Also maintains a mapping file for ID-based lookup
  Future<String?> downloadFile({
    required String fileId,
    required String fileName,
    required String downloadUrl,
    Function(int downloaded, int total)? onProgress,
  }) async {
    try {
      final downloadsDir = await getDownloadsDirectory();
      // Store with original filename (sanitized) for user-friendly access
      final sanitizedFileName = _sanitizeFileName(fileName);
      final filePath = p.join(downloadsDir.path, sanitizedFileName);
      final file = File(filePath);
      
      // Create a mapping file to track fileId -> filename for lookup
      final mappingFile = File(p.join(downloadsDir.path, '.file_mappings.json'));

      // Check if already downloaded
      if (await file.exists()) {
        debugPrint('File already downloaded: $filePath');
        return file.path;
      }

      // Download the file with redirect handling
      final client = http.Client();
      try {
        var currentUrl = downloadUrl;
        var response = await client.send(http.Request('GET', Uri.parse(currentUrl)));
        
        // Handle redirects (Google Drive often redirects)
        int redirectCount = 0;
        while (response.statusCode >= 300 && response.statusCode < 400 && redirectCount < 5) {
          final location = response.headers['location'];
          if (location != null) {
            currentUrl = location;
            debugPrint('Following redirect to: $currentUrl');
            response = await client.send(http.Request('GET', Uri.parse(currentUrl)));
            redirectCount++;
          } else {
            break;
          }
        }

        if (response.statusCode >= 400) {
          throw HttpException(
            'Failed to download file: HTTP ${response.statusCode}',
            uri: Uri.parse(currentUrl),
          );
        }

        // Check content-type to ensure we're downloading a media file, not HTML
        final contentType = response.headers['content-type'] ?? '';
        if (contentType.contains('text/html')) {
          throw Exception('Download returned HTML instead of media file. This usually means the link requires authentication.');
        }

        final totalBytes = response.contentLength ?? 0;
        int downloadedBytes = 0;

        final sink = file.openWrite();
        await for (final chunk in response.stream) {
          sink.add(chunk);
          downloadedBytes += chunk.length;
          
          if (onProgress != null && totalBytes > 0) {
            onProgress(downloadedBytes, totalBytes);
          }
        }
        
        await sink.flush();
        await sink.close();

        // Verify download was successful by checking file exists and has content
        if (!await file.exists()) {
          throw Exception('Downloaded file does not exist');
        }
        
        final fileSize = await file.length();
        if (fileSize == 0) {
          await file.delete(); // Clean up empty file
          throw Exception('Downloaded file is empty');
        }
        
        // Verify it's not an HTML file (common when download links fail)
        if (fileSize < 10240) { // Less than 10KB is suspicious for a video
          final firstBytes = await file.openRead(0, fileSize.clamp(0, 1024)).first;
          final contentStart = String.fromCharCodes(firstBytes).toLowerCase();
          if (contentStart.contains('<!doctype') || contentStart.contains('<html')) {
            await file.delete();
            throw Exception('Downloaded file appears to be HTML, not a media file. The download link may require authentication.');
          }
        }
        
        // Verify file size matches expected size (if available)
        if (totalBytes > 0 && fileSize != totalBytes) {
          debugPrint('Warning: File size mismatch. Expected: $totalBytes, Got: $fileSize');
          // Don't fail, but log warning - sometimes content-length might be inaccurate
        }
        
        // Save file mapping for ID-based lookup
        await _saveFileMapping(fileId, sanitizedFileName, mappingFile);
        
        debugPrint('File downloaded successfully: $filePath (${fileSize} bytes)');
        return file.path;
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('Error downloading file: $e');
      return null;
    }
  }

  /// Delete a downloaded file
  Future<bool> deleteDownloadedFile(String fileId, String fileName) async {
    try {
      final localPath = await getLocalFilePath(fileId, fileName);
      if (localPath != null) {
        final file = File(localPath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('File deleted: $localPath');
          
          // Remove from mapping file
          await _removeFileMapping(fileId);
          
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('Error deleting file: $e');
      return false;
    }
  }
  
  /// Remove file mapping from the mapping file
  Future<void> _removeFileMapping(String fileId) async {
    try {
      final downloadsDir = await getDownloadsDirectory();
      final mappingFile = File(p.join(downloadsDir.path, '.file_mappings.json'));
      
      if (await mappingFile.exists()) {
        try {
          final content = await mappingFile.readAsString();
          final Map<String, dynamic> mappings = json.decode(content) as Map<String, dynamic>;
          mappings.remove(fileId);
          await mappingFile.writeAsString(json.encode(mappings));
          debugPrint('Removed file mapping for: $fileId');
        } catch (e) {
          debugPrint('Error updating file mapping: $e');
        }
      }
    } catch (e) {
      debugPrint('Error removing file mapping: $e');
    }
  }

  /// Get all downloaded files
  Future<List<File>> getAllDownloadedFiles() async {
    try {
      final downloadsDir = await getDownloadsDirectory();
      final files = <File>[];
      
      await for (final entity in downloadsDir.list()) {
        if (entity is File) {
          files.add(entity);
        }
      }
      
      return files;
    } catch (e) {
      debugPrint('Error getting downloaded files: $e');
      return [];
    }
  }
}


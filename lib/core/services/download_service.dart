import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:soundbar_kiosk_app/core/services/content_refresh_service.dart';
import 'package:soundbar_kiosk_app/core/services/media_player_service.dart';

/// Service to handle downloading and tracking downloaded files
class DownloadService {
  static DownloadService? _instance;
  static DownloadService get instance => _instance ??= DownloadService._();

  DownloadService._();

  /// Track active downloads by fileId to prevent playback of incomplete files
  final Set<String> _activeDownloads = {};

  /// Track download clients by fileId for cancellation
  final Map<String, http.Client> _downloadClients = {};

  /// Get set of actively downloading file IDs (read-only)
  Set<String> get activeDownloads => Set.unmodifiable(_activeDownloads);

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
        downloadsDir = Directory(
          '/storage/emulated/0/Android/data/com.example.soudbar_kiosk_app/files/SoundBarMedia',
        );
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
  /// Returns null if file is currently being downloaded
  Future<String?> getLocalFilePath(String fileId, String fileName) async {
    try {
      // Don't return path if file is currently being downloaded
      if (_activeDownloads.contains(fileId)) {
        debugPrint('File is currently being downloaded: $fileId');
        return null;
      }

      final downloadsDir = await getDownloadsDirectory();
      final sanitizedFileName = _sanitizeFileName(fileName);

      // First try direct filename lookup
      final directPath = p.join(downloadsDir.path, sanitizedFileName);
      final directFile = File(directPath);
      if (await directFile.exists()) {
        // Verify file is not empty (might be incomplete)
        final fileSize = await directFile.length();
        if (fileSize < 1024) {
          debugPrint(
            'File exists but appears incomplete: $directPath (${fileSize} bytes)',
          );
          return null;
        }
        return directFile.path;
      }

      // Try to find via mapping file
      final mappingFile = File(
        p.join(downloadsDir.path, '.file_mappings.json'),
      );
      if (await mappingFile.exists()) {
        try {
          final content = await mappingFile.readAsString();
          final Map<String, dynamic> mappings = json.decode(content);
          final mappedFileName = mappings[fileId] as String?;
          if (mappedFileName != null) {
            final mappedPath = p.join(downloadsDir.path, mappedFileName);
            final mappedFile = File(mappedPath);
            if (await mappedFile.exists()) {
              // Verify file is not empty (might be incomplete)
              final fileSize = await mappedFile.length();
              if (fileSize < 1024) {
                debugPrint(
                  'Mapped file exists but appears incomplete: $mappedPath (${fileSize} bytes)',
                );
                return null;
              }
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
              // Verify file is not empty (might be incomplete)
              final fileSize = await entity.length();
              if (fileSize < 1024) {
                debugPrint(
                  'Found file but appears incomplete: ${entity.path} (${fileSize} bytes)',
                );
                return null;
              }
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
  Future<void> _saveFileMapping(
    String fileId,
    String fileName,
    File mappingFile,
  ) async {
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
    String sanitized =
        fileName
            .replaceAll(RegExp(r'[<>:"|?*]'), '_') // Replace invalid chars
            .replaceAll(RegExp(r'[/\\]'), '_') // Replace path separators
            .trim();

    // Ensure filename is not empty
    if (sanitized.isEmpty) {
      sanitized = 'file_${DateTime.now().millisecondsSinceEpoch}';
    }

    return sanitized;
  }

  /// Get file information from download URL (for large file chunked downloads)
  Future<Map<String, dynamic>?> _getFileInfo(String downloadUrl) async {
    try {
      final client = http.Client();
      try {
        // Make a HEAD request to get file info without downloading content
        final response = await client.head(Uri.parse(downloadUrl));

        if (response.statusCode == 200) {
          final contentLength = response.headers['content-length'];
          final contentType = response.headers['content-type'];

          if (contentLength != null) {
            final size = int.tryParse(contentLength);
            if (size != null) {
              return {
                'size': size,
                'contentType': contentType ?? 'application/octet-stream',
              };
            }
          }
        }

        // If HEAD request fails or doesn't provide info, try a range request
        final rangeRequest = http.Request('GET', Uri.parse(downloadUrl));
        rangeRequest.headers['Range'] = 'bytes=0-0';

        final rangeResponse = await client.send(rangeRequest);

        if (rangeResponse.statusCode == 206) {
          final contentRange = rangeResponse.headers['content-range'];
          if (contentRange != null) {
            // Parse content-range header: "bytes 0-0/817061890"
            final match = RegExp(
              r'bytes \d+-\d+/(\d+)',
            ).firstMatch(contentRange);
            if (match != null) {
              final totalSize = int.tryParse(match.group(1)!);
              if (totalSize != null) {
                return {
                  'size': totalSize,
                  'contentType':
                      rangeResponse.headers['content-type'] ??
                      'application/octet-stream',
                };
              }
            }
          }
        }

        // Last resort: try to parse error response from download API
        if (rangeResponse.statusCode >= 400) {
          try {
            final errorBody = await rangeResponse.stream.bytesToString();
            final errorData = json.decode(errorBody);

            if (errorData['fileInfo'] != null &&
                errorData['fileInfo']['size'] != null) {
              return {
                'size': errorData['fileInfo']['size'] as int,
                'contentType':
                    errorData['fileInfo']['mimeType'] ??
                    'application/octet-stream',
              };
            }
          } catch (e) {
            debugPrint('Error parsing download API error response: $e');
          }
        }
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('Error getting file info: $e');
    }

    return null;
  }

  /// Smart download method that automatically handles both regular and large files
  /// Tries regular download first, falls back to chunked download for large files
  Future<String?> smartDownloadFile({
    required String fileId,
    required String fileName,
    required String streamUrl,
    required String downloadUrl,
    Function(int downloaded, int total)? onProgress,
  }) async {
    debugPrint('Starting smart download for file: $fileName');
    debugPrint('Stream URL: $streamUrl');
    debugPrint('Download URL: $downloadUrl');

    try {
      // First, try the regular download method (from streamUrl)
      debugPrint('Attempting regular download from stream URL...');
      final regularResult = await downloadFile(
        fileId: fileId,
        fileName: fileName,
        downloadUrl: streamUrl,
        onProgress: onProgress,
      );

      if (regularResult != null) {
        debugPrint('Regular download successful: $regularResult');
        return regularResult;
      }
    } catch (e) {
      debugPrint('Regular download failed: $e');

      // Check if the error indicates large file requiring range requests
      final errorMessage = e.toString().toLowerCase();
      if (errorMessage.contains('large file') ||
          errorMessage.contains('range request') ||
          errorMessage.contains('500') ||
          errorMessage.contains('server error')) {
        debugPrint('Error suggests large file, attempting chunked download...');

        try {
          // Try chunked download from downloadUrl
          final chunkedResult = await downloadLargeFile(
            fileId: fileId,
            fileName: fileName,
            downloadUrl: downloadUrl,
            onProgress: onProgress,
          );

          if (chunkedResult != null) {
            debugPrint('Chunked download successful: $chunkedResult');
            return chunkedResult;
          }
        } catch (chunkedError) {
          debugPrint('Chunked download also failed: $chunkedError');
          throw Exception(
            'Both regular and chunked download failed. Regular: $e, Chunked: $chunkedError',
          );
        }
      } else {
        // Re-throw original error if it doesn't seem to be a large file issue
        rethrow;
      }
    }

    // If we get here, both methods failed
    debugPrint('Smart download failed: all methods exhausted');
    return null;
  }

  /// Determine if a file should use chunked download based on size
  /// Large files (>100MB) should use chunked download
  bool shouldUseChunkedDownload(int? fileSizeBytes) {
    if (fileSizeBytes == null) return false;

    const int largeFileThreshold = 50 * 1024 * 1024; // 100MB

    return fileSizeBytes > largeFileThreshold;
  }

  /// Download file with automatic method selection based on file size
  /// Uses file size information to choose between regular and chunked download
  Future<String?> downloadFileAuto({
    required String fileId,
    required String fileName,
    required String streamUrl,
    required String downloadUrl,
    int? fileSizeBytes,
    Function(int downloaded, int total)? onProgress,
  }) async {
    debugPrint('Auto download for file: $fileName');

    if (fileSizeBytes != null) {
      final sizeMB = (fileSizeBytes / (1024 * 1024)).round();
      debugPrint('File size: ${sizeMB}MB (${fileSizeBytes} bytes)');

      if (shouldUseChunkedDownload(fileSizeBytes)) {
        debugPrint('Large file detected, using chunked download method');
        return await downloadLargeFile(
          fileId: fileId,
          fileName: fileName,
          downloadUrl: downloadUrl,
          onProgress: onProgress,
        );
      } else {
        debugPrint('Regular file size, using standard download method');
        return await downloadFile(
          fileId: fileId,
          fileName: fileName,
          downloadUrl: streamUrl,
          onProgress: onProgress,
        );
      }
    } else {
      debugPrint('File size unknown, using smart download with fallback');
      return await smartDownloadFile(
        fileId: fileId,
        fileName: fileName,
        streamUrl: streamUrl,
        downloadUrl: downloadUrl,
        onProgress: onProgress,
      );
    }
  }

  /// Check if a file is downloaded locally and complete
  /// Returns false if file is currently being downloaded
  Future<bool> isFileDownloaded(String fileId, String fileName) async {
    // Don't consider file downloaded if it's currently being downloaded
    if (_activeDownloads.contains(fileId)) {
      return false;
    }

    final localPath = await getLocalFilePath(fileId, fileName);
    if (localPath == null) {
      return false;
    }

    // Verify file exists and is not empty
    final file = File(localPath);
    if (!await file.exists()) {
      return false;
    }

    final fileSize = await file.length();
    // Consider file incomplete if it's suspiciously small (less than 1KB)
    // Real media files should be much larger
    if (fileSize < 1024) {
      return false;
    }

    return true;
  }

  /// Download a large file from downloadLink using range requests
  /// Supports chunked downloading for large files that require range headers
  Future<String?> downloadLargeFile({
    required String fileId,
    required String fileName,
    required String downloadUrl,
    Function(int downloaded, int total)? onProgress,
    int chunkSize = (20 * 1024 * 1024), // 10MB default chunk size
  }) async {
    // Mark download as active
    _activeDownloads.add(fileId);

    try {
      final downloadsDir = await getDownloadsDirectory();
      final sanitizedFileName = _sanitizeFileName(fileName);
      final filePath = p.join(downloadsDir.path, sanitizedFileName);
      final file = File(filePath);

      // Create a mapping file to track fileId -> filename for lookup
      final mappingFile = File(
        p.join(downloadsDir.path, '.file_mappings.json'),
      );

      // Check if already downloaded and complete
      if (await file.exists()) {
        final fileSize = await file.length();
        if (fileSize > 100 * 1024) {
          // Check if this file is in the mapping - if so, it was completed before
          if (await mappingFile.exists()) {
            try {
              final content = await mappingFile.readAsString();
              final Map<String, dynamic> mappings = json.decode(content);
              if (mappings.containsKey(fileId)) {
                debugPrint('Large file already downloaded: $filePath');
                _activeDownloads.remove(fileId);
                return file.path;
              }
            } catch (e) {
              debugPrint('Error reading file mapping: $e');
            }
          }
        }

        // File exists but either incomplete or not in mapping - delete and re-download
        debugPrint(
          'Existing large file might be incomplete, re-downloading: $filePath',
        );
        try {
          await file.delete();
        } catch (e) {
          debugPrint('Error deleting incomplete large file: $e');
        }
      }

      // First, get file info to determine total size and chunk count
      final fileInfo = await _getFileInfo(downloadUrl);
      if (fileInfo == null) {
        throw Exception(
          'Could not retrieve file information for chunked download',
        );
      }

      final totalSize = fileInfo['size'] as int;
      final totalChunks = (totalSize / chunkSize).ceil();

      debugPrint('Starting chunked download for large file:');
      debugPrint('  - File: $fileName');
      debugPrint(
        '  - Total size: ${(totalSize / (1024 * 1024)).toStringAsFixed(2)} MB',
      );
      debugPrint(
        '  - Chunk size: ${(chunkSize / (1024 * 1024)).toStringAsFixed(2)} MB',
      );
      debugPrint('  - Total chunks: $totalChunks');

      // Create HTTP client for the download
      final client = http.Client();
      _downloadClients[fileId] = client;

      try {
        // Open file for writing
        final sink = file.openWrite();
        int downloadedBytes = 0;

        try {
          // Download file in chunks
          for (int chunkIndex = 0; chunkIndex < totalChunks; chunkIndex++) {
            // Check if download was cancelled
            if (!_activeDownloads.contains(fileId)) {
              debugPrint(
                'Large file download cancelled during chunk $chunkIndex: $fileId',
              );
              await sink.flush();
              await sink.close();
              throw Exception('Download cancelled');
            }

            final startByte = chunkIndex * chunkSize;
            final endByte = ((chunkIndex + 1) * chunkSize - 1).clamp(
              0,
              totalSize - 1,
            );

            debugPrint(
              'Downloading chunk ${chunkIndex + 1}/$totalChunks (bytes $startByte-$endByte)',
            );

            // Create range request for this chunk
            final request = http.Request('GET', Uri.parse(downloadUrl));
            request.headers['Range'] = 'bytes=$startByte-$endByte';
            request.headers['Accept'] = '*/*';
            request.headers['User-Agent'] = 'Flutter Large File Downloader';

            final response = await client.send(request);

            if (response.statusCode != 206 && response.statusCode != 200) {
              throw HttpException(
                'Failed to download chunk ${chunkIndex + 1}: HTTP ${response.statusCode}',
                uri: Uri.parse(downloadUrl),
              );
            }

            // Write chunk data to file
            await for (final chunk in response.stream) {
              if (!_activeDownloads.contains(fileId)) {
                debugPrint(
                  'Large file download cancelled during chunk write: $fileId',
                );
                await sink.flush();
                await sink.close();
                throw Exception('Download cancelled');
              }

              sink.add(chunk);
              downloadedBytes += chunk.length;

              // Report progress
              if (onProgress != null) {
                onProgress(downloadedBytes, totalSize);
              }
            }

            // Small delay between chunks to prevent overwhelming the server
            if (chunkIndex < totalChunks - 1) {
              await Future.delayed(const Duration(milliseconds: 100));
            }
          }

          await sink.flush();
          await sink.close();
        } catch (e) {
          // If error occurs, close sink and rethrow
          try {
            await sink.flush();
            await sink.close();
          } catch (_) {
            // Ignore errors when closing sink
          }
          rethrow;
        }

        // Verify download was successful
        if (!await file.exists()) {
          throw Exception('Downloaded large file does not exist');
        }

        final finalFileSize = await file.length();
        if (finalFileSize == 0) {
          await file.delete();
          throw Exception('Downloaded large file is empty');
        }

        // Verify file size matches expected size
        if (finalFileSize != totalSize) {
          final sizeDiff = (finalFileSize - totalSize).abs();
          final sizeDiffPercent = (sizeDiff / totalSize) * 100;
          if (sizeDiffPercent > 1) {
            // Allow 1% tolerance for large files
            debugPrint(
              'Large file size mismatch. Expected: $totalSize, Got: $finalFileSize',
            );
            await file.delete();
            _activeDownloads.remove(fileId);
            throw Exception(
              'Downloaded large file size mismatch. Expected $totalSize bytes but got $finalFileSize bytes.',
            );
          }
        }

        // Save file mapping after successful download
        await _saveFileMapping(fileId, sanitizedFileName, mappingFile);

        debugPrint(
          'Large file downloaded successfully: $filePath (${finalFileSize} bytes)',
        );

        // Remove from active downloads
        _activeDownloads.remove(fileId);

        // Notify content refresh service
        try {
          ContentRefreshService().refresh();
          debugPrint(
            'ContentRefreshService: Refresh triggered after large file download completion',
          );
        } catch (e) {
          debugPrint('Error triggering content refresh: $e');
        }

        return file.path;
      } finally {
        client.close();
        _downloadClients.remove(fileId);
      }
    } catch (e) {
      debugPrint('Error downloading large file: $e');
      // Remove from active downloads on error
      _activeDownloads.remove(fileId);
      _downloadClients.remove(fileId);

      // Clean up partial file if it exists
      try {
        final downloadsDir = await getDownloadsDirectory();
        final sanitizedFileName = _sanitizeFileName(fileName);
        final filePath = p.join(downloadsDir.path, sanitizedFileName);
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('Cleaned up partial large file download: $filePath');
        }
      } catch (cleanupError) {
        debugPrint('Error cleaning up partial large file: $cleanupError');
      }

      return null;
    }
  }

  /// Download a file from URL (original function for regular files)
  /// Stores file with original filename for user-friendly access
  /// Also maintains a mapping file for ID-based lookup
  Future<String?> downloadFile({
    required String fileId,
    required String fileName,
    required String downloadUrl,
    Function(int downloaded, int total)? onProgress,
  }) async {
    // Mark download as active
    _activeDownloads.add(fileId);

    try {
      final downloadsDir = await getDownloadsDirectory();
      // Store with original filename (sanitized) for user-friendly access
      final sanitizedFileName = _sanitizeFileName(fileName);
      final filePath = p.join(downloadsDir.path, sanitizedFileName);
      final file = File(filePath);

      // Create a mapping file to track fileId -> filename for lookup
      final mappingFile = File(
        p.join(downloadsDir.path, '.file_mappings.json'),
      );

      // Check if already downloaded and complete
      // Note: We check _activeDownloads AFTER adding fileId, so we need to check if
      // the file exists and is complete (has reasonable size for media file)
      if (await file.exists()) {
        final fileSize = await file.length();
        // Only consider it downloaded if it has substantial content (at least 100KB for media)
        // This ensures we don't try to play incomplete downloads
        if (fileSize > 100 * 1024) {
          // Check if this file is in the mapping - if so, it was completed before
          final mappingFile = File(
            p.join(downloadsDir.path, '.file_mappings.json'),
          );
          if (await mappingFile.exists()) {
            try {
              final content = await mappingFile.readAsString();
              final Map<String, dynamic> mappings = json.decode(content);
              if (mappings.containsKey(fileId)) {
                // File is mapped, meaning it was successfully downloaded before
                debugPrint('File already downloaded: $filePath');
                _activeDownloads.remove(
                  fileId,
                ); // Remove from active if it was added
                return file.path;
              }
            } catch (e) {
              debugPrint('Error reading file mapping: $e');
            }
          }
        }

        // File exists but either incomplete or not in mapping - delete and re-download
        debugPrint(
          'Existing file might be incomplete or not verified, re-downloading: $filePath',
        );
        try {
          await file.delete();
        } catch (e) {
          debugPrint('Error deleting incomplete file: $e');
        }
      }

      // Download the file with redirect handling
      final client = http.Client();
      // Store client for potential cancellation
      _downloadClients[fileId] = client;

      try {
        var currentUrl = downloadUrl;
        var response = await client.send(
          http.Request('GET', Uri.parse(currentUrl)),
        );

        // Handle redirects (Google Drive often redirects)
        int redirectCount = 0;
        while (response.statusCode >= 300 &&
            response.statusCode < 400 &&
            redirectCount < 5) {
          final location = response.headers['location'];
          if (location != null) {
            currentUrl = location;
            debugPrint('Following redirect to: $currentUrl');
            response = await client.send(
              http.Request('GET', Uri.parse(currentUrl)),
            );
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
          throw Exception(
            'Download returned HTML instead of media file. This usually means the link requires authentication.',
          );
        }

        final totalBytes = response.contentLength ?? 0;
        int downloadedBytes = 0;

        final sink = file.openWrite();
        try {
          await for (final chunk in response.stream) {
            // Check if download was cancelled
            if (!_activeDownloads.contains(fileId)) {
              debugPrint('Download cancelled during stream: $fileId');
              await sink.flush();
              await sink.close();
              throw Exception('Download cancelled');
            }

            sink.add(chunk);
            downloadedBytes += chunk.length;

            if (onProgress != null && totalBytes > 0) {
              onProgress(downloadedBytes, totalBytes);
            }
          }

          await sink.flush();
          await sink.close();
        } catch (e) {
          // If cancelled or error occurs, close sink and rethrow
          try {
            await sink.flush();
            await sink.close();
          } catch (_) {
            // Ignore errors when closing sink
          }
          rethrow;
        }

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
        if (fileSize < 10240) {
          // Less than 10KB is suspicious for a video
          final firstBytes =
              await file.openRead(0, fileSize.clamp(0, 1024)).first;
          final contentStart = String.fromCharCodes(firstBytes).toLowerCase();
          if (contentStart.contains('<!doctype') ||
              contentStart.contains('<html')) {
            await file.delete();
            _activeDownloads.remove(fileId);
            throw Exception(
              'Downloaded file appears to be HTML, not a media file. The download link may require authentication.',
            );
          }
        }

        // Verify file size matches expected size (if available)
        // Allow some tolerance (within 5% or at least 95% of expected size)
        if (totalBytes > 0) {
          final sizeDiff = (fileSize - totalBytes).abs();
          final sizeDiffPercent = (sizeDiff / totalBytes) * 100;
          if (sizeDiffPercent > 5 && fileSize < (totalBytes * 0.95)) {
            // File is significantly smaller than expected - might be incomplete
            debugPrint(
              'Warning: File size significantly smaller than expected. Expected: $totalBytes, Got: $fileSize',
            );
            await file.delete();
            _activeDownloads.remove(fileId);
            throw Exception(
              'Downloaded file appears to be incomplete. Expected $totalBytes bytes but got $fileSize bytes.',
            );
          } else if (sizeDiff > 0) {
            debugPrint(
              'Warning: File size mismatch. Expected: $totalBytes, Got: $fileSize (difference: ${sizeDiffPercent.toStringAsFixed(2)}%)',
            );
            // Don't fail for small differences - sometimes content-length might be inaccurate
          }
        }

        // IMPORTANT: Save file mapping ONLY after download is completely verified
        // This ensures that getLocalFilePath won't return the path until download is complete
        await _saveFileMapping(fileId, sanitizedFileName, mappingFile);

        debugPrint(
          'File downloaded successfully: $filePath (${fileSize} bytes)',
        );

        // Remove from active downloads only after successful completion and mapping is saved
        _activeDownloads.remove(fileId);

        // Notify content refresh service to refresh the media library
        // This ensures the new file appears in the content list even if admin modal is closed
        try {
          ContentRefreshService().refresh();
          debugPrint(
            'ContentRefreshService: Refresh triggered after download completion',
          );
        } catch (e) {
          debugPrint('Error triggering content refresh: $e');
        }

        return file.path;
      } finally {
        client.close();
        _downloadClients.remove(fileId);
      }
    } catch (e) {
      debugPrint('Error downloading file: $e');
      // Remove from active downloads on error
      _activeDownloads.remove(fileId);
      _downloadClients.remove(fileId);

      // Clean up partial file if it exists
      try {
        final downloadsDir = await getDownloadsDirectory();
        final sanitizedFileName = _sanitizeFileName(fileName);
        final filePath = p.join(downloadsDir.path, sanitizedFileName);
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('Cleaned up partial download: $filePath');
        }
      } catch (cleanupError) {
        debugPrint('Error cleaning up partial file: $cleanupError');
      }

      return null;
    }
  }

  /// Cancel an active download
  Future<bool> cancelDownload(String fileId, String fileName) async {
    try {
      // Check if download is active
      if (!_activeDownloads.contains(fileId)) {
        debugPrint('Download not active: $fileId');
        return false;
      }

      // Close the HTTP client to stop the download
      final client = _downloadClients[fileId];
      if (client != null) {
        client.close();
        _downloadClients.remove(fileId);
        debugPrint('Download client closed for: $fileId');
      }

      // Remove from active downloads
      _activeDownloads.remove(fileId);

      // Clean up partial file
      try {
        final downloadsDir = await getDownloadsDirectory();
        final sanitizedFileName = _sanitizeFileName(fileName);
        final filePath = p.join(downloadsDir.path, sanitizedFileName);
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('Cleaned up cancelled download: $filePath');
        }
      } catch (cleanupError) {
        debugPrint('Error cleaning up cancelled download: $cleanupError');
      }

      debugPrint('Download cancelled successfully: $fileId');
      return true;
    } catch (e) {
      debugPrint('Error cancelling download: $e');
      return false;
    }
  }

  /// Delete a downloaded file
  /// Returns the local path that was deleted, or null if deletion failed
  Future<String?> deleteDownloadedFile(String fileId, String fileName) async {
    try {
      final localPath = await getLocalFilePath(fileId, fileName);
      if (localPath != null) {
        final file = File(localPath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('File deleted: $localPath');

          // Remove from mapping file
          await _removeFileMapping(fileId);

          // Check if this file is currently being played and stop playback if so
          _checkAndStopPlaybackIfNeeded(localPath);

          return localPath;
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error deleting file: $e');
      return null;
    }
  }

  /// Remove file mapping from the mapping file
  Future<void> _removeFileMapping(String fileId) async {
    try {
      final downloadsDir = await getDownloadsDirectory();
      final mappingFile = File(
        p.join(downloadsDir.path, '.file_mappings.json'),
      );

      if (await mappingFile.exists()) {
        try {
          final content = await mappingFile.readAsString();
          final Map<String, dynamic> mappings =
              json.decode(content) as Map<String, dynamic>;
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

  /// Check if the deleted file is currently playing and stop playback if needed
  void _checkAndStopPlaybackIfNeeded(String deletedFilePath) {
    try {
      final mediaPlayerService = MediaPlayerService();
      final currentMedia = mediaPlayerService.currentMedia;

      if (currentMedia != null) {
        final currentUrl = currentMedia.url;

        // Normalize paths for comparison
        try {
          // Check if paths match exactly (after normalization)
          final normalizedDeletedPath = p.normalize(deletedFilePath);
          final normalizedCurrentPath = p.normalize(currentUrl);

          if (normalizedCurrentPath == normalizedDeletedPath) {
            debugPrint(
              'Stopping media player: deleted file is currently playing ($deletedFilePath)',
            );
            // Stop and clear media asynchronously to avoid blocking
            mediaPlayerService
                .stop()
                .then((_) {
                  mediaPlayerService.clearMedia();
                })
                .catchError((e) {
                  debugPrint(
                    'Error stopping media player after file deletion: $e',
                  );
                });
            return;
          }
        } catch (e) {
          // If path normalization fails, fall back to filename comparison
          debugPrint(
            'Path normalization failed, using filename comparison: $e',
          );
        }

        // Fallback: compare by filename
        final deletedFileName = p.basename(deletedFilePath);
        final currentFileName = p.basename(currentUrl);

        // Check if filename matches (case-insensitive for better matching)
        if (deletedFileName.toLowerCase() == currentFileName.toLowerCase() &&
            deletedFileName.isNotEmpty) {
          // Also verify both are local file paths (not remote URLs)
          final isCurrentLocal =
              currentUrl.startsWith('/') ||
              currentUrl.contains('SoundBarMedia') ||
              !currentUrl.startsWith('http');
          final isDeletedLocal =
              deletedFilePath.startsWith('/') ||
              deletedFilePath.contains('SoundBarMedia');

          if (isCurrentLocal && isDeletedLocal) {
            debugPrint(
              'Stopping media player: deleted file matches currently playing file ($deletedFileName)',
            );
            // Stop and clear media asynchronously to avoid blocking
            mediaPlayerService
                .stop()
                .then((_) {
                  mediaPlayerService.clearMedia();
                })
                .catchError((e) {
                  debugPrint(
                    'Error stopping media player after file deletion: $e',
                  );
                });
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking if file is playing: $e');
    }
  }
}

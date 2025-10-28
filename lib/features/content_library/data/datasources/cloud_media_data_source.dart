import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/media_model.dart';
import '../../domain/entities/media_entity.dart';

/// API response model for paginated results
class ApiResponse {
  final bool success;
  final List<ApiFile> files;
  final ApiPagination pagination;
  final String? error;

  ApiResponse({
    required this.success,
    required this.files,
    required this.pagination,
    this.error,
  });

  factory ApiResponse.fromJson(Map<String, dynamic> json) {
    return ApiResponse(
      success: json['success'] ?? false,
      files:
          json['files'] != null
              ? (json['files'] as List).map((f) => ApiFile.fromJson(f)).toList()
              : [],
      pagination:
          json['pagination'] != null
              ? ApiPagination.fromJson(json['pagination'])
              : ApiPagination.empty(),
      error: json['error'],
    );
  }
}

/// API file model
class ApiFile {
  final String id;
  final String name;
  final String mimeType;
  final int size;
  final String modifiedTime;
  final String viewLink;
  final String downloadLink;
  final String streamLink;

  ApiFile({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.modifiedTime,
    required this.viewLink,
    required this.downloadLink,
    required this.streamLink,
  });

  factory ApiFile.fromJson(Map<String, dynamic> json) {
    return ApiFile(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      mimeType: json['mimeType'] ?? '',
      size: json['size'] ?? 0,
      modifiedTime: json['modifiedTime'] ?? '',
      viewLink: json['viewLink'] ?? '',
      downloadLink: json['downloadLink'] ?? '',
      // Always use the dedicated streamFile URL for optimal streaming
      streamLink:
          '${CloudMediaDataSource._streamFileUrl}?fileId=${json['id'] ?? ''}',
    );
  }
}

/// API pagination model
class ApiPagination {
  final int currentPage;
  final int totalPages;
  final int limit;
  final int totalFiles;
  final bool hasNextPage;
  final bool hasPreviousPage;
  final int? nextPage;
  final int? previousPage;

  ApiPagination({
    required this.currentPage,
    required this.totalPages,
    required this.limit,
    required this.totalFiles,
    required this.hasNextPage,
    required this.hasPreviousPage,
    this.nextPage,
    this.previousPage,
  });

  factory ApiPagination.fromJson(Map<String, dynamic> json) {
    return ApiPagination(
      currentPage: json['currentPage'] ?? 1,
      totalPages: json['totalPages'] ?? 1,
      limit: json['limit'] ?? 50,
      totalFiles: json['totalFiles'] ?? 0,
      hasNextPage: json['hasNextPage'] ?? false,
      hasPreviousPage: json['hasPreviousPage'] ?? false,
      nextPage: json['nextPage'],
      previousPage: json['previousPage'],
    );
  }

  factory ApiPagination.empty() {
    return ApiPagination(
      currentPage: 1,
      totalPages: 1,
      limit: 50,
      totalFiles: 0,
      hasNextPage: false,
      hasPreviousPage: false,
    );
  }
}

/// Cloud Functions API-based media data source
class CloudMediaDataSource {
  // Production API endpoints
  static const String _getMusicFilesUrl =
      'https://getmusicfiles-7jtctrjmbq-uc.a.run.app';
  static const String _getMovieFilesUrl =
      'https://getmoviefiles-7jtctrjmbq-uc.a.run.app';
  static const String _streamFileUrl =
      'https://streamfile-7jtctrjmbq-uc.a.run.app';

  // Additional endpoints for future features:
  // static const String _getFileDownloadUrl = 'https://getfiledownload-7jtctrjmbq-uc.a.run.app';
  // static const String _getFolderStructureUrl = 'https://getfolderstructure-7jtctrjmbq-uc.a.run.app';

  // For local development, use these instead:
  // static const String _getMusicFilesUrl = 'http://127.0.0.1:5001/getMusicFiles';
  // static const String _getMovieFilesUrl = 'http://127.0.0.1:5001/getMovieFiles';
  // static const String _streamFileUrl = 'http://127.0.0.1:5001/streamFile';

  final http.Client _client;

  // Cache for loaded media
  List<MediaModel>? _cachedMusicList;
  List<MediaModel>? _cachedMovieList;
  List<MediaModel>? _cachedDialogueList; // Keep dialogue as sample data for now

  CloudMediaDataSource({http.Client? client})
    : _client = client ?? http.Client();

  /// Get all sample media (combines API data with sample dialogue)
  Future<List<MediaModel>> getAllMedia() async {
    try {
      final futures = await Future.wait([
        getMusicFiles(),
        getMovieFiles(),
        _getDialogueFiles(), // Use sample data for dialogue
      ]);

      final musicList = futures[0];
      final movieList = futures[1];
      final dialogueList = futures[2];

      return [...musicList, ...movieList, ...dialogueList];
    } catch (e) {
      print('Error getting all media: $e');
      // Return sample data as fallback
      return _getSampleFallbackData();
    }
  }

  /// Get media by type
  Future<List<MediaModel>> getMediaByType(MediaType type) async {
    switch (type) {
      case MediaType.music:
        return getMusicFiles();
      case MediaType.movie:
        return getMovieFiles();
      case MediaType.dialogue:
        return _getDialogueFiles();
    }
  }

  /// Get music files from Cloud Functions API
  Future<List<MediaModel>> getMusicFiles({int page = 1, int limit = 50}) async {
    if (_cachedMusicList != null) return _cachedMusicList!;

    try {
      final uri = Uri.parse(_getMusicFilesUrl).replace(
        queryParameters: {
          'page': page.toString(),
          'limit': limit.toString(),
          'mainFolder': 'SoundBar-Storage',
          'musicFolder': 'music',
        },
      );

      print('Fetching music from: $uri'); // Debug log
      final response = await _client.get(uri);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('Music API Response: $responseData'); // Debug log
        final apiResponse = ApiResponse.fromJson(responseData);

        if (apiResponse.success) {
          _cachedMusicList =
              apiResponse.files
                  .map(
                    (file) =>
                        _convertApiFileToMediaModel(file, MediaType.music),
                  )
                  .toList();
          print(
            'Loaded ${_cachedMusicList!.length} music files from API',
          ); // Debug log
          return _cachedMusicList!;
        } else {
          throw Exception(apiResponse.error ?? 'API returned success: false');
        }
      } else {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      print('Error fetching music files: $e');
      // Return sample music data as fallback
      return _getSampleMusicFallback();
    }
  }

  /// Get movie files from Cloud Functions API
  Future<List<MediaModel>> getMovieFiles({int page = 1, int limit = 50}) async {
    if (_cachedMovieList != null) return _cachedMovieList!;

    try {
      final uri = Uri.parse(_getMovieFilesUrl).replace(
        queryParameters: {
          'page': page.toString(),
          'limit': limit.toString(),
          'mainFolder': 'SoundBar-Storage',
          'moviesFolder': 'movies',
        },
      );

      print('Fetching movies from: $uri'); // Debug log
      final response = await _client.get(uri);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('Movies API Response: $responseData'); // Debug log
        final apiResponse = ApiResponse.fromJson(responseData);

        if (apiResponse.success) {
          _cachedMovieList =
              apiResponse.files
                  .map(
                    (file) =>
                        _convertApiFileToMediaModel(file, MediaType.movie),
                  )
                  .toList();
          print(
            'Loaded ${_cachedMovieList!.length} movie files from API',
          ); // Debug log
          return _cachedMovieList!;
        } else {
          throw Exception(apiResponse.error ?? 'API returned success: false');
        }
      } else {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      print('Error fetching movie files: $e');
      // Return sample movie data as fallback
      return _getSampleMovieFallback();
    }
  }

  /// Convert API file to MediaModel
  MediaModel _convertApiFileToMediaModel(ApiFile file, MediaType type) {
    // Extract title from filename (remove extension and clean up)
    String title = file.name.split('.').first;

    // Remove common video/audio metadata patterns
    title = title.replaceAll(
      RegExp(r'\[.*?\]'),
      '',
    ); // Remove [bracketed content]
    title = title.replaceAll(
      RegExp(r'\(.*?\)'),
      '',
    ); // Remove (parenthetical content)
    title = title.replaceAll('_', ' ').replaceAll('-', ' ');
    title = title.trim(); // Remove extra whitespace
    title = _capitalizeWords(title);

    // Generate description based on file properties
    String description = _generateDescription(file, type);

    // Estimate duration based on file size (rough approximation)
    Duration duration = _estimateDuration(file.size, type);

    final mediaModel = MediaModel(
      id: file.id,
      title: title,
      description: description,
      duration: duration,
      type: type,
      url: file.streamLink, // Use stream link for optimal playback
    );

    print(
      'Converted ${file.name} -> ${mediaModel.title} (${mediaModel.url})',
    ); // Debug log

    return mediaModel;
  }

  /// Generate description based on file properties
  String _generateDescription(ApiFile file, MediaType type) {
    final sizeMB = (file.size / (1024 * 1024)).round();

    switch (type) {
      case MediaType.music:
        return 'High-quality audio • ${sizeMB}MB • ${_getAudioQuality(file.mimeType)}';
      case MediaType.movie:
        return 'Video content • ${sizeMB}MB • ${_getVideoQuality(file.size)}';
      case MediaType.dialogue:
        return 'Speech content • ${sizeMB}MB';
    }
  }

  /// Get audio quality description
  String _getAudioQuality(String mimeType) {
    switch (mimeType.toLowerCase()) {
      case 'audio/flac':
        return 'Lossless FLAC';
      case 'audio/wav':
        return 'Uncompressed WAV';
      case 'audio/mpeg':
      case 'audio/mp3':
        return 'MP3';
      case 'audio/aac':
        return 'AAC';
      default:
        return 'Digital Audio';
    }
  }

  /// Get video quality description
  String _getVideoQuality(int size) {
    if (size > 500 * 1024 * 1024) return '4K/HD Quality';
    if (size > 100 * 1024 * 1024) return 'HD Quality';
    if (size > 50 * 1024 * 1024) return 'Standard Quality';
    return 'Compressed';
  }

  /// Estimate duration based on file size and type
  Duration _estimateDuration(int sizeBytes, MediaType type) {
    switch (type) {
      case MediaType.music:
        // Rough estimate: 1MB ≈ 1 minute for compressed audio
        final minutes = (sizeBytes / (1024 * 1024)).round();
        return Duration(minutes: minutes.clamp(1, 60));
      case MediaType.movie:
        // Rough estimate: 1MB ≈ 8 seconds for compressed video
        final seconds = (sizeBytes / (1024 * 1024) * 8).round();
        return Duration(seconds: seconds.clamp(30, 7200)); // 30s to 2 hours
      case MediaType.dialogue:
        final minutes = (sizeBytes / (1024 * 1024 * 0.5)).round();
        return Duration(minutes: minutes.clamp(1, 30));
    }
  }

  /// Capitalize words in a string
  String _capitalizeWords(String text) {
    return text
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }

  /// Get dialogue files (sample data for now)
  Future<List<MediaModel>> _getDialogueFiles() async {
    if (_cachedDialogueList != null) return _cachedDialogueList!;

    _cachedDialogueList = const [
      MediaModel(
        id: 'product_pitch',
        title: 'Product Pitch',
        description: 'Narration about product features.',
        duration: Duration(minutes: 1, seconds: 45),
        type: MediaType.dialogue,
        url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3',
      ),
      MediaModel(
        id: 'welcome_message',
        title: 'Welcome Message',
        description: 'Introduction to Sony audio experience.',
        duration: Duration(minutes: 2, seconds: 30),
        type: MediaType.dialogue,
        url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-5.mp3',
      ),
    ];

    return _cachedDialogueList!;
  }

  /// Get media by id
  Future<MediaModel?> getMediaById(String id) async {
    try {
      final allMedia = await getAllMedia();
      return allMedia.firstWhere((media) => media.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Search media by title or description
  Future<List<MediaModel>> searchMedia(String query) async {
    try {
      final allMedia = await getAllMedia();
      final lowercaseQuery = query.toLowerCase();
      return allMedia.where((media) {
        return media.title.toLowerCase().contains(lowercaseQuery) ||
            media.description.toLowerCase().contains(lowercaseQuery);
      }).toList();
    } catch (e) {
      return [];
    }
  }

  /// Clear cache to force refresh
  void clearCache() {
    _cachedMusicList = null;
    _cachedMovieList = null;
    _cachedDialogueList = null;
  }

  /// Dispose of HTTP client
  void dispose() {
    _client.close();
  }

  /// Sample fallback data when API is unavailable
  List<MediaModel> _getSampleFallbackData() {
    return [
      ..._getSampleMusicFallback(),
      ..._getSampleMovieFallback(),
      const MediaModel(
        id: 'product_pitch',
        title: 'Product Pitch',
        description: 'Narration about product features.',
        duration: Duration(minutes: 1, seconds: 45),
        type: MediaType.dialogue,
        url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3',
      ),
    ];
  }

  List<MediaModel> _getSampleMusicFallback() {
    return const [
      MediaModel(
        id: 'tech_talk_episode_12',
        title: 'Tech Talk Episode 12',
        description: 'Discussion on emerging tech trends in 2025.',
        duration: Duration(minutes: 27, seconds: 14),
        type: MediaType.music,
        url: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3",
      ),
      MediaModel(
        id: 'motivational_speech',
        title: 'Motivational Speech',
        description: 'Start your day with a powerful mindset.',
        duration: Duration(minutes: 4, seconds: 59),
        type: MediaType.music,
        url: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3",
      ),
    ];
  }

  List<MediaModel> _getSampleMovieFallback() {
    return const [
      MediaModel(
        id: 'sample_nature_video',
        title: 'Sample Nature Video',
        description: 'Beautiful landscapes and nature scenes.',
        duration: Duration(minutes: 4, seconds: 12),
        type: MediaType.movie,
        url:
            'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
      ),
      MediaModel(
        id: 'ocean_documentary',
        title: 'Ocean Documentary',
        description: 'Explore the depths of the ocean.',
        duration: Duration(minutes: 5, seconds: 30),
        type: MediaType.movie,
        url: 'https://samplelib.com/lib/preview/mp4/sample-5s.mp4',
      ),
    ];
  }
}

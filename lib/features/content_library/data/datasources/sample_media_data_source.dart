import '../models/media_model.dart';
import '../../domain/entities/media_entity.dart';

/// Sample media data source for demo purposes
class SampleMediaDataSource {
  static const List<MediaModel> _sampleMusicList = [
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
    MediaModel(
      id: 'ocean_waves',
      title: 'Ocean Waves',
      description: 'Calming ocean wave sounds for sleep.',
      duration: Duration(minutes: 6, seconds: 30),
      type: MediaType.music,
      url: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-5.mp3",
    ),
  ];

  static const List<MediaModel> _sampleVideoList = [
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

  static const List<MediaModel> _sampleDialogueList = [
    MediaModel(
      id: 'product_pitch',
      title: 'Product Pitch',
      description: 'Narration about product features.',
      duration: Duration(minutes: 1, seconds: 45),
      type: MediaType.dialogue,
      url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3',
    ),
  ];

  /// Get all sample media
  List<MediaModel> getAllMedia() {
    return [..._sampleMusicList, ..._sampleVideoList, ..._sampleDialogueList];
  }

  /// Get media by type
  List<MediaModel> getMediaByType(MediaType type) {
    switch (type) {
      case MediaType.music:
        return _sampleMusicList;
      case MediaType.movie:
        return _sampleVideoList;
      case MediaType.dialogue:
        return _sampleDialogueList;
    }
  }

  /// Get media by id
  MediaModel? getMediaById(String id) {
    try {
      return getAllMedia().firstWhere((media) => media.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Search media by title or description
  List<MediaModel> searchMedia(String query) {
    final lowercaseQuery = query.toLowerCase();
    return getAllMedia().where((media) {
      return media.title.toLowerCase().contains(lowercaseQuery) ||
          media.description.toLowerCase().contains(lowercaseQuery);
    }).toList();
  }
}

import '../../domain/entities/media_entity.dart';

/// Media model - data layer representation that extends entity
class MediaModel extends MediaEntity {
  const MediaModel({
    required super.id,
    required super.title,
    required super.description,
    required super.duration,
    required super.type,
    required super.url,
    super.isPlaying = false,
  });

  /// Factory constructor from JSON
  factory MediaModel.fromJson(Map<String, dynamic> json) {
    return MediaModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      duration: Duration(seconds: json['durationSeconds'] as int),
      type: MediaType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
      ),
      url: json['url'] as String,
      isPlaying: json['isPlaying'] as bool? ?? false,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'durationSeconds': duration.inSeconds,
      'type': type.toString().split('.').last,
      'url': url,
      'isPlaying': isPlaying,
    };
  }

  /// Factory constructor from legacy Media class
  factory MediaModel.fromLegacy({
    required String title,
    required String description,
    required String durationString,
    required MediaType mediaIcon,
    required String url,
    bool isPlaying = false,
  }) {
    // Parse duration string (e.g., "3:15" or "1:23:45")
    final parts = durationString.split(':');
    int hours = 0, minutes = 0, seconds = 0;

    if (parts.length == 3) {
      hours = int.parse(parts[0]);
      minutes = int.parse(parts[1]);
      seconds = int.parse(parts[2]);
    } else if (parts.length == 2) {
      minutes = int.parse(parts[0]);
      seconds = int.parse(parts[1]);
    }

    return MediaModel(
      id: title.toLowerCase().replaceAll(' ', '_'),
      title: title,
      description: description,
      duration: Duration(hours: hours, minutes: minutes, seconds: seconds),
      type: mediaIcon,
      url: url,
      isPlaying: isPlaying,
    );
  }

  /// Convert to entity
  MediaEntity toEntity() {
    return MediaEntity(
      id: id,
      title: title,
      description: description,
      duration: duration,
      type: type,
      url: url,
      isPlaying: isPlaying,
    );
  }

  @override
  MediaModel copyWith({
    String? id,
    String? title,
    String? description,
    Duration? duration,
    MediaType? type,
    String? url,
    bool? isPlaying,
  }) {
    return MediaModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      duration: duration ?? this.duration,
      type: type ?? this.type,
      url: url ?? this.url,
      isPlaying: isPlaying ?? this.isPlaying,
    );
  }
}

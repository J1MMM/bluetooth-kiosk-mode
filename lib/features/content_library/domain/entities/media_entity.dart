/// Media type enumeration
enum MediaType { music, movie, dialogue }

/// Media entity - pure business logic object
class MediaEntity {
  final String id;
  final String title;
  final String description;
  final Duration duration;
  final MediaType type;
  final String url;
  final bool isPlaying;

  const MediaEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.duration,
    required this.type,
    required this.url,
    this.isPlaying = false,
  });

  MediaEntity copyWith({
    String? id,
    String? title,
    String? description,
    Duration? duration,
    MediaType? type,
    String? url,
    bool? isPlaying,
  }) {
    return MediaEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      duration: duration ?? this.duration,
      type: type ?? this.type,
      url: url ?? this.url,
      isPlaying: isPlaying ?? this.isPlaying,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaEntity && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'MediaEntity(id: $id, title: $title, type: $type, isPlaying: $isPlaying)';
  }
}

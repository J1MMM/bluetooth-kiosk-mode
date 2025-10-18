/// Device connection status enumeration
enum DeviceStatus { connect, connected, offline }

/// Device entity - pure business logic object
class DeviceEntity {
  final String id;
  final String name;
  final String features;
  final DeviceStatus status;
  final String manufacturer;

  const DeviceEntity({
    required this.id,
    required this.name,
    required this.features,
    this.status = DeviceStatus.connect,
    this.manufacturer = 'Sony',
  });

  DeviceEntity copyWith({
    String? id,
    String? name,
    String? features,
    DeviceStatus? status,
    String? manufacturer,
  }) {
    return DeviceEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      features: features ?? this.features,
      status: status ?? this.status,
      manufacturer: manufacturer ?? this.manufacturer,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DeviceEntity && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'DeviceEntity(id: $id, name: $name, status: $status)';
  }
}

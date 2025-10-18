import '../../domain/entities/device_entity.dart';

/// Device model - data layer representation that extends entity
class DeviceModel extends DeviceEntity {
  const DeviceModel({
    required super.id,
    required super.name,
    required super.features,
    super.status = DeviceStatus.connect,
    super.manufacturer = 'Sony',
  });

  /// Factory constructor from JSON
  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: json['id'] as String,
      name: json['name'] as String,
      features: json['features'] as String,
      status: DeviceStatus.values.firstWhere(
        (e) => e.toString().split('.').last == json['status'],
        orElse: () => DeviceStatus.connect,
      ),
      manufacturer: json['manufacturer'] as String? ?? 'Sony',
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'features': features,
      'status': status.toString().split('.').last,
      'manufacturer': manufacturer,
    };
  }

  /// Factory constructor from legacy Device class
  factory DeviceModel.fromLegacy({
    required String deviceName,
    required String features,
    DeviceStatus status = DeviceStatus.connect,
  }) {
    return DeviceModel(
      id: deviceName
          .toLowerCase()
          .replaceAll(' ', '_')
          .replaceAll('(', '')
          .replaceAll(')', '')
          .replaceAll('-', '_'),
      name: deviceName,
      features: features,
      status: status,
    );
  }

  /// Convert to entity
  DeviceEntity toEntity() {
    return DeviceEntity(
      id: id,
      name: name,
      features: features,
      status: status,
      manufacturer: manufacturer,
    );
  }

  @override
  DeviceModel copyWith({
    String? id,
    String? name,
    String? features,
    DeviceStatus? status,
    String? manufacturer,
  }) {
    return DeviceModel(
      id: id ?? this.id,
      name: name ?? this.name,
      features: features ?? this.features,
      status: status ?? this.status,
      manufacturer: manufacturer ?? this.manufacturer,
    );
  }
}

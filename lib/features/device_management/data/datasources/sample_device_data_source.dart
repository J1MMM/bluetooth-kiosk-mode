import '../models/device_model.dart';
import '../../domain/entities/device_entity.dart';

/// Sample device data source for demo purposes
class SampleDeviceDataSource {
  static const List<DeviceModel> _sampleDevices = [
    DeviceModel(
      id: 'sony_ht_a9m2_1',
      name: 'Sony HT-A9M2',
      features: '4.0.4 channel system, with 16 speaker drivers',
    ),
    DeviceModel(
      id: 'sony_bravia_a78kl_1',
      name: 'Sony BRAVIA-(A78KL)',
      features: '7.1.2 channel system with subwoofer',
    ),
    DeviceModel(
      id: 'sony_bt_bar6_1',
      name: 'Sony BT-BAR6',
      features: '7.1.2 channel system with subwoofer',
    ),
    DeviceModel(
      id: 'sony_ht_a9m2_2',
      name: 'Sony HT-A9M2',
      features: '4.0.4 channel system, with 16 speaker drivers',
    ),
    DeviceModel(
      id: 'sony_bravia_a78kl_2',
      name: 'Sony BRAVIA-(A78KL)',
      features: '7.1.2 channel system with subwoofer',
    ),
    DeviceModel(
      id: 'sony_bt_bar6_2',
      name: 'Sony BT-BAR6',
      features: '7.1.2 channel system with subwoofer',
    ),
  ];

  /// Get all sample devices
  List<DeviceModel> getAllDevices() {
    return List.from(_sampleDevices);
  }

  /// Get device by id
  DeviceModel? getDeviceById(String id) {
    try {
      return _sampleDevices.firstWhere((device) => device.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get devices by status
  List<DeviceModel> getDevicesByStatus(DeviceStatus status) {
    return _sampleDevices.where((device) => device.status == status).toList();
  }

  /// Search devices by name or features
  List<DeviceModel> searchDevices(String query) {
    final lowercaseQuery = query.toLowerCase();
    return _sampleDevices.where((device) {
      return device.name.toLowerCase().contains(lowercaseQuery) ||
          device.features.toLowerCase().contains(lowercaseQuery);
    }).toList();
  }

  /// Update device status (simulates connection change)
  DeviceModel updateDeviceStatus(String deviceId, DeviceStatus newStatus) {
    final device = getDeviceById(deviceId);
    if (device != null) {
      return device.copyWith(status: newStatus);
    }
    throw Exception('Device not found with id: $deviceId');
  }
}

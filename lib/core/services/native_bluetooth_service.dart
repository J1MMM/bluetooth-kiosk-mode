import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Native Bluetooth device model matching Android implementation
class NativeBluetoothDevice {
  final String name;
  final String address;
  final bool isPaired;

  const NativeBluetoothDevice({
    required this.name,
    required this.address,
    required this.isPaired,
  });

  factory NativeBluetoothDevice.fromMap(Map<String, dynamic> map) {
    return NativeBluetoothDevice(
      name: map['name'] as String,
      address: map['address'] as String,
      isPaired: map['isPaired'] as bool? ?? false,
    );
  }

  @override
  String toString() =>
      'NativeBluetoothDevice(name: $name, address: $address, isPaired: $isPaired)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NativeBluetoothDevice && other.address == address;
  }

  @override
  int get hashCode => address.hashCode;
}

/// Bluetooth connection state
enum BluetoothConnectionState {
  disconnected,
  connecting,
  connected,
  error,
  scanning,
}

/// Bluetooth adapter state
enum BluetoothAdapterState { off, on, turningOn, turningOff, unknown }

/// Native Bluetooth Service that interfaces with MainActivity
class NativeBluetoothService extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel(
    'com.example.soudbar_kiosk_app/bluetooth_a2dp',
  );

  // Singleton pattern
  static final NativeBluetoothService _instance =
      NativeBluetoothService._internal();
  factory NativeBluetoothService() => _instance;
  NativeBluetoothService._internal() {
    _setupMethodCallHandler();
    _initializeBluetoothService();
  }

  /// Initialize Bluetooth service and request permissions
  Future<void> _initializeBluetoothService() async {
    // Small delay to ensure Flutter is fully initialized
    await Future.delayed(const Duration(milliseconds: 100));

    // Check and request permissions first
    final hasPermissions = await checkBluetoothPermissions();
    if (!hasPermissions) {
      // Auto-request permissions on first app launch
      await requestBluetoothPermissions();
    }

    // Then check Bluetooth state
    await checkBluetoothEnabled();
  }

  // State
  List<NativeBluetoothDevice> _pairedDevices = [];
  List<NativeBluetoothDevice> _unpairedDevices = [];
  BluetoothConnectionState _connectionState =
      BluetoothConnectionState.disconnected;
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;
  NativeBluetoothDevice? _connectedDevice;
  String? _errorMessage;
  bool _isScanning = false;

  // Getters
  List<NativeBluetoothDevice> get pairedDevices =>
      List.unmodifiable(_pairedDevices);
  List<NativeBluetoothDevice> get unpairedDevices =>
      List.unmodifiable(_unpairedDevices);
  List<NativeBluetoothDevice> get allDevices => [
    ..._pairedDevices,
    ..._unpairedDevices,
  ];
  BluetoothConnectionState get connectionState => _connectionState;
  BluetoothAdapterState get adapterState => _adapterState;
  NativeBluetoothDevice? get connectedDevice => _connectedDevice;
  String? get errorMessage => _errorMessage;
  bool get isScanning => _isScanning;
  bool get isConnected =>
      _connectionState == BluetoothConnectionState.connected;
  bool get isBluetoothEnabled => _adapterState == BluetoothAdapterState.on;

  /// Setup method call handler for native callbacks
  void _setupMethodCallHandler() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'devicesUpdated':
          _handleDevicesUpdated(call.arguments);
          break;
        case 'bluetoothScanFinished':
          _handleScanFinished();
          break;
        case 'connectionStateChanged':
          _handleConnectionStateChanged(call.arguments);
          break;
        case 'bluetoothStateChanged':
          _handleBluetoothStateChanged(call.arguments);
          break;
        case 'a2dpConnected':
          _handleA2dpConnected(call.arguments);
          break;
        case 'a2dpDisconnected':
          _handleA2dpDisconnected(call.arguments);
          break;
        case 'bluetoothPermissionError':
          _handlePermissionError(call.arguments);
          break;
        case 'bluetoothPermissionGranted':
          _handlePermissionGranted(call.arguments);
          break;
        case 'bluetoothPermissionDenied':
          _handlePermissionDenied(call.arguments);
          break;
        default:
          debugPrint('Unknown method call: ${call.method}');
      }
    });
  }

  /// Scan for Bluetooth devices (paired and unpaired)
  Future<void> scanForDevices() async {
    try {
      // Check permissions first
      final hasPermissions = await checkBluetoothPermissions();
      if (!hasPermissions) {
        _errorMessage =
            'Bluetooth permissions required. Tap to grant permissions.';
        _connectionState = BluetoothConnectionState.error;
        notifyListeners();
        return;
      }

      // Check if Bluetooth is enabled
      final isEnabled = await checkBluetoothEnabled();
      if (!isEnabled) {
        _errorMessage = 'Bluetooth is not enabled';
        _connectionState = BluetoothConnectionState.error;
        notifyListeners();
        return;
      }

      _isScanning = true;
      _connectionState = BluetoothConnectionState.scanning;
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('getBluetoothDevices');
      if (result is Map<String, dynamic>) {
        _handleDevicesResult(result);
      }
    } catch (e) {
      _errorMessage = 'Failed to scan for devices: $e';
      _connectionState = BluetoothConnectionState.error;
      _isScanning = false;
      notifyListeners();
    }
  }

  /// Pair with a device
  Future<bool> pairDevice(String address) async {
    try {
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('pairDevice', {
        'address': address,
      });
      if (result == true) {
        // Refresh device list after pairing attempt
        await scanForDevices();
        return true;
      }
      return false;
    } catch (e) {
      _errorMessage = 'Failed to pair device: $e';
      notifyListeners();
      return false;
    }
  }

  /// Unpair a device
  Future<bool> unpairDevice(String address) async {
    try {
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('unpairDevice', {
        'address': address,
      });
      if (result == true) {
        // If we unpaired the currently connected device, disconnect
        if (_connectedDevice?.address == address) {
          await disconnect();
        }
        // Refresh device list
        await scanForDevices();
        return true;
      }
      return false;
    } catch (e) {
      _errorMessage = 'Failed to unpair device: $e';
      notifyListeners();
      return false;
    }
  }

  /// Connect to a paired device (A2DP)
  Future<bool> connectToDevice(String address) async {
    try {
      _connectionState = BluetoothConnectionState.connecting;
      _errorMessage = null;

      // Find the device
      final device = allDevices.firstWhere(
        (d) => d.address == address,
        orElse: () => throw Exception('Device not found'),
      );

      notifyListeners();

      final result = await _channel.invokeMethod('connectA2dp', {
        'address': address,
      });
      if (result == true) {
        _connectedDevice = device;
        _connectionState = BluetoothConnectionState.connected;
        notifyListeners();
        return true;
      } else {
        _connectionState = BluetoothConnectionState.error;
        _errorMessage = 'Failed to connect to device';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _connectionState = BluetoothConnectionState.error;
      _errorMessage = 'Connection failed: $e';
      notifyListeners();
      return false;
    }
  }

  /// Disconnect from current device
  Future<bool> disconnect() async {
    try {
      final result = await _channel.invokeMethod('disconnectA2dp');
      if (result == true) {
        _connectedDevice = null;
        _connectionState = BluetoothConnectionState.disconnected;
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _errorMessage = 'Failed to disconnect: $e';
      notifyListeners();
      return false;
    }
  }

  /// Check if Bluetooth is enabled
  Future<bool> checkBluetoothEnabled() async {
    try {
      final result = await _channel.invokeMethod('isBluetoothEnabled');
      final isEnabled = result as bool? ?? false;

      _adapterState =
          isEnabled ? BluetoothAdapterState.on : BluetoothAdapterState.off;
      _errorMessage = null; // Clear any previous errors

      // If Bluetooth is now enabled and we had no devices, trigger a scan
      if (isEnabled && allDevices.isEmpty && !_isScanning) {
        // Small delay to let Bluetooth fully initialize
        Future.delayed(const Duration(milliseconds: 500), () {
          scanForDevices();
        });
      }

      notifyListeners();
      return isEnabled;
    } catch (e) {
      _errorMessage = 'Failed to check Bluetooth state: $e';
      _adapterState = BluetoothAdapterState.unknown;
      notifyListeners();
      return false;
    }
  }

  /// Enable Bluetooth programmatically
  Future<bool> enableBluetooth() async {
    try {
      _adapterState = BluetoothAdapterState.turningOn;
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('enableBluetooth');
      if (result == true) {
        // State will be updated via bluetoothStateChanged callback
        return true;
      } else {
        _adapterState = BluetoothAdapterState.off;
        _errorMessage = 'Failed to enable Bluetooth';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _adapterState = BluetoothAdapterState.off;
      _errorMessage = 'Failed to enable Bluetooth: $e';
      notifyListeners();
      return false;
    }
  }

  /// Disable Bluetooth programmatically
  Future<bool> disableBluetooth() async {
    try {
      _adapterState = BluetoothAdapterState.turningOff;
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('disableBluetooth');
      if (result == true) {
        // Disconnect current device if connected
        if (_connectedDevice != null) {
          _connectedDevice = null;
          _connectionState = BluetoothConnectionState.disconnected;
        }
        // State will be updated via bluetoothStateChanged callback
        return true;
      } else {
        _adapterState = BluetoothAdapterState.on;
        _errorMessage = 'Failed to disable Bluetooth';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _adapterState = BluetoothAdapterState.on;
      _errorMessage = 'Failed to disable Bluetooth: $e';
      notifyListeners();
      return false;
    }
  }

  /// Handle devices updated from native
  void _handleDevicesUpdated(dynamic arguments) {
    if (arguments is Map<String, dynamic>) {
      _handleDevicesResult(arguments);
    }
  }

  /// Handle scan finished
  void _handleScanFinished() {
    _isScanning = false;
    notifyListeners();
  }

  /// Handle connection state change from native
  void _handleConnectionStateChanged(dynamic arguments) {
    if (arguments is Map<String, dynamic>) {
      final state = arguments['state'] as String?;
      final deviceAddress = arguments['address'] as String?;

      switch (state) {
        case 'connected':
          if (deviceAddress != null) {
            final device = allDevices.firstWhere(
              (d) => d.address == deviceAddress,
              orElse:
                  () => NativeBluetoothDevice(
                    name: 'Unknown Device',
                    address: deviceAddress,
                    isPaired: true,
                  ),
            );
            _connectedDevice = device;
            _connectionState = BluetoothConnectionState.connected;
          }
          break;
        case 'disconnected':
          _connectedDevice = null;
          _connectionState = BluetoothConnectionState.disconnected;
          break;
        case 'connecting':
          _connectionState = BluetoothConnectionState.connecting;
          break;
      }
      notifyListeners();
    }
  }

  /// Process devices result from native
  void _handleDevicesResult(Map<String, dynamic> result) {
    final pairedList = result['paired'] as List<dynamic>? ?? [];
    final unpairedList = result['unpaired'] as List<dynamic>? ?? [];

    _pairedDevices =
        pairedList
            .map(
              (deviceMap) => NativeBluetoothDevice.fromMap({
                ...Map<String, dynamic>.from(deviceMap),
                'isPaired': true,
              }),
            )
            .toList();

    // Get paired device addresses to filter duplicates
    final pairedAddresses = _pairedDevices.map((d) => d.address).toSet();

    // Filter out unpaired devices that are already in the paired list
    _unpairedDevices =
        unpairedList
            .map(
              (deviceMap) => NativeBluetoothDevice.fromMap({
                ...Map<String, dynamic>.from(deviceMap),
                'isPaired': false,
              }),
            )
            .where((device) => !pairedAddresses.contains(device.address))
            .toList();

    notifyListeners();
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Handle Bluetooth adapter state changes
  void _handleBluetoothStateChanged(dynamic arguments) {
    if (arguments is Map<String, dynamic>) {
      final state = arguments['state'] as String?;

      switch (state) {
        case 'off':
          _adapterState = BluetoothAdapterState.off;
          // Clear devices and disconnect when Bluetooth is off
          _pairedDevices.clear();
          _unpairedDevices.clear();
          _connectedDevice = null;
          _connectionState = BluetoothConnectionState.disconnected;
          _isScanning = false;
          break;
        case 'on':
          _adapterState = BluetoothAdapterState.on;
          break;
        case 'turning_on':
          _adapterState = BluetoothAdapterState.turningOn;
          break;
        case 'turning_off':
          _adapterState = BluetoothAdapterState.turningOff;
          break;
        default:
          _adapterState = BluetoothAdapterState.unknown;
      }

      notifyListeners();
    }
  }

  /// Handle A2DP connected event
  void _handleA2dpConnected(dynamic arguments) {
    if (arguments is String) {
      final deviceAddress = arguments;
      final device = allDevices.firstWhere(
        (d) => d.address == deviceAddress,
        orElse:
            () => NativeBluetoothDevice(
              name: 'Unknown Device',
              address: deviceAddress,
              isPaired: true,
            ),
      );

      _connectedDevice = device;
      _connectionState = BluetoothConnectionState.connected;
      notifyListeners();
    }
  }

  /// Handle A2DP disconnected event
  void _handleA2dpDisconnected(dynamic arguments) {
    _connectedDevice = null;
    _connectionState = BluetoothConnectionState.disconnected;
    notifyListeners();
  }

  /// Handle permission errors from native
  void _handlePermissionError(dynamic arguments) {
    final message = arguments as String? ?? 'Bluetooth permission error';
    _errorMessage = message;
    _connectionState = BluetoothConnectionState.error;
    _isScanning = false;
    notifyListeners();
  }

  /// Handle permission granted from native
  void _handlePermissionGranted(dynamic arguments) {
    _errorMessage = null;
    // Auto-refresh Bluetooth state after permissions granted
    checkBluetoothEnabled();
    notifyListeners();
  }

  /// Handle permission denied from native
  void _handlePermissionDenied(dynamic arguments) {
    final message = arguments as String? ?? 'Bluetooth permissions denied';
    _errorMessage = message;
    _connectionState = BluetoothConnectionState.error;
    notifyListeners();
  }

  /// Check if Bluetooth permissions are granted
  Future<bool> checkBluetoothPermissions() async {
    try {
      final result = await _channel.invokeMethod('checkBluetoothPermissions');
      return result as bool? ?? false;
    } catch (e) {
      debugPrint('Failed to check Bluetooth permissions: $e');
      return false;
    }
  }

  /// Request Bluetooth permissions
  Future<bool> requestBluetoothPermissions() async {
    try {
      // Clear any previous error messages
      _errorMessage = null;
      notifyListeners();

      final result = await _channel.invokeMethod('requestBluetoothPermissions');
      return result as bool? ?? false;
    } catch (e) {
      // Don't set error message for user cancellation - handle silently
      debugPrint('Permission request cancelled or failed: $e');
      return false;
    }
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}

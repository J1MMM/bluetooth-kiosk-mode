// lib/core/services/demo_bluetooth_service.dart
// Simplified Bluetooth service based on working demo pattern

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class DemoBluetoothDevice {
  final String name;
  final String address;
  final bool isPaired;

  const DemoBluetoothDevice({
    required this.name,
    required this.address,
    required this.isPaired,
  });

  factory DemoBluetoothDevice.fromMap(Map<String, dynamic> map) {
    return DemoBluetoothDevice(
      name: map['name'] as String? ?? 'Unknown',
      address: map['address'] as String? ?? '',
      isPaired: true, // Will be determined by which list it comes from
    );
  }

  @override
  String toString() =>
      'DemoBluetoothDevice(name: $name, address: $address, isPaired: $isPaired)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DemoBluetoothDevice && other.address == address;
  }

  @override
  int get hashCode => address.hashCode;
}

class DemoBluetoothService extends ChangeNotifier {
  static const _channel = MethodChannel(
    'com.example.soudbar_kiosk_app/bluetooth_a2dp',
  );

  // Singleton
  static final DemoBluetoothService _instance =
      DemoBluetoothService._internal();
  factory DemoBluetoothService() => _instance;

  DemoBluetoothService._internal() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  // State
  List<DemoBluetoothDevice> _pairedDevices = [];
  List<DemoBluetoothDevice> _unpairedDevices = [];
  List<DemoBluetoothDevice> _connectedDevices = [];
  String _status = "Idle";
  bool _isScanning = false;
  String? _connectedAddress;
  String? _connectingAddress; // Track which device is currently connecting

  // A2DP state stream for real-time connection state updates
  final _a2dpStateController = StreamController<String>.broadcast();
  Stream<String> get a2dpStateStream => _a2dpStateController.stream;

  // Getters
  List<DemoBluetoothDevice> get pairedDevices =>
      List.unmodifiable(_pairedDevices);
  List<DemoBluetoothDevice> get unpairedDevices =>
      List.unmodifiable(_unpairedDevices);
  List<DemoBluetoothDevice> get connectedDevices =>
      List.unmodifiable(_connectedDevices);
  List<DemoBluetoothDevice> get allDevices => [
    ..._pairedDevices,
    ..._unpairedDevices,
  ];
  String get status => _status;
  bool get isScanning => _isScanning;
  String? get connectedAddress => _connectedAddress;
  String? get connectingAddress => _connectingAddress;
  bool get isConnected => _connectedAddress != null;
  bool get isSwitching => _connectingAddress != null;
  bool isConnectingTo(String address) => _connectingAddress == address;

  // Handle native method calls
  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case "devicesUpdated":
        _handleDevicesUpdated(call.arguments);
        break;
      case "bluetoothScanFinished":
        _handleScanFinished();
        break;
      case "a2dpConnected":
        _handleA2dpConnected(call.arguments);
        break;
      case "a2dpDisconnected":
        _handleA2dpDisconnected();
        break;
      case "onA2dpStateChanged":
        // Real-time A2DP state updates from Android
        final state = call.arguments["state"] as String?;
        final address = call.arguments["address"] as String?;
        if (state != null) {
          _a2dpStateController.add(state);
          _handleA2dpState(state, address);
        }
        break;
      case "bluetoothPermissionGranted":
        _handlePermissionGranted();
        break;
      case "bluetoothPermissionDenied":
        _handlePermissionDenied(call.arguments);
        break;
    }
    return null;
  }

  void _handleDevicesUpdated(dynamic arguments) {
    if (arguments is Map) {
      final data = Map<String, dynamic>.from(arguments);

      final pairedList = data['paired'] as List? ?? [];
      final unpairedList = data['unpaired'] as List? ?? [];
      final connectedList = data['connected'] as List? ?? [];

      _pairedDevices =
          pairedList
              .map(
                (e) =>
                    DemoBluetoothDevice.fromMap(Map<String, dynamic>.from(e)),
              )
              .map(
                (device) => DemoBluetoothDevice(
                  name: device.name,
                  address: device.address,
                  isPaired: true,
                ),
              )
              .toList();

      _unpairedDevices =
          unpairedList
              .map(
                (e) =>
                    DemoBluetoothDevice.fromMap(Map<String, dynamic>.from(e)),
              )
              .map(
                (device) => DemoBluetoothDevice(
                  name: device.name,
                  address: device.address,
                  isPaired: false,
                ),
              )
              .toList();

      _connectedDevices =
          connectedList
              .map(
                (e) =>
                    DemoBluetoothDevice.fromMap(Map<String, dynamic>.from(e)),
              )
              .map(
                (device) => DemoBluetoothDevice(
                  name: device.name,
                  address: device.address,
                  isPaired: true, // Connected devices are typically paired
                ),
              )
              .toList();

      // Update connected address based on connected devices list
      // This ensures we sync with the actual Bluetooth state from native
      if (_connectedDevices.isNotEmpty) {
        // Set connected address to the first connected device
        final firstConnected = _connectedDevices.first;
        _connectedAddress = firstConnected.address;
        
        // Ensure the connected device is also in paired devices list with correct name
        // (in case it's not there yet or name needs updating)
        final pairedIndex = _pairedDevices.indexWhere((d) => d.address == firstConnected.address);
        if (pairedIndex >= 0) {
          // Update existing paired device name if it's "Unknown" or placeholder
          if (_pairedDevices[pairedIndex].name == "Unknown" || 
              _pairedDevices[pairedIndex].name == "Unknown Device" ||
              _pairedDevices[pairedIndex].name == "Connected Device") {
            _pairedDevices[pairedIndex] = firstConnected;
          }
        } else {
          // Add to paired devices if not there
          _pairedDevices.add(firstConnected);
        }
      } else {
        // No connected devices, clear the connected address
        _connectedAddress = null;
      }

      _status =
          "Scan updated - Found ${_pairedDevices.length} paired, ${_unpairedDevices.length} available, ${_connectedDevices.length} connected";
      notifyListeners();
    }
  }

  void _handleScanFinished() {
    _isScanning = false;
    _status = "Scan finished";
    notifyListeners();
  }

  void _handleA2dpConnected(dynamic arguments) {
    _connectedAddress = arguments as String?;
    _connectingAddress = null; // Clear connecting state when connected

    // Add connected device to the connected devices list if not already there
    if (_connectedAddress != null) {
      // Search in all devices (paired + unpaired) first
      DemoBluetoothDevice? existingDevice;
      try {
        existingDevice = allDevices.firstWhere(
          (device) => device.address == _connectedAddress,
        );
      } catch (e) {
        // Device not found in current lists, try to find it in connected devices
        existingDevice = _connectedDevices.firstWhere(
          (device) => device.address == _connectedAddress,
          orElse: null,
        );
      }

      // If still not found, create a device entry
      // This can happen if connection happens before scan completes
      if (existingDevice == null) {
        // Trigger a scan to get device info properly
        // For now, mark as paired since connected devices are typically paired
        existingDevice = DemoBluetoothDevice(
          name: "Connected Device", // Will be updated after scan
          address: _connectedAddress!,
          isPaired: true,
        );
        // Trigger scan to get actual device name
        scanDevices();
      }

      // Update connected devices list
      _connectedDevices = [existingDevice];
      
      // Ensure the device is in paired devices list if it's connected
      if (existingDevice.isPaired && !_pairedDevices.any((d) => d.address == existingDevice!.address)) {
        _pairedDevices.add(existingDevice);
      }
    }

    _status = "Connected to $_connectedAddress";
    notifyListeners();
  }

  void _handleA2dpDisconnected() {
    _connectedAddress = null;
    _connectingAddress = null; // Clear connecting state on disconnect
    _connectedDevices.clear(); // Clear connected devices list
    _status = "Disconnected";
    notifyListeners();
  }

  /// Handle real-time A2DP state changes from Android
  void _handleA2dpState(String state, String? address) {
    debugPrint("A2DP State changed: $state for address: $address");
    
    if (state == "connected") {
      if (address != null) {
        _connectedAddress = address;
        _connectingAddress = null; // Clear connecting state when connected
      }
    } else if (state == "disconnected") {
      if (address != null && _connectedAddress == address) {
        _connectedAddress = null;
      }
    } else if (state == "connecting") {
      if (address != null) {
        _connectingAddress = address;
      }
    }

    notifyListeners();
  }

  /// Set the device that is currently connecting
  /// Pass null to clear the connecting state
  void setConnecting(String? address) {
    _connectingAddress = address;
    notifyListeners();
  }

  void _handlePermissionGranted() {
    _status = "Permissions granted";
    notifyListeners();
  }

  void _handlePermissionDenied(dynamic arguments) {
    _status = "Permissions denied: $arguments";
    notifyListeners();
  }

  // Permission handling using permission_handler
  Future<bool> ensurePermissions() async {
    try {
      Map<Permission, PermissionStatus> statuses =
          await [
            Permission.bluetoothScan,
            Permission.bluetoothConnect,
            Permission.locationWhenInUse,
          ].request();

      bool allGranted = statuses.values.every((s) => s.isGranted);

      if (!allGranted) {
        _status = "Bluetooth permissions required";
        notifyListeners();
      }

      return allGranted;
    } catch (e) {
      _status = "Permission error: $e";
      notifyListeners();
      return false;
    }
  }

  Future<List<DemoBluetoothDevice>> getConnectedA2dpDevices() async {
    try {
      final result = await _channel.invokeMethod('getConnectedA2dpDevices');
      if (result is List) {
        debugPrint('====================================================================');
        debugPrint('Connected devices: $result');
        return result
            .map(
              (e) => DemoBluetoothDevice.fromMap(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
    } catch (e) {
      _status = "Error fetching connected devices: $e";
      notifyListeners();
    }
    return [];
  }

  // Scan for devices
  Future<void> scanDevices() async {
    final hasPermissions = await ensurePermissions();
    if (!hasPermissions) return;

    _isScanning = true;
    _status = "Scanning...";
    _pairedDevices.clear();
    _unpairedDevices.clear();
    // Don't clear connected devices during scan as they should persist
    notifyListeners();

    try {
      final result = await _channel.invokeMethod('getBluetoothDevices');
      print('Scan result: $result');
      // Handle immediate result
      if (result is Map) {
        final data = Map<String, dynamic>.from(result);
        _handleDevicesUpdated(data);
      }
      
      // Also explicitly check for currently connected devices
      // This ensures we detect already-connected devices on startup
      try {
        final connectedResult = await _channel.invokeMethod('getConnectedA2dpDevices');
        if (connectedResult is List && connectedResult.isNotEmpty) {
          final connectedList = connectedResult.map((e) => 
            DemoBluetoothDevice.fromMap(Map<String, dynamic>.from(e))
          ).map((device) => DemoBluetoothDevice(
            name: device.name,
            address: device.address,
            isPaired: true,
          )).toList();
          
          if (connectedList.isNotEmpty) {
            _connectedDevices = connectedList;
            _connectedAddress = connectedList.first.address;
            notifyListeners();
          }
        }
      } catch (e) {
        // Ignore errors from getConnectedA2dpDevices - it's optional
        debugPrint('Could not get connected devices: $e');
      }
    } on PlatformException catch (e) {
      _isScanning = false;
      _status = "Scan error: ${e.message}";
      notifyListeners();
    }
  }

  // Connect to A2DP device
  Future<bool> connectA2dp(String address) async {
    try {
      _connectingAddress = address;
      _status = "Connecting to $address...";
      notifyListeners();

      final result = await _channel.invokeMethod('connectA2dp', {
        'address': address,
      });

      if (result == true) {
        _status = "Connection initiated...";
      } else {
        _status = "Connection failed";
        _connectingAddress = null;
      }
      notifyListeners();
      return result == true;
    } on PlatformException catch (e) {
      _status = "Connect error: ${e.message}";
      _connectingAddress = null;
      notifyListeners();
      return false;
    }
  }

  // Disconnect A2DP
  Future<bool> disconnect() async {
    try {
      final result = await _channel.invokeMethod('disconnectA2dp');

      if (result == true) {
        _status = "Disconnected";
        _connectedAddress = null;
        _connectingAddress = null; // Clear connecting state on disconnect
      } else {
        _status = "Disconnect failed";
      }
      notifyListeners();
      return result == true;
    } on PlatformException catch (e) {
      _status = "Disconnect error: ${e.message}";
      notifyListeners();
      return false;
    }
  }

  // Pair device
  Future<bool> pairDevice(String address) async {
    try {
      _status = "Pairing with $address...";
      notifyListeners();

      final result = await _channel.invokeMethod('pairDevice', {
        'address': address,
      });

      if (result == true) {
        _status = "Pairing initiated";
        // Refresh devices after a short delay
        Future.delayed(const Duration(seconds: 2), () => scanDevices());
      } else {
        _status = "Pairing failed";
      }
      notifyListeners();
      return result == true;
    } on PlatformException catch (e) {
      _status = "Pair error: ${e.message}";
      notifyListeners();
      return false;
    }
  }

  // Unpair device
  Future<bool> unpairDevice(String address) async {
    try {
      _status = "Unpairing $address...";
      notifyListeners();

      final result = await _channel.invokeMethod('unpairDevice', {
        'address': address,
      });

      if (result == true) {
        _status = "Unpair requested";
        // Refresh devices after a short delay
        Future.delayed(const Duration(seconds: 1), () => scanDevices());
      } else {
        _status = "Unpair failed";
      }
      notifyListeners();
      return result == true;
    } on PlatformException catch (e) {
      _status = "Unpair error: ${e.message}";
      notifyListeners();
      return false;
    }
  }

  // Clear status
  void clearStatus() {
    _status = "Idle";
    notifyListeners();
  }

  /// Wait for Android to finalize A2DP connection/ready state
  /// After pairing, this waits for the OS to finish processing before connecting
  /// Returns true if device becomes ready within timeout, false otherwise
  Future<bool> waitForA2dpReady(String address) async {
    final completer = Completer<bool>();
    bool isReady = false;

    // Listen for A2DP state changes or check if device is ready
    final sub = a2dpStateStream.listen((event) {
      // After pairing, we're waiting for the OS to finish processing
      // We can proceed when we get any state update (meaning OS has processed the pairing)
      // or specifically when we see the device is ready to connect
      if (!completer.isCompleted) {
        // Check if device is now in paired list (OS has finished pairing)
        final deviceExists = allDevices.any((d) => d.address == address && d.isPaired);
        if (deviceExists) {
          isReady = true;
          completer.complete(true);
        }
      }
    });

    // Also poll the device list periodically to check if pairing completed
    // This handles cases where state stream doesn't fire immediately
    int pollCount = 0;
    final pollInterval = const Duration(milliseconds: 200);
    Timer.periodic(pollInterval, (timer) {
      if (completer.isCompleted) {
        timer.cancel();
        return;
      }
      
      pollCount++;
      final deviceExists = allDevices.any((d) => d.address == address && d.isPaired);
      if (deviceExists) {
        isReady = true;
        completer.complete(true);
        timer.cancel();
      }
      
      // Stop polling after 40 attempts (8 seconds)
      if (pollCount >= 40) {
        timer.cancel();
      }
    });

    // Timeout after 8 seconds
    Future.delayed(const Duration(seconds: 8), () {
      if (!completer.isCompleted) {
        completer.complete(isReady);
      }
    });

    final result = await completer.future;
    sub.cancel();
    return result;
  }

  @override
  void dispose() {
    _a2dpStateController.close();
    super.dispose();
  }
}

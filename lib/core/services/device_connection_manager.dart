import 'package:flutter/material.dart';
import 'native_bluetooth_service.dart';
import '../services/media_player_service.dart';

/// Connection flow state
enum ConnectionFlowState {
  selectingDevice,
  connecting,
  connected,
  playingMedia,
  error,
}

/// Device Connection Manager
/// Handles the flow: Device Selection -> Auto Tab to Content -> Handle device switches
class DeviceConnectionManager extends ChangeNotifier {
  static final DeviceConnectionManager _instance =
      DeviceConnectionManager._internal();
  factory DeviceConnectionManager() => _instance;
  DeviceConnectionManager._internal() {
    _bluetoothService.addListener(_onBluetoothStateChanged);
    _mediaPlayerService.addListener(_onMediaPlayerStateChanged);
  }

  final NativeBluetoothService _bluetoothService = NativeBluetoothService();
  final MediaPlayerService _mediaPlayerService = MediaPlayerService();

  // State
  ConnectionFlowState _flowState = ConnectionFlowState.selectingDevice;
  NativeBluetoothDevice? _selectedDevice;
  bool _shouldAutoNavigateToContent = false;
  String? _errorMessage;

  // Getters
  ConnectionFlowState get flowState => _flowState;
  NativeBluetoothDevice? get selectedDevice => _selectedDevice;
  bool get shouldAutoNavigateToContent => _shouldAutoNavigateToContent;
  String? get errorMessage => _errorMessage;
  NativeBluetoothService get bluetoothService => _bluetoothService;
  bool get isConnected => _bluetoothService.isConnected;
  bool get isBluetoothEnabled => _bluetoothService.isBluetoothEnabled;
  bool get isPlaying => _mediaPlayerService.isPlaying;

  /// Start the device selection process
  Future<void> startDeviceSelection() async {
    _flowState = ConnectionFlowState.selectingDevice;
    _selectedDevice = null;
    _shouldAutoNavigateToContent = false;
    _errorMessage = null;
    notifyListeners();

    // Start scanning for devices
    await _bluetoothService.scanForDevices();
  }

  /// Connect to a device and handle the flow
  Future<bool> connectToDevice(NativeBluetoothDevice device) async {
    try {
      _flowState = ConnectionFlowState.connecting;
      _selectedDevice = device;
      _errorMessage = null;
      notifyListeners();

      // If there's currently playing media, stop it
      if (_mediaPlayerService.isPlaying) {
        await _mediaPlayerService.stop();
      }

      // Connect to the device
      bool success;
      if (device.isPaired) {
        success = await _bluetoothService.connectToDevice(device.address);
      } else {
        // Pair first, then connect
        success = await _bluetoothService.pairDevice(device.address);
        if (success) {
          // Wait a bit for pairing to complete, then connect
          await Future.delayed(const Duration(seconds: 2));
          success = await _bluetoothService.connectToDevice(device.address);
        }
      }

      if (success) {
        _flowState = ConnectionFlowState.connected;
        _shouldAutoNavigateToContent = true;
        notifyListeners();

        // Auto-navigate flag will be consumed by UI
        Future.delayed(const Duration(milliseconds: 500), () {
          _shouldAutoNavigateToContent = false;
          notifyListeners();
        });

        return true;
      } else {
        _flowState = ConnectionFlowState.error;
        _errorMessage =
            _bluetoothService.errorMessage ?? 'Failed to connect to device';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _flowState = ConnectionFlowState.error;
      _errorMessage = 'Connection error: $e';
      notifyListeners();
      return false;
    }
  }

  /// Switch to a different device (stops current streaming)
  Future<bool> switchToDevice(NativeBluetoothDevice newDevice) async {
    // If switching to the same device, do nothing
    if (_selectedDevice?.address == newDevice.address && isConnected) {
      return true;
    }

    // Stop media playback first
    if (_mediaPlayerService.isPlaying) {
      await _mediaPlayerService.stop();
    }

    // Disconnect current device if connected
    if (isConnected) {
      await _bluetoothService.disconnect();
    }

    // Connect to new device
    return await connectToDevice(newDevice);
  }

  /// Disconnect current device
  Future<void> disconnect() async {
    // Stop media playback
    if (_mediaPlayerService.isPlaying) {
      await _mediaPlayerService.stop();
    }

    // Disconnect Bluetooth
    await _bluetoothService.disconnect();

    _flowState = ConnectionFlowState.selectingDevice;
    _selectedDevice = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Handle when media starts playing
  void onMediaStarted() {
    if (_flowState == ConnectionFlowState.connected) {
      _flowState = ConnectionFlowState.playingMedia;
      notifyListeners();
    }
  }

  /// Handle when media stops
  void onMediaStopped() {
    if (_flowState == ConnectionFlowState.playingMedia) {
      _flowState = ConnectionFlowState.connected;
      notifyListeners();
    }
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    _bluetoothService.clearError();
    notifyListeners();
  }

  /// Get status text for UI
  String getStatusText() {
    switch (_flowState) {
      case ConnectionFlowState.selectingDevice:
        return 'Choose an audio device to connect';
      case ConnectionFlowState.connecting:
        return 'Connecting to ${_selectedDevice?.name ?? 'device'}...';
      case ConnectionFlowState.connected:
        return 'Connected to ${_selectedDevice?.name ?? 'device'}';
      case ConnectionFlowState.playingMedia:
        return 'Playing audio on ${_selectedDevice?.name ?? 'device'}';
      case ConnectionFlowState.error:
        return _errorMessage ?? 'Connection error';
    }
  }

  /// Get status color for UI
  Color getStatusColor() {
    switch (_flowState) {
      case ConnectionFlowState.selectingDevice:
        return Colors.grey;
      case ConnectionFlowState.connecting:
        return Colors.orange;
      case ConnectionFlowState.connected:
      case ConnectionFlowState.playingMedia:
        return Colors.green;
      case ConnectionFlowState.error:
        return Colors.red;
    }
  }

  /// Listen to Bluetooth service changes
  void _onBluetoothStateChanged() {
    // Handle connection state changes from native
    final bluetoothState = _bluetoothService.connectionState;

    switch (bluetoothState) {
      case BluetoothConnectionState.connected:
        if (_flowState == ConnectionFlowState.connecting) {
          _flowState = ConnectionFlowState.connected;
          _shouldAutoNavigateToContent = true;
          notifyListeners();
        }
        break;
      case BluetoothConnectionState.disconnected:
        if (_flowState != ConnectionFlowState.selectingDevice) {
          _flowState = ConnectionFlowState.selectingDevice;
          _selectedDevice = null;
          notifyListeners();
        }
        break;
      case BluetoothConnectionState.error:
        _flowState = ConnectionFlowState.error;
        _errorMessage = _bluetoothService.errorMessage;
        notifyListeners();
        break;
      default:
        break;
    }
  }

  /// Listen to media player changes
  void _onMediaPlayerStateChanged() {
    if (_mediaPlayerService.isPlaying &&
        _flowState == ConnectionFlowState.connected) {
      onMediaStarted();
    } else if (!_mediaPlayerService.isPlaying &&
        _flowState == ConnectionFlowState.playingMedia) {
      onMediaStopped();
    }
  }

  @override
  void dispose() {
    _bluetoothService.removeListener(_onBluetoothStateChanged);
    _mediaPlayerService.removeListener(_onMediaPlayerStateChanged);
    super.dispose();
  }
}

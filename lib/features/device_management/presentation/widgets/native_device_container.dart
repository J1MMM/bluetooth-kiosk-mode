import 'package:flutter/material.dart';
import '../../../../core/services/native_bluetooth_service.dart';
import '../../../../core/services/device_connection_manager.dart';

class NativeDeviceContainer extends StatelessWidget {
  final NativeBluetoothDevice device;
  final VoidCallback? onConnect;
  final VoidCallback? onPair;
  final VoidCallback? onUnpair;
  final bool isConnecting;
  final bool isCurrentDevice;

  const NativeDeviceContainer({
    super.key,
    required this.device,
    this.onConnect,
    this.onPair,
    this.onUnpair,
    this.isConnecting = false,
    this.isCurrentDevice = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: isCurrentDevice ? Colors.blue.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrentDevice ? Colors.blue : const Color(0xFFDDDDDD),
          width: isCurrentDevice ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Device icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  isCurrentDevice
                      ? Colors.blue.withOpacity(0.1)
                      : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _getDeviceIcon(),
              color: isCurrentDevice ? Colors.blue : Colors.grey.shade700,
              size: 20,
            ),
          ),

          const SizedBox(width: 12),

          // Device info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        device.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isCurrentDevice
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                          color:
                              isCurrentDevice
                                  ? Colors.blue.shade800
                                  : Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isCurrentDevice) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.check_circle, color: Colors.green, size: 16),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      device.address,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color:
                            device.isPaired
                                ? Colors.green.shade100
                                : Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        device.isPaired ? 'Paired' : 'Available',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                          color:
                              device.isPaired
                                  ? Colors.green.shade700
                                  : Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // Action buttons
          if (isConnecting)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            _buildActionButton(),
        ],
      ),
    );
  }

  Widget _buildActionButton() {
    if (isCurrentDevice) {
      return SizedBox(
        width: 80,
        height: 28,
        child: ElevatedButton(
          onPressed: onUnpair,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red.shade100,
            foregroundColor: Colors.red.shade700,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text('Disconnect', style: TextStyle(fontSize: 9)),
        ),
      );
    }

    if (device.isPaired) {
      return SizedBox(
        width: 70,
        height: 28,
        child: ElevatedButton(
          onPressed: onConnect,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue.shade600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text('Connect', style: TextStyle(fontSize: 9)),
        ),
      );
    } else {
      return SizedBox(
        width: 60,
        height: 28,
        child: ElevatedButton(
          onPressed: onPair,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange.shade600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text('Pair', style: TextStyle(fontSize: 9)),
        ),
      );
    }
  }

  IconData _getDeviceIcon() {
    // You can customize this based on device name or type
    final name = device.name.toLowerCase();
    if (name.contains('sony') ||
        name.contains('soundbar') ||
        name.contains('ht-')) {
      return Icons.speaker_group;
    } else if (name.contains('headphone') || name.contains('earbuds')) {
      return Icons.headphones;
    } else if (name.contains('speaker')) {
      return Icons.speaker;
    } else {
      return Icons.bluetooth;
    }
  }
}

/// Device list with native Bluetooth integration
class NativeDeviceList extends StatelessWidget {
  final DeviceConnectionManager connectionManager = DeviceConnectionManager();

  NativeDeviceList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: connectionManager,
      builder: (context, child) {
        final bluetoothService = connectionManager.bluetoothService;
        final allDevices = bluetoothService.allDevices;
        final connectedDevice = connectionManager.selectedDevice;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status bar (simplified since main status is in connectionContent)
            _buildStatusBar(),

            const SizedBox(height: 16),

            // Scan button
            _buildScanButton(),

            const SizedBox(height: 16),

            // Device list or states
            Expanded(
              child: _buildMainContent(
                bluetoothService,
                allDevices,
                connectedDevice,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMainContent(
    NativeBluetoothService bluetoothService,
    List<NativeBluetoothDevice> allDevices,
    NativeBluetoothDevice? connectedDevice,
  ) {
    if (!bluetoothService.isBluetoothEnabled) {
      return _buildBluetoothDisabledState();
    }

    if (bluetoothService.isScanning) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(strokeWidth: 3),
            SizedBox(height: 16),
            Text(
              'Scanning for audio devices...',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            SizedBox(height: 8),
            Text(
              'Make sure your devices are in pairing mode',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (allDevices.isEmpty) {
      return _buildEmptyState();
    }

    return _buildDeviceList(allDevices, connectedDevice);
  }

  Widget _buildStatusBar() {
    // Only show if there's an error or specific device info needed
    if (connectionManager.errorMessage != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                connectionManager.errorMessage!,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: connectionManager.clearError,
              color: Colors.red,
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildScanButton() {
    final bluetoothService = connectionManager.bluetoothService;

    if (!bluetoothService.isBluetoothEnabled) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => bluetoothService.enableBluetooth(),
          icon: const Icon(Icons.bluetooth_disabled),
          label: const Text('Enable Bluetooth'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange.shade600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed:
            bluetoothService.isScanning
                ? null
                : () => connectionManager.startDeviceSelection(),
        icon: Icon(bluetoothService.isScanning ? Icons.refresh : Icons.search),
        label: Text(
          bluetoothService.isScanning ? 'Scanning...' : 'Scan for Devices',
        ),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _buildBluetoothDisabledState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bluetooth_disabled,
              size: 72,
              color: Colors.orange.shade400,
            ),
            const SizedBox(height: 24),
            Text(
              'Bluetooth is Disabled',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Enable Bluetooth to discover and connect to audio devices',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            // Responsive button layout
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 400;
                if (isWide) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _buildEnableButton()),
                      const SizedBox(width: 12),
                      Flexible(child: _buildRefreshButton()),
                    ],
                  );
                } else {
                  return Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: _buildEnableButton(),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: _buildRefreshButton(),
                      ),
                    ],
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnableButton() {
    return ElevatedButton.icon(
      onPressed: () async {
        await connectionManager.bluetoothService.enableBluetooth();
        // Auto-refresh after enabling
        Future.delayed(const Duration(milliseconds: 1500), () {
          connectionManager.bluetoothService.checkBluetoothEnabled();
        });
      },
      icon: const Icon(Icons.bluetooth),
      label: const Text('Enable Bluetooth'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildRefreshButton() {
    return OutlinedButton.icon(
      onPressed:
          () => connectionManager.bluetoothService.checkBluetoothEnabled(),
      icon: const Icon(Icons.refresh),
      label: const Text('Refresh Status'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bluetooth_searching,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 20),
            Text(
              'No Audio Devices Found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Make sure your audio devices are in pairing mode and nearby, then tap "Scan for Devices" to search again.',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => connectionManager.startDeviceSelection(),
              icon: const Icon(Icons.search),
              label: const Text('Scan Again'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                textStyle: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList(
    List<NativeBluetoothDevice> devices,
    NativeBluetoothDevice? connectedDevice,
  ) {
    // Separate paired and unpaired devices
    final pairedDevices = devices.where((d) => d.isPaired).toList();
    final unpairedDevices = devices.where((d) => !d.isPaired).toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (pairedDevices.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.bluetooth_connected,
                    size: 18,
                    color: Colors.green.shade600,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Paired Audio Devices (${pairedDevices.length})',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ...pairedDevices.map(
              (device) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NativeDeviceContainer(
                  device: device,
                  isCurrentDevice: connectedDevice?.address == device.address,
                  isConnecting:
                      connectionManager.flowState ==
                          ConnectionFlowState.connecting &&
                      connectionManager.selectedDevice?.address ==
                          device.address,
                  onConnect: () => _connectToDevice(device),
                  onUnpair: () => _unpairDevice(device),
                ),
              ),
            ),
            if (unpairedDevices.isNotEmpty) const SizedBox(height: 24),
          ],

          if (unpairedDevices.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.bluetooth_searching,
                    size: 18,
                    color: Colors.blue.shade600,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Available Audio Devices (${unpairedDevices.length})',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ...unpairedDevices.map(
              (device) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NativeDeviceContainer(
                  device: device,
                  isConnecting:
                      connectionManager.flowState ==
                          ConnectionFlowState.connecting &&
                      connectionManager.selectedDevice?.address ==
                          device.address,
                  onPair: () => _pairDevice(device),
                ),
              ),
            ),
          ],

          // Add some bottom padding for better scrolling
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _connectToDevice(NativeBluetoothDevice device) async {
    await connectionManager.connectToDevice(device);
  }

  void _pairDevice(NativeBluetoothDevice device) async {
    await connectionManager.bluetoothService.pairDevice(device.address);
  }

  void _unpairDevice(NativeBluetoothDevice device) async {
    if (connectionManager.selectedDevice?.address == device.address) {
      await connectionManager.disconnect();
    } else {
      await connectionManager.bluetoothService.unpairDevice(device.address);
    }
  }
}

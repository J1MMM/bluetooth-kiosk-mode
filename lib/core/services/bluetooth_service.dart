// import 'dart:convert';
// import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

// class BluetoothService {
//   BluetoothService._();
//   static BluetoothConnection? _connection;

//   static Future<BluetoothService> create() async {
//     final service = BluetoothService._();
//     await service._init();
//     return service;
//   }

//   Future<void> _init() async {
//     await FlutterBluetoothSerial.instance.requestEnable();
//   }

//   /// Scan for paired devices (soundbars will appear here)
//   Future<List<BluetoothDevice>> getPairedDevices() async {
//     return await FlutterBluetoothSerial.instance.getBondedDevices();
//   }

//   /// Connect to a device using MAC address
//   Future<void> connect(String address) async {
//     _connection = await BluetoothConnection.toAddress(address);
//     print('✅ Connected to device: $address');

//     _connection?.input?.listen((data) {
//       print('📥 Incoming Data: ${utf8.decode(data)}');
//     });
//   }

//   /// Send command or text data
//   void send(String message) {
//     _connection?.output.add(utf8.encode(message + "\r\n"));
//     print('📤 Sent: $message');
//   }

//   /// Disconnect
//   Future<void> disconnect() async {
//     await _connection?.close();
//     _connection = null;
//     print('🔌 Disconnected');
//   }

//   bool get isConnected => _connection != null;
// }

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kiosk_mode/kiosk_mode.dart' as kiosk;

/// Service for managing kiosk mode functionality
/// Provides methods to enable/disable kiosk mode and handle kiosk-related features
class KioskService {
  static final KioskService _instance = KioskService._internal();
  factory KioskService() => _instance;
  KioskService._internal();

  static const MethodChannel _hardwareControlChannel =
      MethodChannel('com.example.soudbar_kiosk_app/kiosk_controls');

  bool _isKioskModeEnabled = false;
  bool _isInitialized = false;
  StreamSubscription<kiosk.KioskMode>? _kioskModeSubscription;

  /// Gets the current kiosk mode status
  bool get isKioskModeEnabled => _isKioskModeEnabled;

  /// Gets whether the service has been initialized
  bool get isInitialized => _isInitialized;

  /// Initializes the kiosk service
  /// Should be called during app startup
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Only enable kiosk mode on supported platforms
      if (Platform.isAndroid) {
        // Configure the app for optimal kiosk experience
        await configureKioskExperience();
        await _refreshKioskModeStatus();
        _listenToKioskModeChanges();
        await _setHardwareButtonsBlocked(false);
      }

      _isInitialized = true;
      debugPrint(
        'KioskService initialized. Platform: ${Platform.operatingSystem}',
      );
    } catch (e) {
      debugPrint('Failed to initialize KioskService: $e');
      _isInitialized =
          true; // Mark as initialized even if it failed to prevent retry loops
    }
  }

  /// Checks if kiosk mode is supported on the current device
  Future<bool> isKioskModeSupported() async {
    try {
      if (Platform.isAndroid) {
        return true; // Android generally supports kiosk mode
      } else if (Platform.isIOS) {
        return false; // iOS has limited kiosk mode support
      } else {
        return false; // Desktop platforms don't typically need kiosk mode
      }
    } catch (e) {
      debugPrint('Error checking kiosk mode support: $e');
      return false;
    }
  }

  /// Enables kiosk mode using the kiosk_mode package
  /// This will prevent users from leaving the app on Android
  Future<bool> enableKioskMode() async {
    if (!_isInitialized) {
      await initialize();
    }

    try {
      if (Platform.isAndroid) {
        final didStart = await kiosk.startKioskMode();
        if (didStart) {
          // Configure kiosk experience (immersive mode, orientation, etc)
          await configureKioskExperience();
          _isKioskModeEnabled = true;
          await _setHardwareButtonsBlocked(true);
          debugPrint('Kiosk mode enabled successfully');
          return true;
        } else {
          debugPrint('Kiosk mode start request was denied by the system');
        }
      }
    } catch (e) {
      debugPrint('Failed to enable kiosk mode: $e');
      // For now, just configure immersive experience if kiosk mode fails
      await configureKioskExperience();
      _isKioskModeEnabled = true;
      await _setHardwareButtonsBlocked(true);
      return true;
    }
    await _refreshKioskModeStatus();
    return false;
  }

  /// Disables kiosk mode
  /// This will allow users to leave the app
  Future<bool> disableKioskMode() async {
    if (!_isInitialized) {
      await initialize();
    }

    try {
      if (Platform.isAndroid) {
        await kiosk.stopKioskMode();
        await disableImmersiveMode();
        _isKioskModeEnabled = false;
        await _setHardwareButtonsBlocked(false);
        debugPrint('Kiosk mode disabled successfully');
        return true;
      }
    } catch (e) {
      debugPrint('Failed to disable kiosk mode: $e');
      // Fallback to just disabling immersive mode
      await disableImmersiveMode();
      _isKioskModeEnabled = false;
      await _setHardwareButtonsBlocked(false);
      return true;
    }
    await _refreshKioskModeStatus();
    return false;
  }

  /// Enables immersive mode (hides system UI)
  /// Useful for creating a fullscreen kiosk experience
  Future<void> enableImmersiveMode() async {
    try {
      if (Platform.isAndroid) {
        SystemChrome.setSystemUIOverlayStyle(
          const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
        );
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
    } catch (e) {
      debugPrint('Failed to enable immersive mode: $e');
    }
  }

  /// Disables immersive mode (shows system UI)
  Future<void> disableImmersiveMode() async {
    try {
      if (Platform.isAndroid) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } catch (e) {
      debugPrint('Failed to disable immersive mode: $e');
    }
  }

  /// Configures the app for optimal kiosk experience
  Future<void> configureKioskExperience() async {
    try {
      // Enable immersive mode
      await enableImmersiveMode();

      // Set preferred orientations (landscape for soundbar demo)
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
        DeviceOrientation.portraitUp,
      ]);

      debugPrint('Kiosk experience configured');
    } catch (e) {
      debugPrint('Failed to configure kiosk experience: $e');
    }
  }

  /// Shows a confirmation dialog before enabling kiosk mode
  Future<bool> showKioskModeConfirmation(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Enable Kiosk Mode'),
              content: const Text(
                'This will enable kiosk mode, preventing users from leaving the app. '
                'You can disable kiosk mode later from the admin settings.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Enable'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  /// Shows admin dialog for exiting kiosk mode
  Future<bool> showAdminExitDialog(BuildContext context) async {
    final TextEditingController pinController = TextEditingController();
    const String adminPin = '1234'; // In production, this should be more secure

    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Admin Access'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Enter admin PIN to exit kiosk mode:'),
                  const SizedBox(height: 16),
                  TextField(
                    controller: pinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'Admin PIN',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (pinController.text == adminPin) {
                      Navigator.of(context).pop(true);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invalid PIN')),
                      );
                    }
                  },
                  child: const Text('Exit Kiosk Mode'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  /// Emergency exit from kiosk mode
  /// Should only be used in development or emergency situations
  Future<void> emergencyExit() async {
    try {
      await disableKioskMode();
      await disableImmersiveMode();
      await _setHardwareButtonsBlocked(false);
      debugPrint('Emergency exit from kiosk mode completed');
    } catch (e) {
      debugPrint('Failed to perform emergency exit: $e');
    }
  }

  /// Disposes of the service and cleans up resources
  void dispose() {
    _kioskModeSubscription?.cancel();
    _kioskModeSubscription = null;
    _isInitialized = false;
    _setHardwareButtonsBlocked(false);
    debugPrint('KioskService disposed');
  }

  Future<void> _refreshKioskModeStatus() async {
    if (!Platform.isAndroid) {
      _isKioskModeEnabled = false;
      return;
    }

    try {
      final status = await kiosk.getKioskMode();
      _isKioskModeEnabled = status == kiosk.KioskMode.enabled;
    } catch (e) {
      debugPrint('Failed to refresh kiosk mode status: $e');
    }
  }

  void _listenToKioskModeChanges() {
    if (!Platform.isAndroid) return;

    _kioskModeSubscription?.cancel();
    _kioskModeSubscription = kiosk
        .watchKioskMode(androidQueryPeriod: const Duration(seconds: 2))
        .listen(
      (mode) {
        final isEnabled = mode == kiosk.KioskMode.enabled;
        if (_isKioskModeEnabled != isEnabled) {
          _isKioskModeEnabled = isEnabled;
          debugPrint('Kiosk mode status changed: $_isKioskModeEnabled');
        }
      },
      onError: (error) =>
          debugPrint('Failed to listen to kiosk mode changes: $error'),
    );
  }

  Future<void> _setHardwareButtonsBlocked(bool blocked) async {
    if (!Platform.isAndroid) return;
    try {
      await _hardwareControlChannel.invokeMethod(
        'setHardwareButtonsBlocked',
        {'blocked': blocked},
      );
    } catch (e) {
      debugPrint('Failed to update hardware button state: $e');
    }
  }
}

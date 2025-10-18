import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/core.dart';

/// Large modal popup for admin settings with PIN access
class AdminSettingsModal extends StatefulWidget {
  const AdminSettingsModal({super.key});

  @override
  State<AdminSettingsModal> createState() => _AdminSettingsModalState();

  /// Shows the admin settings modal with PIN verification
  static Future<void> show(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const AdminSettingsModal();
      },
    );
  }
}

class _AdminSettingsModalState extends State<AdminSettingsModal> {
  bool _isPinVerified = false;
  final TextEditingController _pinController = TextEditingController();
  final String _adminPin =
      '1234'; // Mock PIN - in production this should be more secure
  final KioskService _kioskService = KioskService();

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _verifyPin() {
    if (_pinController.text == _adminPin) {
      setState(() {
        _isPinVerified = true;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid PIN. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
      _pinController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(isTablet ? 40 : 20),
      child: Container(
        width: double.infinity,
        height: screenSize.height * (isTablet ? 0.8 : 0.9),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.admin_panel_settings,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Admin Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child:
                  _isPinVerified ? _buildSettingsContent() : _buildPinEntry(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinEntry() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock, size: 80, color: AppColors.primary.withOpacity(0.7)),
          const SizedBox(height: 32),
          const Text(
            'Enter Admin PIN',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Please enter the admin PIN to access settings',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: 200,
            child: TextField(
              controller: _pinController,
              obscureText: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 4,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 8,
              ),
              decoration: const InputDecoration(
                counterText: '',
                border: OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.primary, width: 2),
                ),
                hintText: '••••',
                hintStyle: TextStyle(letterSpacing: 8),
              ),
              onSubmitted: (_) => _verifyPin(),
            ),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                onPressed: _verifyPin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text('Verify', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildKioskModeSection(),
          const SizedBox(height: 32),
          // Placeholder for future settings sections
          _buildPlaceholderSection('Device Management'),
          const SizedBox(height: 32),
          _buildPlaceholderSection('Content Library'),
          const SizedBox(height: 32),
          _buildPlaceholderSection('System Information'),
        ],
      ),
    );
  }

  Widget _buildKioskModeSection() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fullscreen, color: AppColors.primary, size: 28),
                const SizedBox(width: 12),
                const Text(
                  'Kiosk Mode',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Kiosk mode prevents users from leaving the application and provides a locked-down experience ideal for public demonstrations.',
              style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status: ${_kioskService.isKioskModeEnabled ? "Enabled" : "Disabled"}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color:
                              _kioskService.isKioskModeEnabled
                                  ? Colors.green
                                  : Colors.orange,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _kioskService.isKioskModeEnabled
                            ? 'The app is currently in kiosk mode'
                            : 'Kiosk mode is currently disabled',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _kioskService.isKioskModeEnabled,
                  onChanged: (bool value) async {
                    if (value) {
                      final confirmed = await _showKioskModeConfirmation();
                      if (confirmed) {
                        final success = await _kioskService.enableKioskMode();
                        if (success) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Kiosk mode enabled'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      }
                    } else {
                      final confirmed = await _showDisableConfirmation();
                      if (confirmed) {
                        final success = await _kioskService.disableKioskMode();
                        if (success) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Kiosk mode disabled'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }
                      }
                    }
                  },
                  activeColor: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await _kioskService.configureKioskExperience();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Kiosk experience configured'),
                        ),
                      );
                    },
                    child: const Text('Configure Experience'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      await _kioskService.emergencyExit();
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Emergency exit completed'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Emergency Exit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderSection(String title) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Settings for $title will be available in future updates.',
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showKioskModeConfirmation() async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Enable Kiosk Mode'),
              content: const Text(
                'This will enable kiosk mode, preventing users from leaving the app. '
                'You can disable it later using the admin settings.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Enable'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<bool> _showDisableConfirmation() async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Disable Kiosk Mode'),
              content: const Text(
                'This will disable kiosk mode, allowing users to leave the app.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Disable'),
                ),
              ],
            );
          },
        ) ??
        false;
  }
}

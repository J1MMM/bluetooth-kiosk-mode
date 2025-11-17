import 'package:flutter/material.dart';
import '../constants/constants.dart';
import '../../presentation/shared/widgets/tabletWidgets/custom_appbar.dart';
import '../../presentation/shared/widgets/content_navigation.dart';

class MobileLayout extends StatefulWidget {
  final Widget connectionContent;
  final Widget mediaPlayerContent;
  final Widget mediaContent;
  final Widget contentLibraryMenu;
  final int selectedTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback? onScanDevices;
  final bool isScanning;

  const MobileLayout({
    super.key,
    required this.connectionContent,
    required this.mediaPlayerContent,
    required this.mediaContent,
    required this.contentLibraryMenu,
    this.selectedTab = 0,
    required this.onTabChanged,
    this.onScanDevices,
    this.isScanning = false,
  });

  @override
  State<MobileLayout> createState() => _MobileLayoutState();
}

class _MobileLayoutState extends State<MobileLayout> {
  final List<String> _contentTabs = ['Devices', 'Media Library'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingM),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomAppbar(
                title: AppStrings.sonyLogo,
                subTitle: AppStrings.sonyTagline,
              ),
              const SizedBox(height: AppSizes.spaceS),
              Expanded(
                child: Column(
                  children: [
                    // Media Player Section
                    Expanded(
                      flex: 3,
                      child: Container(
                        decoration: AppTheme.cardDecoration,
                        child: widget.mediaPlayerContent,
                      ),
                    ),
                    const SizedBox(height: AppSizes.spaceS),

                    // Content Navigation and Display Section
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: AppTheme.cardDecoration,
                        child: Column(
                          children: [
                            // Navigation Tabs
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSizes.paddingM,
                                vertical: AppSizes.paddingS,
                              ),
                              child: ContentNavigationTabs(
                                selectedIndex: widget.selectedTab,
                                onTabChanged: widget.onTabChanged,
                                tabs: _contentTabs,
                              ),
                            ),
                            const SizedBox(height: AppSizes.spaceS),

                            // Content Display
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: AppSizes.paddingM,
                                  right: AppSizes.paddingM,
                                  bottom: AppSizes.paddingM,
                                ),
                                child: _buildTabContent(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (widget.selectedTab) {
      case 0: // Devices
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bluetooth_rounded,
                  size: AppSizes.iconS,
                ),
                const SizedBox(width: AppSizes.spaceS),
                Expanded(
                  child: Text(
                    'Connected Sony Devices',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                if (widget.onScanDevices != null)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSizes.spaceS),
                    child: SizedBox(
                      height: 32,
                      child: ElevatedButton.icon(
                        onPressed: widget.isScanning ? null : widget.onScanDevices,
                        icon: widget.isScanning
                            ? SizedBox(
                                width: AppSizes.iconS * 0.75,
                                height: AppSizes.iconS * 0.75,
                                child: const CircularProgressIndicator(
                                  strokeWidth: AppSizes.borderMedium,
                                ),
                              )
                            : const Icon(
                                Icons.bluetooth,
                                size: AppSizes.iconS * 0.75,
                              ),
                        label: Text(
                          widget.isScanning ? 'Scanning...' : 'Scan Device',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.paddingM,
                            vertical: AppSizes.paddingS,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSizes.radiusS),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceS),
            Expanded(child: widget.connectionContent),
          ],
        );
      case 1: // Media Library
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            widget.contentLibraryMenu,
            const SizedBox(height: AppSizes.spaceS),
            Expanded(child: widget.mediaContent),
          ],
        );
      default:
        return Container();
    }
  }
}

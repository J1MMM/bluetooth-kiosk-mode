import 'package:flutter/material.dart';
import '../constants/constants.dart';
import 'mobile_layout.dart';
import 'tablet_landscape_layout.dart';
import 'tablet_portrait_layout.dart';

class BaseLayout extends StatelessWidget {
  final Widget connectionContent;
  final Widget mediaPlayerContent;
  final Widget mediaContent;
  final Widget contentLibraryMenu;
  final int selectedTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback? onScanDevices;
  final bool isScanning;

  const BaseLayout({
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
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final bool isTablet = screenWidth > AppSizes.tabletBreakpoint;

    if (isTablet && screenWidth > screenHeight) {
      // Landscape tablet - no tabs needed for tablets, all content visible
      return TabletLandscapeLayout(
        connectionContent: connectionContent,
        mediaPlayerContent: mediaPlayerContent,
        mediaContent: mediaContent,
        contentLibraryMenu: contentLibraryMenu,
        onScanDevices: onScanDevices,
        isScanning: isScanning,
      );
    } else if (isTablet && screenHeight > screenWidth) {
      // Portrait tablet - no tabs needed for tablets, all content visible
      return TabletPortraitLayout(
        connectionContent: connectionContent,
        mediaPlayerContent: mediaPlayerContent,
        mediaContent: mediaContent,
        contentLibraryMenu: contentLibraryMenu,
        selectedTab: selectedTab,
        onTabChanged: onTabChanged,
      );
    } else {
      // Mobile - requires tab navigation
      return MobileLayout(
        connectionContent: connectionContent,
        mediaPlayerContent: mediaPlayerContent,
        mediaContent: mediaContent,
        contentLibraryMenu: contentLibraryMenu,
        selectedTab: selectedTab,
        onTabChanged: onTabChanged,
        onScanDevices: onScanDevices,
        isScanning: isScanning,
      );
    }
  }
}

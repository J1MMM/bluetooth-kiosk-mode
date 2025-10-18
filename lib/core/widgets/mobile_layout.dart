import 'package:flutter/material.dart';
import '../constants/constants.dart';
import '../../presentation/shared/widgets/tabletWidgets/custom_appbar.dart';
import '../../presentation/shared/widgets/content_navigation.dart';

class MobileLayout extends StatefulWidget {
  final Widget connectionContent;
  final Widget mediaPlayerContent;
  final Widget mediaContent;
  final Widget contentLibraryMenu;

  const MobileLayout({
    super.key,
    required this.connectionContent,
    required this.mediaPlayerContent,
    required this.mediaContent,
    required this.contentLibraryMenu,
  });

  @override
  State<MobileLayout> createState() => _MobileLayoutState();
}

class _MobileLayoutState extends State<MobileLayout> {
  int _selectedContentTab = 0;
  final List<String> _contentTabs = ['Devices', 'Media Library'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingXS),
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
                      flex: 4,
                      child: Container(
                        decoration: AppTheme.cardDecoration,
                        child: widget.mediaPlayerContent,
                      ),
                    ),
                    const SizedBox(height: AppSizes.spaceS),

                    // Content Navigation and Display Section
                    Expanded(
                      flex: 3,
                      child: Container(
                        decoration: AppTheme.cardDecoration,
                        child: Column(
                          children: [
                            // Navigation Tabs
                            Padding(
                              padding: const EdgeInsets.all(AppSizes.paddingM),
                              child: ContentNavigationTabs(
                                selectedIndex: _selectedContentTab,
                                onTabChanged: (index) {
                                  setState(() {
                                    _selectedContentTab = index;
                                  });
                                },
                                tabs: _contentTabs,
                              ),
                            ),

                            // Content Display
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSizes.paddingM,
                                  0,
                                  AppSizes.paddingM,
                                  AppSizes.paddingM,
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
    switch (_selectedContentTab) {
      case 0: // Devices
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bluetooth_rounded),
                const SizedBox(width: AppSizes.spaceS),
                Text(
                  'Connected Sony Devices',
                  style: Theme.of(context).textTheme.titleMedium,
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
            Text(
              AppStrings.selectMediaToPlay,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSizes.spaceS),
            Expanded(child: widget.contentLibraryMenu),
            const SizedBox(height: AppSizes.spaceS),
            Expanded(child: widget.mediaContent),
          ],
        );
      default:
        return Container();
    }
  }
}

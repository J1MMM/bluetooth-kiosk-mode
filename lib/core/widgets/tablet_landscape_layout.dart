import 'package:flutter/material.dart';
import '../constants/constants.dart';
import '../../presentation/shared/widgets/tabletWidgets/custom_appbar.dart';
import '../../presentation/shared/widgets/tabletWidgets/custom_footer.dart';

class TabletLandscapeLayout extends StatelessWidget {
  final Widget connectionContent;
  final Widget mediaPlayerContent;
  final Widget mediaContent;
  final Widget contentLibraryMenu;
  final VoidCallback? onScanDevices;
  final bool isScanning;

  const TabletLandscapeLayout({
    super.key,
    required this.connectionContent,
    required this.mediaPlayerContent,
    required this.mediaContent,
    required this.contentLibraryMenu,
    this.onScanDevices,
    this.isScanning = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomAppbar(
                title: AppStrings.sonyLogo,
                subTitle: 'Experience Sony premium audio quality.',
              ),
              SizedBox(height: 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Column(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Color(0xFFDDDDDD),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(10.0),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: EdgeInsets.fromLTRB(0, 0, 0, 10),
                                      child: Row(
                                        children: [
                                          Icon(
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
                                          if (onScanDevices != null)
                                            Padding(
                                              padding: const EdgeInsets.only(left: AppSizes.spaceS),
                                              child: SizedBox(
                                                height: 32,
                                                child: ElevatedButton.icon(
                                                  onPressed: isScanning ? null : onScanDevices,
                                                  icon: isScanning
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
                                                    isScanning ? 'Scanning...' : 'Scan Device',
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
                                    ),
                                    connectionContent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // SizedBox(height: 10),
                          // Container(
                          //   decoration: BoxDecoration(
                          //     color: Colors.white,
                          //     borderRadius: BorderRadius.circular(12),
                          //     border: Border.all(color: Color(0xFFDDDDDD), width: 1),
                          //     boxShadow: [
                          //       BoxShadow(
                          //         color: Colors.black.withOpacity(0.05),
                          //         blurRadius: 10,
                          //         offset: const Offset(0, 4),
                          //       ),
                          //     ],
                          //   ),
                          //   child: mediaPlayerContent,
                          // ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Color(0xFFDDDDDD),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Demo Content Library'),
                              SizedBox(height: 5),
                              contentLibraryMenu,
                              SizedBox(height: AppSizes.spaceS),
                              Expanded(child: mediaContent),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 10),
              CustomFooter(systemStatus: 'System Active'),
            ],
          ),
        ),
      ),
    );
  }
}

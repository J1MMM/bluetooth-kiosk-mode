import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import '../admin_settings_modal.dart';
import 'package:soundbar_kiosk_app/core/constants/constants.dart';

class CustomAppbar extends StatelessWidget {
  final String title;
  final String subTitle;

  const CustomAppbar({super.key, required this.title, required this.subTitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSizes.paddingL,
        vertical: AppSizes.paddingL,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: const Color(0xFFDDDDDD),
          width: AppSizes.borderThin,
        ),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Replace with image from assets/icon/sony_logo.svg
              SvgPicture.asset('assets/icons/sony_logo.svg', height: 24),
              SizedBox(height: AppSizes.spaceXS),
              Text(
                subTitle,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: EdgeInsets.all(AppSizes.paddingS),
            decoration: BoxDecoration(
              border: Border.all(
                color: const Color(0xFFDDDDDD),
                width: AppSizes.borderThin / 2,
              ),
              borderRadius: BorderRadius.circular(AppSizes.radiusS),
            ),
            child: Icon(
              Icons.refresh_rounded,
              color: const Color(0xFF030211),
              size: AppSizes.iconS,
            ),
          ),
          SizedBox(width: AppSizes.spaceS),
          GestureDetector(
            onTap: () => AdminSettingsModal.show(context),
            child: Container(
              padding: EdgeInsets.all(AppSizes.paddingS),
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFFDDDDDD),
                  width: AppSizes.borderThin / 2,
                ),
                borderRadius: BorderRadius.circular(AppSizes.radiusS),
              ),
              child: Icon(
                Icons.settings,
                color: const Color(0xFF030211),
                size: AppSizes.iconS,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

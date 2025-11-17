import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/constants/constants.dart';

class CustomFooter extends StatelessWidget {
  final String systemStatus;

  const CustomFooter({
    super.key,
    required this.systemStatus
    });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingXL,
        vertical: AppSizes.paddingXL,
      ),
      constraints: const BoxConstraints(
        minHeight: 64,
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
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSizes.spaceS),
          Text(
            systemStatus,
            style: const TextStyle(
              color: Color(0xFF030211),
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: AppSizes.spaceM),
          Text(
            'Active Device: Connected Device',
            style: const TextStyle(
              color: Color(0xFF030211),
              fontSize: 10,
            ),
          ),
          const Spacer(),
          Text(
            '© ${DateTime.now().year} Sony Corporation. All rights reserved. - Soundbar Demo v1.0.0',
            style: const TextStyle(
              color: Color(0xFF030211),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
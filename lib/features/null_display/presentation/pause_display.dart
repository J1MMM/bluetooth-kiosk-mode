import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/constants/app_strings.dart';

class PauseDisplay extends StatelessWidget {
  const PauseDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsGeometry.symmetric(vertical: 70.0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.local_movies_rounded,
              size: 80,
              color: Colors.grey[500],
            ),
            Text(
              AppStrings.videoDisplayActive,
              style: TextStyle(fontSize: 20, color: Colors.grey[500]),
            ),
            Text(
              AppStrings.musicPlayerPaused,
              style: TextStyle(fontSize: 15, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}
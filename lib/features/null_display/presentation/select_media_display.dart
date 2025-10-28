import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/constants/app_strings.dart';

class SelectMediaDisplay extends StatelessWidget {
  const SelectMediaDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsGeometry.symmetric(vertical: 80.0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.local_movies_rounded,
                  size: 80,
                  color: Colors.grey[500],
                ),
                SizedBox(width: 10),
                Icon(
                  Icons.music_note_rounded,
                  size: 80,
                  color: Colors.grey[500],
                ),
                SizedBox(width: 10),
                Icon(
                  Icons.voice_chat,
                  size: 80,
                  color: Colors.grey[500],
                ),
              ],
            ),
            SizedBox(height: 10),
            Text(
              AppStrings.selectMediaToPlay,
              style: TextStyle(fontSize: 15, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import '../../../../core/constants/constants.dart';

class ContentLibraryMenu extends StatelessWidget {
  final VoidCallback allContent;
  final VoidCallback movieContent;
  final VoidCallback musicContent;
  final VoidCallback dialogueContent;

  const ContentLibraryMenu({
    required this.allContent,
    required this.movieContent,
    required this.musicContent,
    required this.dialogueContent,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, AppSizes.spaceS),
      child: Row(
        children: [
          SizedBox(
            height: AppSizes.buttonHeight,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusS),
                ),
              ),
              onPressed: allContent,
              child: Text(
                AppStrings.allContent,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceS),
          SizedBox(
            height: AppSizes.buttonHeight,
            child: OutlinedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.background,
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.lightGrey),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: movieContent,
              child: Text("Movies", style: TextStyle(fontSize: 11)),
            ),
          ),
          SizedBox(width: 10),
          SizedBox(
            height: 25,
            child: OutlinedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Color(0xFF030211),
                side: BorderSide(color: Color.fromARGB(255, 226, 226, 226)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: musicContent,
              child: Text("Music", style: TextStyle(fontSize: 11)),
            ),
          ),
          SizedBox(width: 10),
          SizedBox(
            height: 25,
            child: OutlinedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Color(0xFF030211),
                side: BorderSide(color: Color.fromARGB(255, 226, 226, 226)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: dialogueContent,
              child: Text("Dialogue", style: TextStyle(fontSize: 11)),
            ),
          ),
        ],
      ),
    );
  }
}

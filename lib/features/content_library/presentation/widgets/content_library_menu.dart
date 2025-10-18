import 'package:flutter/material.dart';
import '../../../../core/constants/constants.dart';
import '../../domain/entities/media_entity.dart';

class ContentLibraryMenu extends StatelessWidget {
  final VoidCallback allContent;
  final VoidCallback movieContent;
  final VoidCallback musicContent;
  final VoidCallback dialogueContent;
  final MediaType? selectedFilter; // null means "All Content" is selected

  const ContentLibraryMenu({
    required this.allContent,
    required this.movieContent,
    required this.musicContent,
    required this.dialogueContent,
    this.selectedFilter,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, AppSizes.spaceS),
      child: Row(
        children: [
          _buildFilterButton(
            context: context,
            label: AppStrings.allContent,
            onPressed: allContent,
            isSelected: selectedFilter == null,
          ),
          const SizedBox(width: AppSizes.spaceS),
          _buildFilterButton(
            context: context,
            label: AppStrings.movies,
            onPressed: movieContent,
            isSelected: selectedFilter == MediaType.movie,
          ),
          const SizedBox(width: AppSizes.spaceS),
          _buildFilterButton(
            context: context,
            label: AppStrings.music,
            onPressed: musicContent,
            isSelected: selectedFilter == MediaType.music,
          ),
          const SizedBox(width: AppSizes.spaceS),
          _buildFilterButton(
            context: context,
            label: AppStrings.dialogue,
            onPressed: dialogueContent,
            isSelected: selectedFilter == MediaType.dialogue,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton({
    required BuildContext context,
    required String label,
    required VoidCallback onPressed,
    required bool isSelected,
  }) {
    return SizedBox(
      height: AppSizes.buttonHeight,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor:
              isSelected ? AppColors.primary : AppColors.background,
          foregroundColor:
              isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
          side: BorderSide(
            color: isSelected ? AppColors.primary : AppColors.lightGrey,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusS),
          ),
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../core/constants/constants.dart';
import '../../domain/entities/media_entity.dart';

class ContentLibraryMenu extends StatelessWidget {
  final VoidCallback allContent;
  final VoidCallback movieContent;
  final VoidCallback musicContent;
  final MediaType? selectedFilter; // null means "All Content" is selected
  final bool expandButtons; // Controls whether buttons expand to full width

  const ContentLibraryMenu({
    required this.allContent,
    required this.movieContent,
    required this.musicContent,
    this.selectedFilter,
    this.expandButtons = true, // Default to true for backward compatibility
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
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
      ],
    );
  }

  Widget _buildFilterButton({
    required BuildContext context,
    required String label,
    required VoidCallback onPressed,
    required bool isSelected,
  }) {
    // Use more horizontal padding when buttons are not expanded (tablet landscape)
    final horizontalPadding = expandButtons 
        ? AppSizes.paddingS 
        : AppSizes.paddingM;
    
    final button = SizedBox(
      height: AppSizes.buttonHeight + 4,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor:
              isSelected ? AppColors.primary : AppColors.background,
          foregroundColor:
              isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
          side: BorderSide(
            color: isSelected ? AppColors.primary : AppColors.lightGrey,
            width: AppSizes.borderThin,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusS),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: AppSizes.paddingS,
          ),
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );

    if (expandButtons) {
      return Expanded(child: button);
    } else {
      return button;
    }
  }
}

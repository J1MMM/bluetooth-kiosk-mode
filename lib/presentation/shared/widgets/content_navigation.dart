import 'package:flutter/material.dart';

/// Navigation widget for switching between connected devices and media content
class ContentNavigationTabs extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabChanged;
  final List<String> tabs;

  const ContentNavigationTabs({
    super.key,
    required this.selectedIndex,
    required this.onTabChanged,
    required this.tabs,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children:
            tabs.asMap().entries.map((entry) {
              final index = entry.key;
              final title = entry.value;
              final isSelected = index == selectedIndex;

              return Expanded(
                child: GestureDetector(
                  onTap: () => onTabChanged(index),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow:
                          isSelected
                              ? [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                              : null,
                    ),
                    child: Center(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? Colors.black87 : Colors.black54,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
      ),
    );
  }
}

/// Breadcrumb navigation for showing current section
class ContentBreadcrumb extends StatelessWidget {
  final List<String> breadcrumbs;
  final VoidCallback? onBackPressed;

  const ContentBreadcrumb({
    super.key,
    required this.breadcrumbs,
    this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          if (onBackPressed != null)
            IconButton(
              onPressed: onBackPressed,
              icon: const Icon(Icons.arrow_back),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          if (onBackPressed != null) const SizedBox(width: 8),
          Expanded(
            child: Row(
              children:
                  breadcrumbs.asMap().entries.map((entry) {
                    final index = entry.key;
                    final crumb = entry.value;
                    final isLast = index == breadcrumbs.length - 1;

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          crumb,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isLast ? FontWeight.w600 : FontWeight.w400,
                            color: isLast ? Colors.black87 : Colors.black54,
                          ),
                        ),
                        if (!isLast) ...[
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    );
                  }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

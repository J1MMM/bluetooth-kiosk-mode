import 'package:flutter/material.dart';

class MediaContentContainer extends StatelessWidget {
  final String mediaTitle;
  final String mediaDesc;
  final String mediaDuration;
  final IconData mediaIcons;
  final VoidCallback onPressed;
  final IconData buttonIcons;
  final String buttonText;
  final Color bgcolor;
  final Color fgcolor;
  final String chipTitle;
  final IconData chipIcon;
  final Color chipBgColor;
  final Color chipFgColor;
  final bool isLoading;
  final bool hasError;

  const MediaContentContainer({
    required this.mediaTitle,
    required this.mediaDesc,
    required this.mediaDuration,
    required this.mediaIcons,
    required this.onPressed,
    required this.buttonIcons,
    required this.buttonText,
    required this.bgcolor,
    required this.fgcolor,
    required this.chipTitle,
    required this.chipIcon,
    required this.chipBgColor,
    required this.chipFgColor,
    this.isLoading = false,
    this.hasError = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFDDDDDD), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      margin: EdgeInsets.fromLTRB(0, 0, 0, 5),
      padding: EdgeInsets.symmetric(horizontal: 13.0, vertical: 10.0),
      child: Row(
        children: [
          // Media icon container
          Container(
            decoration: BoxDecoration(
              color: Color.fromARGB(255, 226, 226, 226),
              borderRadius: BorderRadius.circular(5),
            ),
            padding: EdgeInsets.all(12.0),
            child: Icon(mediaIcons, size: 20),
          ),
          SizedBox(width: 8),
          // Expanded content area
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Title and chip row
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        mediaTitle,
                        style: TextStyle(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 4.0,
                        vertical: 2.0,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2.0),
                        color: chipBgColor,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(chipIcon, size: 11, color: chipFgColor),
                          SizedBox(width: 3),
                          Text(
                            chipTitle,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: chipFgColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Description
                Text(
                  mediaDesc,
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                  overflow: TextOverflow.ellipsis,
                ),
                // Duration row
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 11,
                      color: Colors.grey,
                    ),
                    SizedBox(width: 3),
                    Text(
                      mediaDuration,
                      style: TextStyle(fontSize: 9, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 8),
          // Action button
          SizedBox(
            width: 70,
            height: 30,
            child: ElevatedButton(
              onPressed: hasError ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: hasError ? Colors.red.shade100 : bgcolor,
                foregroundColor: hasError ? Colors.red.shade700 : fgcolor,
                padding: EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              child:
                  isLoading
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                      : hasError
                      ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline, size: 12),
                          Text(
                            'Error',
                            style: TextStyle(fontSize: 8),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      )
                      : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(buttonIcons, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            buttonText,
                            style: const TextStyle(fontSize: 10),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
            ),
          ),
        ],
      ),
    );
  }
}

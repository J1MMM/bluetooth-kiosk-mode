import 'package:flutter/material.dart';

class AvailableDeviceContainer extends StatelessWidget {
  final String deviceName;
  final String deviceFeat;
  final VoidCallback? onPressed;
  final String connectionButton;
  final Color bgcolor;
  final Color fgcolor;
  final bool isLoading;

  const AvailableDeviceContainer({
    required this.deviceName,
    required this.deviceFeat,
    this.onPressed,
    required this.connectionButton,
    required this.bgcolor,
    required this.fgcolor,
    this.isLoading = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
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
      padding: EdgeInsets.symmetric(horizontal: 15.0, vertical: 5.0),
      child: Row(
        children: [
          Icon(Icons.volume_up_rounded),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  deviceName,
                  style: const TextStyle(fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                Text(
                  deviceFeat,
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),

          /// This aligns the button properly without being pushed off
          SizedBox(
            width: 90,
            height: 25,
            child: Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: isLoading ? null : onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: bgcolor,
                  foregroundColor: fgcolor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 3,
                  ),
                  minimumSize: const Size(90, 25),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  disabledBackgroundColor: bgcolor,
                  disabledForegroundColor: fgcolor,
                ),
                child: SizedBox(
                  width: 90,
                  child: Center(
                    child: isLoading
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(fgcolor),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Connecting...',
                                style: const TextStyle(fontSize: 9),
                              ),
                            ],
                          )
                        : Text(
                            connectionButton,
                            style: const TextStyle(fontSize: 10),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

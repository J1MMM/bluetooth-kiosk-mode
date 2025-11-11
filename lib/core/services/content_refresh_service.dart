import 'package:flutter/foundation.dart';

/// Service to notify when content library should be refreshed
class ContentRefreshService extends ChangeNotifier {
  static final ContentRefreshService _instance = ContentRefreshService._internal();
  factory ContentRefreshService() => _instance;
  ContentRefreshService._internal();

  /// Trigger a content library refresh
  void refresh() {
    notifyListeners();
    debugPrint('ContentRefreshService: Refresh notification sent');
  }
}


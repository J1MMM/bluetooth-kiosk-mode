import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/core.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize kiosk service for optimal demo experience
  final kioskService = KioskService();
  await kioskService.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: AppStrings.appTitle,
      theme: AppTheme.lightTheme,
      routerConfig: AppRouter.router,
    );
  }
}

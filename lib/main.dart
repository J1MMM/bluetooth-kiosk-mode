import 'package:flutter/material.dart';
import 'package:soundbar_kiosk_app/core/core.dart';
import 'package:soundbar_kiosk_app/presentation/screens/player_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppStrings.appTitle,
      theme: AppTheme.lightTheme,
      home: const PlayerScreen(),
    );
  }
}

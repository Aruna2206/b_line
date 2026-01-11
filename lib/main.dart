// lib/main.dart
import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'core/colors.dart';

void main() {
  runApp(const MyApp());
}



final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UCO Management System',
       navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const LoginScreen(), // ← CHANGE: Directly start with LoginScreen
    );
  }

  
}
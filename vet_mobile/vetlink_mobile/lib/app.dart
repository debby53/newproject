import 'package:flutter/material.dart';
import 'core/constants.dart';
import 'screens/splash_screen.dart';

class VetLinkApp extends StatelessWidget {
  const VetLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

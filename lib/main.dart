// lib/main.dart

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

// Import all your providers
import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';

// Import your screens and configuration
import 'package:guriup/firebase_options.dart';
import 'package:guriup/src/features/auth/screens/wrapper.dart';
import 'package:guriup/src/core/theme/app_theme.dart';

Future<void> main() async {
  // Ensure Flutter is initialized before any Firebase operations
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with the current platform's options
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // --- Firebase App Check activation block ---
  await FirebaseAppCheck.instance.activate(
    androidProvider:
        kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
  );
  // --- End of App Check activation block ---

  // Run the main Flutter application, providing necessary ChangeNotifiers
  runApp(
    MultiProvider(
      providers: [
        // --- FIX: Provide the authentication state to the entire app ---
        StreamProvider<User?>(
          create: (context) => FirebaseAuth.instance.authStateChanges(),
          initialData: FirebaseAuth.instance.currentUser,
        ),
        // --- END FIX ---

        ChangeNotifierProvider(create: (context) => ThemeProvider()),
        ChangeNotifierProvider(create: (context) => FilterProvider()),
        ChangeNotifierProvider(create: (context) => FavoriteProvider()),
        ChangeNotifierProvider(create: (context) => NotificationProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Access the ThemeProvider to control the app's theme mode
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false, // Set to false for production
      title: 'GuriUp', // Application title
      // Define light theme using AppTheme
      theme: AppTheme.getThemeData(isDark: false),
      // Define dark theme using AppTheme
      darkTheme: AppTheme.getThemeData(isDark: true),
      // Set the current theme mode based on ThemeProvider
      themeMode: themeProvider.themeMode,
      // The initial screen of the application, which handles authentication routing
      home: const Wrapper(), // Use the unified Wrapper here
    );
  }
}

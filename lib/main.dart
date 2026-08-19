import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/propert/provider/filtertwo.dart';
import 'package:provider/provider.dart';

// --- FINANCE APP IMPORT ---
// Import all your providers
import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';

// ✅ ADDED: Import the new Language Provider
//import 'package:guriup/src/core/localization/language_provider.dart';

// Import your screens and configuration
import 'package:guriup/firebase_options.dart';
import 'package:guriup/src/features/auth/screens/wrapper.dart';
import 'package:guriup/src/core/theme/app_theme.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("Handling a background message: ${message.messageId}");
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hide the red debug error screens globally
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return const SizedBox.shrink(); // Returns an empty invisible box instead of the red error
  };

  // 1. Initialize Firebase (Keep this awaited, it's fast enough)
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 2. Setup Background Handler (Fast)
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // 3. DO NOT AWAIT SUBSCRIPTIONS HERE.
  // Instead, launch the initialization in the background.
  _initFirebaseServices();

  // 4. Launch App Immediately
  runApp(
    MultiProvider(
      providers: [
        StreamProvider<User?>(
          create: (context) => FirebaseAuth.instance.authStateChanges(),
          initialData: FirebaseAuth.instance.currentUser,
        ),
        ChangeNotifierProvider(create: (context) => ThemeProvider()),
        ChangeNotifierProvider(create: (context) => FilterProvider()),
        ChangeNotifierProvider(create: (context) => FavoriteProvider()),
        ChangeNotifierProvider(create: (context) => NotificationProvider()),
    

        // ✅ ADDED: Register the Language Provider here so the whole app can access it
        ChangeNotifierProvider(create: (context) => LanguageProvider()),

        // ✅ ADDED: The Live Wire! Global Subscription state
      ChangeNotifierProvider(create: (context) => SubscriptionProvider()),

        // ✅ Shared location filter — home.dart, hotelsmain.dart, etc. all listen to this
        ChangeNotifierProvider(create: (context) => LocationFilterProvider()),      ],
      child: const MyApp(),
    ),
  );
}

/// New function to handle network tasks without blocking the UI
Future<void> _initFirebaseServices() async {
  try {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // Permissions
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Activations - These can take time, so we do them here
    await FirebaseAppCheck.instance.activate(
      androidProvider:
          kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
    );

    // Topic Subscriptions
    await messaging.subscribeToTopic("new_listings");
    await messaging.subscribeToTopic("new_hotels");
    await messaging.subscribeToTopic("discounts");

    print("Firebase services initialized successfully in background.");
  } catch (e) {
    print("Non-critical initialization error: $e");
    // App continues working even if this fails
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<void> _syncFcmToken(User? user) async {
    if (user == null) return;
    try {
      // --- FIX: Explicitly request permission before getting the token ---
      // This triggers the native iOS/Android 13+ popup asking "Allow Notifications?"
      NotificationSettings settings =
          await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // Only attempt to get the token if they didn't explicitly decline
      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        String? token = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          await ApiService.updateUserProfile({
            'id': user.uid,
            'fcmToken': token,
          });
        }
      } else {
        print("User declined push notifications.");
      }
    } catch (e) {
      print("Error syncing FCM token: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final user = Provider.of<User?>(context);

    // Sync token when user changes
    if (user != null) {
      _syncFcmToken(user);
    }

    // Foreground listener
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null && kDebugMode) {
        print('Foreground Message: ${message.notification!.title}');
      }
    });

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GuriUp',
      theme: AppTheme.getThemeData(isDark: false),
      darkTheme: AppTheme.getThemeData(isDark: true),
      themeMode: themeProvider.themeMode,
      home: const Wrapper(),
    );
  }
}

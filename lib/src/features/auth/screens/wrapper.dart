// lib/src/features/auth/screens/wrapper.dart

import 'dart:async'; // REQUIRED FOR STREAM SUBSCRIPTION
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/core/screens/wel.dart';
import 'package:guriup/src/features/propert/screens/main_container.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Wrapper extends StatefulWidget {
  const Wrapper({super.key});

  @override
  State<Wrapper> createState() => _WrapperState();
}

class _WrapperState extends State<Wrapper> {
  // State to hold whether the welcome screen has been seen
  late Future<bool> _hasSeenWelcomeScreen;

  // Stream to securely listen to auth without blocking the UI build
  StreamSubscription<User?>? _authSubscription;

  // ✅ FIX: Added variable to track the nested Firestore listener to prevent memory leaks
  StreamSubscription<DocumentSnapshot>? _userDocSubscription;

  @override
  void initState() {
    super.initState();
    _hasSeenWelcomeScreen = _checkIfWelcomeSeen();

    // ✅ PROBLEM 2 FIX (Multiple Execution):
    // We listen to Auth state changes OUTSIDE of the build method.
    // This guarantees it only triggers when the user status actually changes.
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _logDailyActivity(user.uid);

        // --- FIX: INSTANT BAN CHECKER ---
        // ✅ PROBLEM 16 FIX: Cancel any existing listener before creating a new one
        _userDocSubscription?.cancel();

        // Listen to their specific user document in real-time
        _userDocSubscription = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots()
            .listen((docSnapshot) async {
          if (docSnapshot.exists) {
            final data = docSnapshot.data();
            // If the admin sets isBanned to true, kick them instantly
            if (data?['isBanned'] == true) {
              await FirebaseAuth.instance.signOut();
            }
          }
        });
      } else {
        // ✅ Clean up listener if user signs out to prevent ghost reads
        _userDocSubscription?.cancel();
        _userDocSubscription = null;
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel(); // Prevent memory leaks
    _userDocSubscription
        ?.cancel(); // ✅ FIX: Prevent nested listener memory leak
    super.dispose();
  }

  // This function checks if the user has seen the welcome screen before.
  Future<bool> _checkIfWelcomeSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('hasSeenWelcomeScreen') ?? false;
  }

  // ====================================================================
  //             DAILY ACTIVITY TRACKER (BILLING TRAP FIXED)
  // ====================================================================
  Future<void> _logDailyActivity(String uid) async {
    final String today = DateTime.now().toIso8601String().split('T').first;

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? lastLoggedDate =
          prefs.getString('lastActivityLogDate_$uid');

      // ✅ PROBLEM 1 FIX (Billing Loop):
      // If the local cache says we already logged them today, STOP immediately.
      // This prevents thousands of wasted Firebase Reads when the app resumes from the background.
      if (lastLoggedDate == today) {
        return;
      }

      final docRef = FirebaseFirestore.instance.collection('users').doc(uid);
      final doc = await docRef.get();
      if (!doc.exists) return;

      List<dynamic> activeDays = doc.data()?['activeDays'] ?? [];

      if (!activeDays.contains(today)) {
        activeDays.add(today);
        await docRef.update({'activeDays': activeDays});
      }

      // Save today's date in local storage so it doesn't run again until tomorrow
      await prefs.setString('lastActivityLogDate_$uid', today);
    } catch (e) {
      debugPrint("Activity log error: $e");
    }
  }
  // ====================================================================

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _hasSeenWelcomeScreen,
      builder: (context, welcomeSnapshot) {
        // 1. Initial Loading for Welcome Screen Check
        if (welcomeSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 2. If Welcome Screen NOT Seen, show it
        if (welcomeSnapshot.hasData && welcomeSnapshot.data == false) {
          return const WelcomeScreen();
        }

        // 3. If Welcome Screen HAS Been Seen...
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            // 3.1. Initial Loading for Firebase Auth Check
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            // 3.2. Error State for Firebase Auth
            if (authSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Text(
                      'An authentication error occurred: ${authSnapshot.error}'),
                ),
              );
            }

            // 3.3. THE UPGRADE: "The Permissive Gatekeeper"
            // The activity tracking has been safely moved to initState.
            // We just need to route the user to the Main Container!
            final User? user = authSnapshot.data;
            if (user == null) {
              print(
                  "DEBUG: User is GUEST. Allowing access to MainContainerScreen.");
            } else {
              print(
                  "DEBUG: User is LOGGED IN (${user.uid}). Allowing access to MainContainerScreen.");
            }

            // DIRECT ACCESS FOR EVERYONE
            return const MainContainerScreen();
          },
        );
      },
    );
  }
}

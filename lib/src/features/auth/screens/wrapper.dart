// lib/src/features/auth/screens/wrapper.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/core/screens/wel.dart'; // Your WelcomeScreen
import 'package:guriup/src/features/auth/screens/signup.dart'; // Your AuthScreen
import 'package:guriup/src/features/propert/screens/main_container.dart'; // Your MainContainerScreen
import 'package:shared_preferences/shared_preferences.dart';

class Wrapper extends StatefulWidget {
  const Wrapper({super.key});

  @override
  State<Wrapper> createState() => _WrapperState();
}

class _WrapperState extends State<Wrapper> {
  // State to hold whether the welcome screen has been seen
  late Future<bool> _hasSeenWelcomeScreen;

  @override
  void initState() {
    super.initState();
    _hasSeenWelcomeScreen = _checkIfWelcomeSeen();
  }

  // This function checks if the user has seen the welcome screen before.
  // It returns TRUE if seen, FALSE if NOT seen (first launch).
  Future<bool> _checkIfWelcomeSeen() async {
    final prefs = await SharedPreferences.getInstance();
    // Returns false if the key doesn't exist (which means it's the first launch).
    return prefs.getBool('hasSeenWelcomeScreen') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    // FutureBuilder to wait for the SharedPreferences check to complete
    return FutureBuilder<bool>(
      future: _hasSeenWelcomeScreen,
      builder: (context, welcomeSnapshot) {
        // 1. Initial Loading for Welcome Screen Check
        if (welcomeSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child:
                  CircularProgressIndicator(), // Show loading while checking SharedPreferences
            ),
          );
        }

        // 2. If Welcome Screen NOT Seen, show it
        if (welcomeSnapshot.hasData && welcomeSnapshot.data == false) {
          return const WelcomeScreen();
        }

        // 3. If Welcome Screen HAS Been Seen (or error/no data, default to auth check),
        //    then proceed to check Firebase Authentication state.
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            // 3.1. Initial Loading for Firebase Auth Check
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child:
                      CircularProgressIndicator(), // Show loading while Firebase checks auth state
                ),
              );
            }

            // 3.2. Error State for Firebase Auth
            if (authSnapshot.hasError) {
              // Handle potential errors during auth state changes (e.g., network issues)
              return Scaffold(
                body: Center(
                  child: Text(
                      'An authentication error occurred: ${authSnapshot.error}'),
                ),
              );
            }

            // 3.3. Data State: Firebase has determined auth state
            final User? user = authSnapshot
                .data; // The authenticated user, or null if not logged in

            if (user == null) {
              // User is NOT logged in, show the authentication screen
              print("DEBUG: User is NOT logged in. Showing AuthScreen.");
              return const AuthScreen(); // Your signup.dart screen
            } else {
              // User IS logged in, show the main content screen
              print(
                  "DEBUG: User IS logged in (${user.uid}). Showing MainContainerScreen.");
              return const MainContainerScreen(); // Your main app content
            }
          },
        );
      },
    );
  }
}

/*/ This file defines the UI for the very first screen the user sees.

import 'dart:async'; // Import this for the Timer.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
// Import the WelcomeScreen we just created.
import 'package:guriup/src/core/screens/wel.dart';

// We change this to a StatefulWidget to use initState for the timer.
class Spl extends StatefulWidget {
  const Spl({super.key});

  @override
  State<Spl> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<Spl> {
  // initState is called once when the widget is first created.
  @override
  void initState() {
    super.initState();
    // This Timer will wait for 3 seconds and then execute the code inside.
    Timer(const Duration(seconds: 3), () {
      // This navigates to the WelcomeScreen, replacing the splash screen so the user can't go back to it.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const WelcomeScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A6868),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.home_work_rounded, size: 120, color: Colors.white),
            const SizedBox(height: 24),
            Text(
              'MyGuri',
              style: GoogleFonts.lexend(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
*/

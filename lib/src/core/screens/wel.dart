// lib/src/core/screens/wel.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
// REMOVED: import 'package:guriup/src/features/auth/screens/signup.dart';
import 'package:guriup/src/features/propert/screens/main_container.dart'; // ADDED: New Destination
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _markWelcomeScreenAsSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenWelcomeScreen', true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const Expanded(
            flex: 1,
            child: AnimatedHeader(),
          ),
          Expanded(
            flex: 1,
            child: _InfoCard(
              markWelcomeScreenAsSeen: _markWelcomeScreenAsSeen,
            ),
          ),
        ],
      ),
    );
  }
}

/// A stateful widget to manage the animation for the header.
class AnimatedHeader extends StatefulWidget {
  const AnimatedHeader({super.key});

  @override
  State<AnimatedHeader> createState() => _AnimatedHeaderState();
}

class _AnimatedHeaderState extends State<AnimatedHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6366F1), Color(0xFF818CF8)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          RotationTransition(
            turns: _controller,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: 'assets/images/house1.png',
                      top: screenHeight * 0.07,
                      scale: screenWidth < 380 ? 0.8 : 1.0,
                      width: screenWidth * 0.28,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: 'assets/images/house2.png',
                      top: screenHeight * 0.12,
                      left: screenWidth * 0.1,
                      scale: screenWidth < 380 ? 0.7 : 0.9,
                      width: screenWidth * 0.26,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: 'assets/images/house3.png',
                      top: screenHeight * 0.25,
                      left: screenWidth * 0.12,
                      scale: screenWidth < 380 ? 0.75 : 0.85,
                      width: screenWidth * 0.25,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: 'assets/images/house4.png',
                      top: screenHeight * 0.11,
                      right: screenWidth * 0.1,
                      scale: screenWidth < 380 ? 0.7 : 0.9,
                      width: screenWidth * 0.26,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: 'assets/images/houser5.png',
                      top: screenHeight * 0.23,
                      right: screenWidth * 0.12,
                      scale: screenWidth < 380 ? 0.8 : 1.0,
                      width: screenWidth * 0.28,
                    ),
                  ],
                );
              },
            ),
          ),
          Positioned(
            bottom: 0,
            child: Image.asset('assets/images/man2.png',
                height: screenHeight * 0.35),
          ),
        ],
      ),
    );
  }
}

/// A stateless widget for the individual houses.
class _FloatingHouse extends StatelessWidget {
  final double animationValue;
  final String imagePath;
  final double? top, left, right;
  final double scale;
  final double? width;

  const _FloatingHouse({
    required this.animationValue,
    required this.imagePath,
    this.top,
    this.left,
    this.right,
    this.scale = 1.0,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final double yOffset = sin(animationValue * 2 * pi) * 10;

    return Positioned(
      top: top,
      left: left,
      right: right,
      child: Transform.translate(
        offset: Offset(0, yOffset),
        child: Transform.rotate(
          angle: -animationValue * 2 * pi,
          child: Transform.scale(
            scale: scale,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(imagePath, width: width ?? 110),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom card with text and the "Get Started" button.
class _InfoCard extends StatelessWidget {
  final Future<void> Function() markWelcomeScreenAsSeen;

  const _InfoCard({
    required this.markWelcomeScreenAsSeen,
  });

  void _showLanguageSelector(BuildContext context) {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false, // Forces user to pick a language
      enableDrag: false,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              "Select Language",
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Choose your preferred language to continue.",
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 28),
            _buildLangTile(ctx, 'en', 'English', '🇺🇸', langProvider, context),
            const SizedBox(height: 16),
            _buildLangTile(ctx, 'so', 'Soomaali', '🇸🇴', langProvider, context),
            SizedBox(height: MediaQuery.of(ctx).padding.bottom + 10),
          ],
        ),
      ),
    );
  }

  Widget _buildLangTile(BuildContext bottomSheetContext, String code, String name,
      String flag, LanguageProvider provider, BuildContext mainContext) {
    return InkWell(
      onTap: () async {
        provider.setLanguage(code);
        await markWelcomeScreenAsSeen(); // Mark seen ONLY after choosing
        
        if (mainContext.mounted) {
          Navigator.pop(bottomSheetContext); // Dismiss Sheet
          Navigator.of(mainContext).pushReplacement(
            MaterialPageRoute(builder: (context) => const MainContainerScreen()),
          );
        }
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
        decoration: BoxDecoration(
          color: const Color(0xFF6366F1).withOpacity(0.08),
          border: Border.all(
              color: const Color(0xFF6366F1).withOpacity(0.5), width: 1.5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                name,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF6366F1),
                ),
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                color: Color(0xFF6366F1), size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    final double titleFontSize =
        screenWidth < 360 ? 24 : (screenWidth < 400 ? 28 : 32);
    final double bodyFontSize =
        screenWidth < 360 ? 14 : (screenWidth < 400 ? 15 : 16);
    final double buttonFontSize = screenWidth < 360 ? 16 : 18;
    final double buttonVerticalPadding = screenWidth < 360 ? 14 : 18;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        screenWidth * 0.08,
        screenWidth * 0.10,
        screenWidth * 0.08,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Your Journey to the Perfect Space Starts Here",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: titleFontSize,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                  height: 1.2),
            ),
            SizedBox(height: screenHeight * 0.02),
            Text(
              "Discover exquisite properties and comfortable stays tailored to your desires, anywhere in the world. Your dream home or ideal hotel is just a tap away.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: bodyFontSize,
                  color: Colors.grey.shade600,
                  height: 1.5),
            ),
            SizedBox(height: screenHeight * 0.05),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  // --- SHOW LANGUAGE SELECTION SHEET INSTEAD OF AUTO-ROUTING ---
                  _showLanguageSelector(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  padding:
                      EdgeInsets.symmetric(vertical: buttonVerticalPadding),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Get Started',
                      style: GoogleFonts.poppins(
                          fontSize: buttonFontSize,
                          fontWeight: FontWeight.w600,
                          color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white, size: 22),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
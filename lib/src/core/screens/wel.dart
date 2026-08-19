// lib/src/core/screens/wel.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/propert/screens/main_container.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

/// Data model for our onboarding slides
class OnboardingSlide {
  final String title;
  final String description;
  final List<String> images;
  final String characterImage;

  OnboardingSlide({
    required this.title,
    required this.description,
    required this.images,
    required this.characterImage,
  });
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  // The 3 pillars of the application
  final List<OnboardingSlide> _slides = [
    OnboardingSlide(
      title: "Your Journey to the Perfect Space",
      description:
          "Discover exquisite properties tailored to your desires. From luxurious villas to cozy apartments, find a place that truly feels like home.",
      images: [
        'assets/images/house1.png',
        'assets/images/house2.png',
        'assets/images/house3.png',
        'assets/images/house4.png',
        'assets/images/houser5.png',
      ],
      characterImage: 'assets/images/man1.png',
    ),
    OnboardingSlide(
      title: "Experience Ultimate Comfort",
      description:
          "Book premium hotels and comfortable stays worldwide. Enjoy seamless reservations and top-tier amenities for your perfect getaway.",
      images: [
        'assets/images/hotel1.jpg',
        'assets/images/hotel2.jpg',
        'assets/images/hotel3.jpg',
        'assets/images/hotel4.jpg',
        'assets/images/hotel5.jpg',
      ],
      characterImage: 'assets/images/man2.png',
    ),
    OnboardingSlide(
      title: "Explore Breathtaking Destinations",
      description:
          "Uncover hidden gems and popular landmarks. Let us guide you through unforgettable tours and the city's most beloved cultural experiences.",
      images: [
        'assets/images/place1.jpg',
        'assets/images/place2.jpg',
        'assets/images/place3.jpg',
        'assets/images/place4.jpg',
        'assets/images/place5.jpg',
      ],
      characterImage: 'assets/images/man3.png',
    ),
  ];

  Future<void> _markWelcomeScreenAsSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenWelcomeScreen', true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // White icons for Android
        statusBarBrightness: Brightness.dark, // White icons for iOS
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            Expanded(
              flex: 5,
              // Wrapper to detect swipes on the top animation area
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: (details) {
                  // Detect left or right swipe
                  if (details.primaryVelocity == null) return;
                  if (details.primaryVelocity! < 0) {
                    // Swiped Left -> Go to Next Page
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                    );
                  } else if (details.primaryVelocity! > 0) {
                    // Swiped Right -> Go to Previous Page
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                    );
                  }
                },
                child: AnimatedHeader(
                  currentImages: _slides[_currentIndex].images,
                  currentCharacter: _slides[_currentIndex].characterImage,
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: _InfoCard(
                slides: _slides,
                pageController: _pageController,
                currentIndex: _currentIndex,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                markWelcomeScreenAsSeen: _markWelcomeScreenAsSeen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stateful widget to manage the animation for the header.
class AnimatedHeader extends StatefulWidget {
  final List<String> currentImages;
  final String currentCharacter;

  const AnimatedHeader({
    super.key,
    required this.currentImages,
    required this.currentCharacter,
  });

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
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor,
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
                      imagePath: widget.currentImages[0],
                      top: screenHeight * 0.07,
                      scale: screenWidth < 380 ? 0.8 : 1.0,
                      width: screenWidth * 0.28,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: widget.currentImages[1],
                      top: screenHeight * 0.12,
                      left: screenWidth * 0.1,
                      scale: screenWidth < 380 ? 0.7 : 0.9,
                      width: screenWidth * 0.26,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: widget.currentImages[2],
                      top: screenHeight * 0.25,
                      left: screenWidth * 0.12,
                      scale: screenWidth < 380 ? 0.75 : 0.85,
                      width: screenWidth * 0.25,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: widget.currentImages[3],
                      top: screenHeight * 0.11,
                      right: screenWidth * 0.1,
                      scale: screenWidth < 380 ? 0.7 : 0.9,
                      width: screenWidth * 0.26,
                    ),
                    _FloatingHouse(
                      animationValue: _controller.value,
                      imagePath: widget.currentImages[4],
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(opacity: animation, child: child);
              },
              child: Image.asset(
                widget.currentCharacter,
                key: ValueKey<String>(widget.currentCharacter),
                height: screenHeight * 0.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A stateless widget for the individual floating assets.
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
                // AnimatedSwitcher creates a beautiful cross-fade when swiping pages
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 600),
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: Image.asset(
                    imagePath,
                    key: ValueKey<String>(imagePath), // Key is required for AnimatedSwitcher
                    width: width ?? 110,
                    fit: BoxFit.cover, // Ensures images fit nicely in their box
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom card with the swipeable text, dots, and the "Get Started" button.
class _InfoCard extends StatelessWidget {
  final List<OnboardingSlide> slides;
  final PageController pageController;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;
  final Future<void> Function() markWelcomeScreenAsSeen;

  const _InfoCard({
    required this.slides,
    required this.pageController,
    required this.currentIndex,
    required this.onPageChanged,
    required this.markWelcomeScreenAsSeen,
  });

  void _showLanguageSelector(BuildContext context) {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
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
        await markWelcomeScreenAsSeen();

        if (mainContext.mounted) {
          Navigator.pop(bottomSheetContext);
          Navigator.of(mainContext).pushReplacement(
            MaterialPageRoute(builder: (context) => const MainContainerScreen()),
          );
        }
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
        decoration: BoxDecoration(
          color: Theme.of(mainContext).primaryColor.withOpacity(0.08),
          border: Border.all(
              color: Theme.of(mainContext).primaryColor.withOpacity(0.5), width: 1.5),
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
                  color: Theme.of(mainContext).primaryColor,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                color: Theme.of(mainContext).primaryColor, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    final double titleFontSize =
        screenWidth < 360 ? 22 : (screenWidth < 400 ? 24 : 26);
    final double bodyFontSize =
        screenWidth < 360 ? 13 : (screenWidth < 400 ? 14 : 15);
    final double buttonFontSize = screenWidth < 360 ? 16 : 18;
    final double buttonVerticalPadding = screenWidth < 360 ? 14 : 18;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        screenWidth * 0.08,
        20, // Top padding
        screenWidth * 0.08,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: Column(
        children: [
          // The swipeable text area
          Expanded(
            child: PageView.builder(
              controller: pageController,
              onPageChanged: onPageChanged,
              itemCount: slides.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        slides[index].title,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F2937),
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        slides[index].description,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: bodyFontSize,
                          color: Colors.grey.shade600,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          
          // The 3 animated dots - now fully clickable
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              slides.length,
              (index) => GestureDetector(
                onTap: () {
                  pageController.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                  );
                },
                child: Padding(
                  // Added transparent padding to increase the clickable area around the dot
                  padding: const EdgeInsets.all(8.0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 8,
                    width: currentIndex == index ? 24 : 8,
                    decoration: BoxDecoration(
                      color: currentIndex == index
                          ? Theme.of(context).primaryColor
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 22),
          
          // The stationary "Get Started" button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                _showLanguageSelector(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                padding: EdgeInsets.symmetric(vertical: buttonVerticalPadding),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Get Started',
                    style: GoogleFonts.poppins(
                      fontSize: buttonFontSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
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
    );
  }
}
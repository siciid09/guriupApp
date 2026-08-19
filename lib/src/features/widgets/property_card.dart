// lib/src/features/widgets/property_card.dart

import 'dart:ui'; // ✅ ADDED for Glassmorphism
import 'package:flutter/material.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:guriup/src/features/auth/screens/signup.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math' as math;

class PropertyCard extends StatelessWidget {
  final Property property;
  const PropertyCard({super.key, required this.property});

  void _showGuestLoginSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor, // ✅ MODERNIZED DYNAMIC BG
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[700] : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_outline_rounded,
                size: 40,
                color: theme.primaryColor,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Login Required",
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Sign in to save this property to your favorites.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 14),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 4,
                  shadowColor: theme.primaryColor.withOpacity(0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                  );
                },
                child: Text(
                  "Login / Sign Up",
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                "Cancel",
                style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final bool isRented = property.status.toLowerCase() == 'rented_out' ||
        property.status.toLowerCase() == 'rented';
    final bool hasValidDiscount = property.hasValidDiscount;

    return FutureBuilder<Map<String, dynamic>?>(
      future: ApiService.getAgent(property.agentId).then((agentData) async {
        if (agentData != null && agentData['agent'] != null) {
          return agentData['agent'] as Map<String, dynamic>;
        }
        return await ApiService.getUserProfile(property.agentId);
      }),
      builder: (context, snapshot) {
        bool isPro = property.isPro;
        String displayAgentName = property.agentName;

        if (snapshot.hasData && snapshot.data != null) {
          final liveData = snapshot.data!;
          final livePlan =
              (liveData['planTier'] ?? 'free').toString().toLowerCase();

          final isPremium = livePlan != 'free';
          final isLiveManuallyVerified = liveData['isVerified'] == true ||
              liveData['agentVerified'] == true;

          isPro = isPremium || isLiveManuallyVerified;
          displayAgentName = liveData['businessName'] ??
              liveData['agencyName'] ??
              liveData['name'] ??
              property.agentName;
        }

        final bool showWatermark = !isPro;

        return GestureDetector(
          onTap: () {
            if (isRented) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => PropertyDetailScreen(property: property),
              ),
            );
          },
          child: Container(
            width: double.infinity, 
            height: 350, // ✅ Increased height to safely fit the stacked price and CTA button
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(24), // ✅ Modern Apple radius
              border: isPro
                  ? Border.all(color: theme.primaryColor.withOpacity(0.5), width: 1.5)
                  : Border.all(color: isDarkMode ? Colors.white10 : Colors.black.withOpacity(0.05), width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: isPro
                      ? theme.primaryColor.withOpacity(0.15)
                      : (isDarkMode ? Colors.transparent : Colors.black.withOpacity(0.04)),
                  blurRadius: isPro ? 15 : 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- TOP IMAGE SECTION ---
                Stack(
                  children: [
                    Hero(
                      tag: 'image_${property.id}_${math.Random().nextInt(10000)}',
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                        child: SizedBox(
                          height: 135, // ✅ Slightly taller for elegance
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: property.images.isNotEmpty
                                    ? property.images.first
                                    : 'https://placehold.co/600x400/grey/white?text=No+Image',
                                fit: BoxFit.cover,
                                memCacheWidth: 400, // Optimized
                              ),
                              // ✅ Gradient overlay for text readability
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.black.withOpacity(0.4),
                                      Colors.transparent,
                                      Colors.black.withOpacity(0.6),
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                ),
                              ),
                              if (showWatermark)
                                Center(
                                  child: Transform.rotate(
                                    angle: -math.pi / 4,
                                    child: Text(
                                      "GuriUp.com",
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white.withOpacity(0.27),
                                        letterSpacing: 2,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ✅ GLASSMORPHISM FEATURED TAG
                    Positioned(
                      top: 10,
                      left: 10,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPro ? theme.primaryColor.withOpacity(0.85) : Colors.black.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white.withOpacity(0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isPro) ...[
                                  const Icon(Icons.star_rounded, color: Colors.white, size: 10),
                                  const SizedBox(width: 2),
                                ],
                                Text(
                                  isPro ? "FEATURED" : "UNVERIFIED",
                                  style: GoogleFonts.poppins(
                                    fontSize: 8, 
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: isPro ? 1.0 : 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ✅ GLASSMORPHISM RENT / SALE & TYPE TAG
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.6),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                                ),
                                child: Text(
                                  property.isForSale ? 'FOR SALE' : 'FOR RENT',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 8, 
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                                ),
                                child: Text(
                                  property.type.toUpperCase(),
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 8, 
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ✅ GLASSMORPHISM FAVORITE BUTTON
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Consumer<FavoriteProvider>(
                        builder: (context, favoriteProvider, child) {
                          final isFavorited = favoriteProvider.isFavorited(property.id);
                          return GestureDetector(
                            onTap: () {
                              final user = FirebaseAuth.instance.currentUser;
                              if (user == null) {
                                _showGuestLoginSheet(context);
                              } else {
                                favoriteProvider.toggleFavorite(property.id);
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.85),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withOpacity(0.5)),
                                  ),
                                  child: Icon(
                                    isFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: isFavorited ? Colors.red : theme.primaryColor,
                                    size: 16, 
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                // --- BOTTOM INFO SECTION (BREATHABLE DESIGN) ---
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), 
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Title & Location
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              property.title,
                              style: GoogleFonts.poppins(
                                color: textColor, 
                                fontWeight: FontWeight.bold,
                                fontSize: 14, 
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(Icons.location_on_rounded, color: Colors.grey[500], size: 12),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    "${property.area}, ${property.city}",
                                    style: GoogleFonts.poppins(
                                      color: Colors.grey[500],
                                      fontSize: 11, 
                                      fontWeight: FontWeight.w500
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        // ✅ MODERN FEATURE PILLS
                        Row(
                          children: property.featuresForUI.take(2).map((feature) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(feature['icon'], size: 12, color: theme.primaryColor),
                                    const SizedBox(width: 4),
                                    Text(
                                      feature['label'],
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        color: textColor, 
                                        fontWeight: FontWeight.w500
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        // Agent Info
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 9, 
                              backgroundColor: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                              backgroundImage: (property.agentPhoto != null && property.agentPhoto!.trim().isNotEmpty)
                                  ? NetworkImage(property.agentPhoto!)
                                  : null,
                              child: (property.agentPhoto == null || property.agentPhoto!.trim().isEmpty)
                                  ? Icon(Icons.person, size: 10, color: Colors.grey[500])
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                displayAgentName,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10, 
                                  color: textColor, 
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (isPro)
                              const Icon(Icons.verified, size: 12, color: Colors.blue),
                          ],
                        ),

                        // ✅ COMPACT PRICE & BUTTON (STACKED VERTICALLY)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Price Section
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                property.displayPrice.replaceAll('/ night', '').replaceAll('/ mo', ''),
                                style: GoogleFonts.poppins(
                                  color: theme.primaryColor,
                                  fontSize: 15, // Smaller font as requested
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                ),
                              ),
                            ),
                            if (hasValidDiscount)
                              Text(
                                property.originalPriceDisplay,
                                style: GoogleFonts.poppins(
                                  fontSize: 10, 
                                  decoration: TextDecoration.lineThrough,
                                  color: Colors.grey[500],
                                  height: 1.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            const SizedBox(height: 6),
                            
                            // Button Section (Moved below price, smaller width)
                            if (isRented)
                              Container(
                                width: 90, // Keeping it small (~30%)
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Rented',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                    fontSize: 10,
                                  ),
                                ),
                              )
                            else
                              SizedBox(
                                width: 90, // Small width (~30% relative)
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => PropertyDetailScreen(property: property),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.primaryColor,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), // Modern Soft Corners
                                    padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 6), 
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    property.isForSale
                                        ? context.tr('buy') ?? 'Buy'
                                        : context.tr('rent') ?? 'Rent',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 11, 
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
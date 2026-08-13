// lib/src/features/widgets/latest_property_card.dart

import 'dart:ui'; // ✅ ADDED for Glassmorphism Effects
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

class LatestPropertyCard extends StatelessWidget {
  final Property property;
  const LatestPropertyCard({super.key, required this.property});

  void _showGuestLoginSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor, // ✅ DYNAMIC BACKGROUND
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
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.lock_outline_rounded,
                  size: 40, color: theme.primaryColor),
            ),
            const SizedBox(height: 20),
            Text("Login Required",
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)), // ✅ DYNAMIC TEXT
            const SizedBox(height: 8),
            Text("Sign in to save this property to your favorites.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 14)),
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
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()));
                },
                child: Text("Login / Sign Up",
                    style: GoogleFonts.poppins(
                        color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("Cancel",
                  style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.bold)),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // ✅ PROPER DARK MODE HANDLING
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    final bool isRented = property.status == 'rented_out';
    final bool hasValidDiscount = property.hasValidDiscount;

    // ✅ REPLACED: Fetching agent strictly via Supabase API
    return FutureBuilder<Map<String, dynamic>?>(
      future: ApiService.getAgent(property.agentId),
      builder: (context, snapshot) {
        bool isPro = property.isPro;
        String displayAgentName = property.agentName;

        if (snapshot.hasData && snapshot.data != null) {
          final liveData = snapshot.data!;
          final livePlan = (liveData['planTier'] ?? 'free').toString().toLowerCase();

          final isPremium = livePlan != 'free';
          final isLiveManuallyVerified = liveData['isVerified'] == true || liveData['agentVerified'] == true;

          isPro = isPremium || isLiveManuallyVerified;
          displayAgentName = liveData['agencyName'] ?? liveData['businessName'] ?? liveData['name'] ?? property.agentName;
        }

        return GestureDetector(
          onTap: () {
            if (isRented) return;
            Navigator.of(context).push(MaterialPageRoute(
              builder: (context) => PropertyDetailScreen(property: property),
            ));
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(24), // ✅ Modern large radius
              border: isPro
                  ? Border.all(color: theme.primaryColor.withOpacity(0.5), width: 1.5)
                  : Border.all(color: isDarkMode ? Colors.white10 : Colors.black.withOpacity(0.05), width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: isPro
                      ? theme.primaryColor.withOpacity(0.15)
                      : (isDarkMode
                          ? Colors.transparent
                          : Colors.black.withOpacity(0.04)),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- TOP SECTION: IMAGE ---
                Stack(
                  children: [
                    Hero(
                      tag: 'latest_img_${property.id}_${math.Random().nextInt(10000)}',
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                        child: SizedBox(
                          height: 120, // ✅ Optimized for grid
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: property.images.isNotEmpty
                                    ? property.images.first
                                    : 'https://placehold.co/600x400/grey/white?text=No+Image',
                                fit: BoxFit.cover,
                                memCacheWidth: 600,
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
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ✅ SUPER MODERN FEATURED TAG
                    if (isPro)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white.withOpacity(0.2)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, color: Colors.white, size: 10),
                                  const SizedBox(width: 4),
                                  Text(
                                    "FEATURED",
                                    style: GoogleFonts.poppins(
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // ✅ SUPER MODERN FOR RENT / SALE TAG
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white.withOpacity(0.2)),
                            ),
                            child: Text(
                              property.isForSale ? 'FOR SALE' : 'FOR RENT',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ✅ SUPER MODERN FAVORITE BUTTON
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

                // --- BOTTOM SECTION: INFO ---
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Type & Title
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              property.type.toUpperCase(),
                              style: GoogleFonts.poppins(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 9,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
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
                            const SizedBox(height: 4),
                            // Location
                            Row(
                              children: [
                                Icon(Icons.location_on_rounded, color: subTextColor, size: 12),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    "${property.area}, ${property.city}",
                                    style: GoogleFonts.poppins(
                                      color: subTextColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        // ✅ MODERN FEATURE PILLS
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 6.0,
                          children: property.featuresForUI.take(2).map((feature) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(feature['icon'], size: 12, color: theme.primaryColor),
                                  const SizedBox(width: 4),
                                  Text(feature['label'],
                                      style: GoogleFonts.poppins(fontSize: 10, color: textColor, fontWeight: FontWeight.w500)),
                                ],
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
                                  ? Icon(Icons.person, size: 10, color: subTextColor)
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
                              const Icon(Icons.verified, size: 12, color: Colors.blue)
                          ],
                        ),

                        // Price & Button
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                property.displayPrice.replaceAll('/ night', '').replaceAll('/ mo', ''),
                                style: GoogleFonts.poppins(
                                  color: theme.primaryColor,
                                  fontSize: 18, 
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
                                  color: subTextColor,
                                  height: 1.2,
                                ),
                              ),
                            const SizedBox(height: 8),
                            if (isRented)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text('Rented',
                                    style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                        fontSize: 12)),
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.of(context).push(MaterialPageRoute(
                                      builder: (context) => PropertyDetailScreen(property: property),
                                    ));
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.primaryColor,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), // ✅ Modern Soft Corners
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    property.isForSale
                                        ? context.tr('buy') ?? 'Buy'
                                        : context.tr('rent') ?? 'Rent',
                                    style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5),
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
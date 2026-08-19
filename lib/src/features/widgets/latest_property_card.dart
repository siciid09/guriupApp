// lib/src/features/widgets/latest_property_card.dart

import 'dart:ui';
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
      isScrollControlled: true,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 24),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor.withOpacity(0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(top: BorderSide(color: Colors.white.withOpacity(0.2), width: 1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 6,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(10)
                )
              ),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: theme.primaryColor.withOpacity(0.2),
                      blurRadius: 20,
                      spreadRadius: -5,
                    )
                  ]
                ),
                child: Icon(Icons.lock_outline_rounded, size: 42, color: theme.primaryColor),
              ),
              const SizedBox(height: 24),
              Text(
                "Login Required",
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                  letterSpacing: -0.5,
                )
              ),
              const SizedBox(height: 8),
              Text(
                "Sign in to save this property to your favorites and access more features.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 14, height: 1.5)
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 8,
                    shadowColor: theme.primaryColor.withOpacity(0.4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
                  },
                  child: Text(
                    "Login / Sign Up",
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  "Cancel",
                  style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.bold)
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    final bool isRented = property.status == 'rented_out';
    final bool hasValidDiscount = property.hasValidDiscount;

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

        // ✅ LAYOUT BUILDER FOR ULTIMATE RESPONSIVENESS
        return LayoutBuilder(
          builder: (context, constraints) {
            // Check if card is inside a bounded height (Grid) or unbounded (List)
            final bool isConstrained = constraints.maxHeight != double.infinity;
            
            Widget imageSection = Container(
              padding: const EdgeInsets.all(5), // ✨ Creates the gap/space between the blue stroke and the image!
              decoration: BoxDecoration(
                color: theme.cardColor, // Ensures the gap is the card's background color
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.blue, 
                  width: 2.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19), // Adjusted to fit perfectly inside the new gap
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'latest_img_${property.id}_${math.Random().nextInt(10000)}',
                      child: CachedNetworkImage(
                        imageUrl: property.images.isNotEmpty
                            ? property.images.first
                            : 'https://placehold.co/600x400/grey/white?text=No+Image',
                        fit: BoxFit.cover,
                        memCacheWidth: 600,
                      ),
                    ),
                    // Smooth gradient overlay
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.5),
                            Colors.transparent,
                            Colors.black.withOpacity(0.7),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    
                    // FEATURED TAG
                    if (isPro)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white.withOpacity(0.3)),
                                boxShadow: [
                                  BoxShadow(color: theme.primaryColor.withOpacity(0.5), blurRadius: 8, spreadRadius: -2)
                                ]
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, color: Colors.white, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    "FEATURED",
                                    style: GoogleFonts.poppins(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // FOR RENT / SALE & TYPE TAG
                    Positioned(
                      bottom: 12,
                      left: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                                ),
                                child: Text(
                                  property.isForSale ? 'FOR SALE' : 'FOR RENT',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                                ),
                                child: Text(
                                  property.type.toUpperCase(),
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // FAVORITE BUTTON
                    Positioned(
                      top: 12,
                      right: 12,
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
                              borderRadius: BorderRadius.circular(24),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isFavorited ? Colors.white : Colors.white.withOpacity(0.2),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withOpacity(0.4)),
                                  ),
                                  child: Icon(
                                    isFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: isFavorited ? Colors.red : Colors.white,
                                    size: 18,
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
              ),
            );

            Widget infoSection = Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: isConstrained ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
                mainAxisSize: isConstrained ? MainAxisSize.max : MainAxisSize.min,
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
                          fontSize: 15,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.location_on_rounded, color: subTextColor, size: 13),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              "${property.area}, ${property.city}",
                              style: GoogleFonts.poppins(
                                color: subTextColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w500
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  
                  if (!isConstrained) const SizedBox(height: 10),

                  // FEATURE PILLS
                  Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: property.featuresForUI.take(2).map((feature) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDarkMode ? Colors.white.withOpacity(0.05) : theme.primaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(feature['icon'], size: 12, color: theme.primaryColor),
                            const SizedBox(width: 6),
                            Text(feature['label'],
                                style: GoogleFonts.poppins(fontSize: 10, color: textColor, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),

                  if (!isConstrained) const SizedBox(height: 10),

                  // AGENT INFO
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                        backgroundImage: (property.agentPhoto != null && property.agentPhoto!.trim().isNotEmpty)
                            ? NetworkImage(property.agentPhoto!)
                            : null,
                        child: (property.agentPhoto == null || property.agentPhoto!.trim().isEmpty)
                            ? Icon(Icons.person, size: 14, color: subTextColor)
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          displayAgentName,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                            color: textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (isPro) const Icon(Icons.verified, size: 14, color: Colors.blue)
                    ],
                  ),

                  if (!isConstrained) const SizedBox(height: 12),

                  // PRICE & BUTTON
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
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            property.originalPriceDisplay,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              color: subTextColor,
                              height: 1.2,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      
                      if (isRented)
                        Container(
                          width: constraints.maxWidth * 0.45, // Responsive Width
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                                  fontSize: 11)),
                        )
                      else
                        SizedBox(
                          width: constraints.maxWidth * 0.45, // Responsive Width
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (context) => PropertyDetailScreen(property: property),
                              ));
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                              elevation: 4,
                              shadowColor: theme.primaryColor.withOpacity(0.3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 0),
                              minimumSize: const Size(0, 32),
                            ),
                            child: Text(
                            property.isForSale
                                  ? context.tr('buy') ?? 'Buy'
                                  : context.tr('rent') ?? 'Rent',
                              style: GoogleFonts.poppins(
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
            );

            return GestureDetector(
              onTap: () {
                if (isRented) return;
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => PropertyDetailScreen(property: property),
                ));
              },
              child: Container(
                width: double.infinity,
                // ✨ MODERN UPDATE: Padding inside the card to create the gap between the card edge and the image
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(28),
                  border: isPro
                      ? Border.all(color: theme.primaryColor.withOpacity(0.4), width: 1.5)
                      : Border.all(color: isDarkMode ? Colors.white10 : Colors.black.withOpacity(0.04), width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: isPro
                          ? theme.primaryColor.withOpacity(0.15)
                          : (isDarkMode ? Colors.black45 : Colors.black.withOpacity(0.06)),
                      blurRadius: 20,
                      spreadRadius: -4,
                      offset: const Offset(0, 10),
                    )
                  ],
                ),
                child: isConstrained
                    // Grid Mode: Stretches flexibly inside boundaries
                    ? Column(
                        children: [
                          Expanded(flex: 40, child: imageSection), // Image takes 40%
                          const SizedBox(height: 8), // Gap between image and text
                          Expanded(flex: 60, child: infoSection),  // Content gets 60%
                        ],
                      )
                    // List Mode: Uses aspect ratio for image and natural height for content
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AspectRatio(aspectRatio: 16 / 11, child: imageSection),
                          const SizedBox(height: 8),
                          infoSection,
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }
}
// lib/src/features/widgets/property_card.dart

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
          color: theme.scaffoldBackgroundColor,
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
                    fontSize: 15,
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
          final livePlan = (liveData['planTier'] ?? 'free').toString().toLowerCase();
          final isPremium = livePlan != 'free';
          final isLiveManuallyVerified = liveData['isVerified'] == true || liveData['agentVerified'] == true;

          isPro = isPremium || isLiveManuallyVerified;
          displayAgentName = liveData['businessName'] ??
              liveData['agencyName'] ??
              liveData['name'] ??
              property.agentName;
        }

        final bool showWatermark = !isPro;

        return _BouncingCard(
          onTap: () {
            if (isRented) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => PropertyDetailScreen(property: property),
              ),
            );
          },
          child: Container(
            height: 280, // ✅ STRICT HEIGHT: Completely prevents the RenderFlex crash!
            width: double.infinity,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(24),
              border: isPro
                  ? Border.all(color: theme.primaryColor, width: 1.5)
                  : Border.all(color: isDarkMode ? Colors.white10 : Colors.black.withOpacity(0.05), width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: isPro
                      ? theme.primaryColor.withOpacity(0.15)
                      : (isDarkMode ? Colors.transparent : Colors.black.withOpacity(0.04)),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- TOP IMAGE SECTION (45%) ---
                Expanded(
                  flex: 45,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'image_${property.id}_${math.Random().nextInt(10000)}',
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                          child: CachedNetworkImage(
                            imageUrl: property.images.isNotEmpty
                                ? property.images.first
                                : 'https://placehold.co/600x400/grey/white?text=No+Image',
                            fit: BoxFit.cover,
                            memCacheWidth: 400,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withOpacity(0.4),
                              Colors.transparent,
                              Colors.black.withOpacity(0.5),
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

                      // TOP-LEFT TAG: FEATURED / UNVERIFIED
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isPro ? theme.primaryColor : Colors.black87,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isPro) ...[
                                const Icon(Icons.star_rounded, color: Colors.white, size: 10),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                isPro ? "FEATURED" : "UNVERIFIED",
                                style: GoogleFonts.poppins(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // TOP-RIGHT: FAVORITE BUTTON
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
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.white,
                                child: Icon(
                                  isFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  color: isFavorited ? Colors.red : theme.primaryColor,
                                  size: 16,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // --- BOTTOM CONTENT SECTION (55%) ---
                Expanded(
                  flex: 55,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10), // ✅ Tighter edge padding
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title
                        Text(
                          property.title,
                          style: GoogleFonts.poppins(
                            color: textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2), // ✅ Tighter gap

                        // Location
                        Row(
                          children: [
                            Icon(Icons.location_on, color: Colors.grey[500], size: 12),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                "${property.area}, ${property.city}",
                                style: GoogleFonts.poppins(
                                  color: Colors.grey[500],
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6), // ✅ Tighter gap

                        // Multiple Feature Pills (e.g. Beds & Baths)
                        if (property.featuresForUI.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: property.featuresForUI.take(2).map((f) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(f['icon'], size: 12, color: theme.primaryColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    f['label'],
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      color: textColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )).toList(),
                          ),
                          const SizedBox(height: 6), // ✅ Tighter gap
                        ],

                        // Agent Row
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
                                displayAgentName.toUpperCase(),
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 9,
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
                        
                        const Spacer(), // ✅ FORCES TAGS, PRICE AND BUTTON TO THE ABSOLUTE BOTTOM

                        // LISTING STATUS & TYPE BADGES (Directly above the price)
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                property.isForSale ? 'For Sale' : 'For Rent',
                                style: GoogleFonts.poppins(color: theme.primaryColor, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (property.status.toLowerCase() == 'available' || property.status.toLowerCase() == 'published') 
                                    ? Colors.green.withOpacity(0.1) 
                                    : Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                (property.status.toLowerCase() == 'published' || property.status.toLowerCase() == 'active') 
                                    ? 'Available' 
                                    : property.status.toUpperCase().replaceAll('_', ' '),
                                style: GoogleFonts.poppins(
                                  color: (property.status.toLowerCase() == 'available' || property.status.toLowerCase() == 'published') 
                                      ? Colors.green[700] 
                                      : Colors.orange[700], 
                                  fontSize: 9, 
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6), // Tight space before price

                        // Price & CTA Button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      property.displayPrice.replaceAll('/ night', ''),
                                      style: GoogleFonts.poppins(
                                        color: theme.primaryColor,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                  if (hasValidDiscount) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      property.originalPriceDisplay,
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        decoration: TextDecoration.lineThrough,
                                        color: Colors.grey[500],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ]
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (isRented)
                              Container(
                                height: 28,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Rented',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                    fontSize: 11,
                                  ),
                                ),
                              )
                            else
                              SizedBox(
                                height: 28,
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
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), // ✅ Modern Pill Shape
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                  ),
                                  child: Text(
                                    property.isForSale
                                        ? context.tr('buy') ?? 'Buy'
                                        : context.tr('rent') ?? 'Rent',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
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

class _BouncingCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _BouncingCard({required this.child, required this.onTap});

  @override
  State<_BouncingCard> createState() => _BouncingCardState();
}

class _BouncingCardState extends State<_BouncingCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100));
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}
// lib/src/features/hotels/model/hotel_card.dart

import 'dart:ui'; // Required for Glassmorphism
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/auth/screens/signup.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// --- SHARED HELPER FOR GUEST POPUP ---
void _showGuestLoginSheet(BuildContext context) {
  final theme = Theme.of(context);
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 40,
            offset: const Offset(0, -10),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(10)
            )
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.lock_rounded, size: 48, color: theme.primaryColor),
          ),
          const SizedBox(height: 20),
          Text("Login Required",
              style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color)),
          const SizedBox(height: 8),
          Text("Sign in to save this amazing hotel to your favorites.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 15)),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                elevation: 4,
                shadowColor: theme.primaryColor.withOpacity(0.4),
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AuthScreen()));
              },
              child: Text("Login / Sign Up",
                  style: GoogleFonts.poppins(
                      color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.w600)),
          )
        ],
      ),
    ),
  );
}

// --- HELPER FOR AMENITIES OR DESC ---
Widget _buildAmenitiesOrDesc(Hotel hotel, ThemeData theme, bool isDarkMode) {
  if (hotel.featuresForUI.isNotEmpty) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        children: hotel.featuresForUI.take(3).map((f) => Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.white10 : theme.primaryColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(f['icon'], size: 10, color: theme.primaryColor),
              const SizedBox(width: 4),
              Text(
                f['label'],
                style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode ? Colors.white : Colors.black87),
              ),
            ],
          ),
        )).toList(),
      ),
    );
  } else {
    // 22-word truncated description
    final words = hotel.description.split(RegExp(r'\s+'));
    final desc = words.length > 22 ? '${words.take(22).join(' ')}...' : hotel.description;
    return Text(
      desc,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.poppins(
        fontSize: 11,
        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
        height: 1.3,
      ),
    );
  }
}

// --- HORIZONTAL CARD (Featured / Recommended) ---
class HotelCard extends StatelessWidget {
  final Hotel hotel;
  const HotelCard({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final cardBgColor = theme.cardColor;
    final titleColor = isDarkMode ? Colors.white : Colors.black87;
    final subTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final bool hasValidDiscount = hotel.hasDiscount && hotel.discountPrice > 0 && hotel.discountPrice < hotel.pricePerNight;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 280, // Tighter width
        margin: const EdgeInsets.only(right: 16, bottom: 8), // Added bottom margin for shadow clearance
        // REMOVED outer padding so the image sits flush against the top/side borders
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(24),
          // Full card stroke applied directly to the outer container
          border: hotel.isPremium 
              ? Border.all(color: theme.primaryColor, width: 1.5)
              : Border.all(color: Colors.transparent, width: 0),
          boxShadow: [
            if (!isDarkMode)
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 8),
              )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, // Hugs content perfectly
          children: [
            // --- IMAGE SECTION FLUSH WITH OUTER BORDERS ---
            ClipRRect(
              // Radius matches the outer box minus the border width (24 - 1.5 = ~22)
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22.0)), 
              child: Stack(
                children: [
                  Hero(
                    tag: 'hotel_image_${hotel.id}',
                    child: CachedNetworkImage(
                      imageUrl: hotel.images.isNotEmpty ? hotel.images.first : 'https://placehold.co/600x400/grey/white?text=No+Image',
                      height: 150, // Tighter height
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.4),
                            Colors.transparent,
                            Colors.black.withOpacity(0.4),
                          ]
                        )
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            border: Border.all(color: Colors.white.withOpacity(0.3)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                hotel.rating.toString(),
                                style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Consumer<FavoriteProvider>(
                      builder: (context, favoriteProvider, child) {
                        final isFavorited = favoriteProvider.isHotelFavorited(hotel.id);
                        return GestureDetector(
                          onTap: () {
                            final user = FirebaseAuth.instance.currentUser;
                            if (user == null) {
                              _showGuestLoginSheet(context);
                            } else {
                              favoriteProvider.toggleHotelFavorite(hotel.id);
                            }
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: isFavorited ? Colors.white : Colors.white.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white.withOpacity(0.3)),
                                ),
                                child: Icon(
                                  isFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  color: isFavorited ? Colors.redAccent : Colors.white,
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
            ),
            
            // --- DETAILS SECTION ---
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), // Re-applied padding since outer gap was removed
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hotel.name,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: titleColor,
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (hotel.isPremium || hotel.isVerified)
                        const Icon(Icons.verified_rounded, color: Colors.blue, size: 14)
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.location_on_rounded, color: theme.primaryColor, size: 11),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          "${hotel.area}, ${hotel.city}",
                          style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500, color: subTextColor),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4), 
                  
                  // AMENITIES OR DESC
                  _buildAmenitiesOrDesc(hotel, theme, isDarkMode), 
                  
                  const SizedBox(height: 4), 

                  // PRICE & BOOK
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                hotel.displayPrice.replaceAll('/ night', ''),
                                style: GoogleFonts.poppins(color: theme.primaryColor, fontWeight: FontWeight.w900, fontSize: 18),
                              ),
                              Text(
                                " /night",
                                style: GoogleFonts.poppins(color: subTextColor, fontWeight: FontWeight.bold, fontSize: 10),
                              ),
                            ],
                          ),
                          if (hasValidDiscount) 
                            Text(
                              hotel.originalPriceDisplay,
                              style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, decoration: TextDecoration.lineThrough, color: Colors.grey[400]),
                            ),
                        ],
                      ),
                      SizedBox(
                        height: 32, // Sleek low profile button
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(builder: (context) => HotelDetailScreen(hotel: hotel)));
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          child: Text('Book Now', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- VERTICAL CARD (Left Image, Right Content) ---
class LatestHotelCard extends StatelessWidget {
  final Hotel hotel;
  const LatestHotelCard({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final cardBgColor = theme.cardColor; 
    final bool hasValidDiscount = hotel.hasDiscount && hotel.discountPrice > 0 && hotel.discountPrice < hotel.pricePerNight;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(builder: (context) => HotelDetailScreen(hotel: hotel)));
      },
      child: Container(
        height: 145, // Much tighter vertical height
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(6), // Tight padding
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(28),
          // Transparent outer border so ONLY the image has the stroke
          border: Border.all(color: Colors.transparent, width: 0),
          boxShadow: [
            if (!isDarkMode)
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 6))
          ],
        ),
        child: Row(
          children: [
            // --- LEFT SIDE: INSET IMAGE W/ OFFSET STROKE ---
            Container(
              width: 125,
              height: double.infinity,
              padding: const EdgeInsets.all(6.0), // The white gap
              decoration: BoxDecoration(
                color: cardBgColor,
                border: hotel.isPremium
                    ? Border.all(color: theme.primaryColor, width: 1.5)
                    : Border.all(color: Colors.transparent, width: 0),
                borderRadius: BorderRadius.circular(24.0), // Outer Radius
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18.0), // Golden Rule: 24 - 6 = 18
                child: Stack(
                  children: [
                    Hero(
                      tag: 'latest_hotel_image_${hotel.id}',
                      child: CachedNetworkImage(
                        imageUrl: hotel.images.isNotEmpty ? hotel.images.first : '',
                        height: double.infinity,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.3),
                              Colors.transparent,
                              Colors.black.withOpacity(0.3),
                            ]
                          )
                        ),
                      ),
                    ),
                    if (hotel.isPremium)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, color: Colors.white, size: 8),
                                  const SizedBox(width: 4),
                                  Text(
                                    "PRO",
                                    style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Consumer<FavoriteProvider>(
                        builder: (context, favoriteProvider, child) {
                          final isFavorited = favoriteProvider.isHotelFavorited(hotel.id);
                          return GestureDetector(
                            onTap: () => favoriteProvider.toggleHotelFavorite(hotel.id),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: isFavorited ? Colors.white : Colors.white.withOpacity(0.2),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                                  ),
                                  child: Icon(
                                    isFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: isFavorited ? Colors.redAccent : Colors.white,
                                    size: 14,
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
            ),

            // --- RIGHT SIDE: CONTENT ---
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center, // Closes the big blank gaps
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hotel.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w900, height: 1.1, color: isDarkMode ? Colors.white : Colors.black87),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (hotel.isPremium || hotel.isVerified)
                          const Icon(Icons.verified_rounded, color: Colors.blue, size: 14)
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded, color: theme.primaryColor, size: 11),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            "${hotel.area}, ${hotel.city}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500, color: isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    
                    // Amenities Or Desc
                    _buildAmenitiesOrDesc(hotel, theme, isDarkMode),

                    const SizedBox(height: 6),

                    // Price & Book Now
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hotel.displayPrice.replaceAll('/ night', ''),
                              style: GoogleFonts.poppins(color: theme.primaryColor, fontWeight: FontWeight.w900, fontSize: 16, height: 1.1),
                            ),
                            if (hasValidDiscount)
                              Text(
                                hotel.originalPriceDisplay,
                                style: GoogleFonts.poppins(fontSize: 10, decoration: TextDecoration.lineThrough, color: Colors.grey[400], fontWeight: FontWeight.bold),
                              )
                            else
                              Text("/night", style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        SizedBox(
                          height: 28,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(MaterialPageRoute(builder: (context) => HotelDetailScreen(hotel: hotel)));
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 0,
                            ),
                            child: Text('Book Now', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 11)),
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
  }
}
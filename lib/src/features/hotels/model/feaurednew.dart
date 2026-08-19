// lib/src/features/hotels/widgets/latest_hotel_card.dart

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';

class HotelCard extends StatelessWidget {
  final Hotel hotel;
  const HotelCard({super.key, required this.hotel});

  // Helper method to safely truncate words
  String _getTruncatedDescription(String text, int maxWords) {
    if (text.isEmpty) return "";
    List<String> words = text.trim().split(RegExp(r'\s+'));
    if (words.length <= maxWords) return text;
    return '${words.take(maxWords).join(' ')}...';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // ✅ 100% THEME DYNAMIC COLORS
    final isDarkMode = theme.brightness == Brightness.dark;
    final cardBgColor = isDarkMode ? const Color(0xFF1C1C1E) : Colors.white;
    final titleColor = isDarkMode ? Colors.white : Colors.black87;
    final subTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final priceLabelColor = isDarkMode ? Colors.grey[300] : Colors.black87;

    final bool hasValidDiscount = hotel.hasDiscount &&
        hotel.discountPrice > 0 &&
        hotel.discountPrice < hotel.pricePerNight;

    final bool isPremium = hotel.planTier != 'free';
    // Assume isVerified exists on the model, fallback to isPremium if it's the same tier logic
    final bool showVerification = hotel.isVerified || isPremium;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 280,
        decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(24), // Smoother, more modern curve
            // The border was removed from here to prevent the stroke on the full card
            boxShadow: [
              if (!isDarkMode)
                BoxShadow(
                  color: isPremium
                      ? theme.primaryColor.withOpacity(0.12)
                      : Colors.black.withOpacity(0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                )
            ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- IMAGE STACK ---
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                // Added Container to apply the stroke line only on the image section
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: isPremium
                      ? Border.all(
                          color: theme.primaryColor.withOpacity(0.8), width: 1.5)
                      : Border.all(
                          color: isDarkMode ? Colors.white10 : Colors.transparent,
                          width: 1.0),
                ),
                padding: const EdgeInsets.all(4.0), // Creates the gap between the border and the image
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    children: [
                      Hero(
                        tag: 'hotel_card_${hotel.id}',
                        child: CachedNetworkImage(
                          imageUrl: hotel.images.isNotEmpty
                              ? hotel.images.first
                              : 'https://placehold.co/600x400/grey/white?text=No+Image',
                          height: 145,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            height: 145,
                            color: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                            child: Icon(
                              Icons.hotel_outlined,
                              color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                              size: 40,
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            height: 145,
                            color: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                            child: Icon(
                              Icons.error_outline,
                              color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                              size: 40,
                            ),
                          ),
                        ),
                      ),

                      // Smooth bottom gradient for text readability
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withOpacity(0.85),
                                Colors.transparent
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Bottom Overlay: Rating & Amenities
                      Positioned(
                        bottom: 10,
                        left: 12,
                        right: 12,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.primaryColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.star,
                                      color: Colors.white, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    hotel.rating.toStringAsFixed(1),
                                    style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: hotel.featuresForUI
                                  .take(2)
                                  .map((feature) => Padding(
                                        padding: const EdgeInsets.only(left: 8.0),
                                        child: Icon(
                                          feature['icon'],
                                          color: Colors.white.withOpacity(0.9),
                                          size: 16,
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),

                      // Top Left: Featured Tag
                      if (isPremium)
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.primaryColor,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                    color: theme.primaryColor.withOpacity(0.4),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2))
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded,
                                    color: Colors.white, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  "FEATURED",
                                  style: GoogleFonts.poppins(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Top Right: Favorite Button
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Consumer<FavoriteProvider>(
                          builder: (context, favoriteProvider, child) {
                            final isFavorited =
                                favoriteProvider.isHotelFavorited(hotel.id);
                            return GestureDetector(
                              onTap: () =>
                                  favoriteProvider.toggleHotelFavorite(hotel.id),
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: isDarkMode
                                    ? Colors.black.withOpacity(0.6)
                                    : Colors.white.withOpacity(0.9),
                                child: Icon(
                                  isFavorited
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isFavorited
                                      ? Colors.red
                                      : theme.primaryColor,
                                  size: 18,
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
            ),

            // --- HOTEL DETAILS ---
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Name, Badge & Location
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                hotel.name,
                                style: GoogleFonts.poppins(
                                  color: titleColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // ✅ NEW MODERN VERIFICATION BADGE
                            if (showVerification) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.verified,
                                  color: theme.primaryColor, size: 16),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                color: subTextColor, size: 13),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${hotel.area}, ${hotel.city}',
                                style: GoogleFonts.poppins(
                                  color: subTextColor,
                                  fontSize: 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // ✅ CONDITIONAL: Amenities OR Truncated Description
                    hotel.featuresForUI.isEmpty
                        ? Text(
                            _getTruncatedDescription(hotel.description, 22),
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: subTextColor,
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : Row(
                            children: hotel.featuresForUI.take(3).map((feature) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12.0),
                                child: Row(
                                  children: [
                                    Icon(feature['icon'],
                                        color: theme.primaryColor, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      feature['label'],
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: titleColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),

                    // Price & Action Button
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Starting per night', // ✅ UPDATED TEXT
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: priceLabelColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Price Logic
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hotel.displayPrice,
                                  style: GoogleFonts.poppins(
                                    color: theme.primaryColor,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                  ),
                                ),
                                if (hasValidDiscount)
                                  Text(
                                    hotel.originalPriceDisplay,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      decoration: TextDecoration.lineThrough,
                                      color: subTextColor,
                                      height: 1.2,
                                    ),
                                  ),
                              ],
                            ),

                            // Sleek Book Now Button
                            ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).push(MaterialPageRoute(
                                  builder: (context) =>
                                      HotelDetailScreen(hotel: hotel),
                                ));
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.primaryColor,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 12),
                                minimumSize: Size.zero,
                              ),
                              child: Text(
                                'Book Now',
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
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
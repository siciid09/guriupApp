// lib/src/features/hotels/widgets/hotel_card.dart
// NOTE: Your import references this file as 'latest_hotel_card.dart'
// THIS FILE IS NOW FIXED

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:provider/provider.dart';

// --- SOLUTION: Added the two missing import statements for Provider and your FavoriteProvider ---
import 'package:provider/provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
// --- END SOLUTION ---

class HotelCard extends StatelessWidget {
  final Hotel hotel;
  const HotelCard({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    // --- PHASE 4 MODIFICATION: Check for discount status ---
    final bool hasValidDiscount = hotel.hasDiscount &&
        hotel.discountPrice > 0 &&
        hotel.discountPrice < hotel.pricePerNight;
    // --- END PHASE 4 MODIFICATION ---

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 280,
        decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    )
                  ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- PHASE 4 MODIFICATION: Updated Image Stack ---
            Stack(
              children: [
                Hero(
                  // Using a unique tag prefix for hotel cards
                  tag: 'hotel_card_${hotel.id}',
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: hotel.images.isNotEmpty
                          ? hotel.images.first
                          : 'https://placehold.co/600x400/grey/white?text=No+Image',
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      // --- PHASE 4 MODIFICATION: Added better placeholder ---
                      placeholder: (context, url) => Container(
                        height: 180,
                        color: Colors.grey[300],
                        child: Icon(
                          Icons.hotel_outlined,
                          color: Colors.grey[400],
                          size: 50,
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        height: 180,
                        color: Colors.grey[300],
                        child: Icon(
                          Icons.hotel_outlined,
                          color: Colors.grey[400],
                          size: 50,
                        ),
                      ),
                      // --- END PHASE 4 MODIFICATION ---
                    ),
                  ),
                ),
                // --- PHASE 4 NEW FEATURE: Thumbnail Feature Overlay ---
                // This adds the gradient and features ON the image as requested
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 50, // Height of the gradient overlay
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withOpacity(0.7),
                          Colors.transparent
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: 12,
                  right: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Star Rating
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.primaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star,
                                color: Colors.white, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              hotel.rating.toStringAsFixed(1),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      // Key Features (Show top 2 from the UI list)
                      Row(
                        children: hotel.featuresForUI
                            .take(2) // Take only the first two features
                            .map((feature) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4.0),
                                  child: Icon(
                                    feature['icon'],
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ))
                            .toList(),
                      ),
                    ],
                  ),
                ),
                // --- END PHASE 4 NEW FEATURE ---
                Positioned(
                  top: 12,
                  right: 12,
                  // --- SOLUTION: This Consumer widget will now work ---
                  child: Consumer<FavoriteProvider>(
                    builder: (context, favoriteProvider, child) {
                      final isFavorited =
                          favoriteProvider.isHotelFavorited(hotel.id);
                      return GestureDetector(
                        onTap: () =>
                            favoriteProvider.toggleHotelFavorite(hotel.id),
                        child: CircleAvatar(
                          backgroundColor:
                              theme.scaffoldBackgroundColor.withOpacity(0.8),
                          child: Icon(
                            isFavorited
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: isFavorited ? theme.primaryColor : null,
                            size: 22,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            // --- END PHASE 4 MODIFICATION ---

            // Hotel Details
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hotel.name,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          color: theme.textTheme.bodyMedium?.color, size: 14),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${hotel.area}, ${hotel.city}',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Key Facilities',
                                style: theme.textTheme.bodySmall),
                            const SizedBox(height: 4),
                            Row(
                              children:
                                  hotel.featuresForUI.take(3).map((feature) {
                                return Row(
                                  children: [
                                    Icon(feature['icon'],
                                        color: theme.primaryColor, size: 18),
                                    const SizedBox(width: 4),
                                    Text(feature['label'],
                                        style: theme.textTheme.bodyMedium),
                                  ],
                                );
                              }).toList(),
                            )
                          ],
                        ),
                      ),
                      // --- PHASE 4 MODIFICATION: Price with Discount Logic ---
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            hotel
                                .displayPrice, // This is already the (potentially discounted) price
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          // If it has a discount, show the original price with a strike-through
                          if (hasValidDiscount)
                            Text(
                              hotel.originalPriceDisplay,
                              style: theme.textTheme.bodySmall?.copyWith(
                                decoration: TextDecoration.lineThrough,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.7),
                              ),
                            ),
                        ],
                      ),
                      // --- END PHASE 4 MODIFICATION ---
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

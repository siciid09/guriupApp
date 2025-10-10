// lib/src/features/hotels/model/latest_hotel_card.dart
// UPDATED: Original file with AI features (Favorite Button, Discount) injected.

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart'; // INJECTED: Missing import

// ORIGINAL UI: Your horizontal card for "Featured" and "Recommended"
class HotelCard extends StatelessWidget {
  final Hotel hotel;
  const HotelCard({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    // INJECTED: Logic to check for a valid discount
    final bool hasValidDiscount = hotel.hasDiscount &&
        hotel.discountPrice > 0 &&
        hotel.discountPrice < hotel.pricePerNight;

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
                      color: Colors.grey.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'hotel_image_${hotel.id}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: CachedNetworkImage(
                      imageUrl: hotel.images.isNotEmpty
                          ? hotel.images.first
                          : 'https://placehold.co/600x400/grey/white?text=No+Image',
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          hotel.rating.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // INJECTED: Working Favorite Button
                Positioned(
                  top: 8,
                  right: 8,
                  child: Consumer<FavoriteProvider>(
                    builder: (context, favoriteProvider, child) {
                      final isFavorited = favoriteProvider.isHotelFavorited(hotel.id);
                      return GestureDetector(
                        onTap: () => favoriteProvider.toggleHotelFavorite(hotel.id),
                        child: CircleAvatar(
                          backgroundColor: theme.scaffoldBackgroundColor.withOpacity(0.8),
                          child: Icon(
                            isFavorited ? Icons.favorite : Icons.favorite_border,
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
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hotel.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                color: theme.textTheme.bodyMedium?.color,
                                size: 14),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                "${hotel.area}, ${hotel.city}",
                                style: theme.textTheme.bodyMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 12.0,
                                runSpacing: 4.0,
                                children:
                                    hotel.featuresForUI.take(2).map((feature) {
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(feature['icon'],
                                          size: 15,
                                          color: theme
                                              .textTheme.bodyMedium?.color),
                                      const SizedBox(width: 4),
                                      Text(feature['label'],
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(fontSize: 13)),
                                    ],
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                               // INJECTED: Discount price display
                               Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    hotel.displayPrice,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: theme.primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  if (hasValidDiscount) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      hotel.originalPriceDisplay,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        decoration: TextDecoration.lineThrough,
                                        color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) =>
                                  HotelDetailScreen(hotel: hotel),
                            ));
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                theme.primaryColor.withOpacity(0.1),
                            foregroundColor: theme.primaryColor,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'View',
                            style: TextStyle(fontWeight: FontWeight.bold),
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

// ORIGINAL UI: Your vertical card for "All Hotels"
class LatestHotelCard extends StatelessWidget {
  final Hotel hotel;
  const LatestHotelCard({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    
    // INJECTED: Logic to check for a valid discount
    final bool hasValidDiscount = hotel.hasDiscount &&
        hotel.discountPrice > 0 &&
        hotel.discountPrice < hotel.pricePerNight;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20.0),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: isDarkMode
                  ? Colors.black.withOpacity(0.25)
                  : Colors.grey.withOpacity(0.08),
              blurRadius: 15,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'latest_hotel_image_${hotel.id}', // Using a unique tag
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: hotel.images.isNotEmpty
                          ? hotel.images.first
                          : 'https://placehold.co/600x400/grey/white?text=No+Image',
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const Center(child: CircularProgressIndicator()),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.error),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          hotel.rating.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // INJECTED: Working Favorite Button
                 Positioned(
                  top: 12,
                  right: 12,
                  child: Consumer<FavoriteProvider>(
                    builder: (context, favoriteProvider, child) {
                      final isFavorited = favoriteProvider.isHotelFavorited(hotel.id);
                      return GestureDetector(
                        onTap: () => favoriteProvider.toggleHotelFavorite(hotel.id),
                        child: CircleAvatar(
                          backgroundColor: theme.scaffoldBackgroundColor.withOpacity(0.8),
                          child: Icon(
                            isFavorited ? Icons.favorite : Icons.favorite_border,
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hotel.name,
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          color: theme.textTheme.bodyMedium?.color, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        "${hotel.area}, ${hotel.city}",
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                             // INJECTED: Discount price display
                            Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    hotel.displayPrice,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: theme.primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                    ),
                                  ),
                                  if (hasValidDiscount) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      hotel.originalPriceDisplay,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        decoration: TextDecoration.lineThrough,
                                        color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 12.0,
                              runSpacing: 4.0,
                              children: hotel.featuresForUI.map((feature) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(feature['icon'],
                                        color:
                                            theme.textTheme.bodyMedium?.color,
                                        size: 18),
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
                      ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) =>
                                HotelDetailScreen(hotel: hotel),
                          ));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Book Now'),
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

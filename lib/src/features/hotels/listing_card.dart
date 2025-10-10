import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';

import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';

class ListingCard extends StatelessWidget {
  final String id;
  final String imageUrl;
  final String title;
  final String location;
  final String priceDisplay;
  final String heroTag;
  final Widget destinationScreen;
  final bool isProperty;

  // Full property object to access all features
  final Property? property;

  const ListingCard({
    super.key,
    required this.id,
    required this.imageUrl,
    required this.title,
    required this.location,
    required this.priceDisplay,
    required this.heroTag,
    required this.destinationScreen,
    required this.isProperty,
    this.property,
  });

  factory ListingCard.fromProperty({required Property property}) {
    return ListingCard(
      id: property.id,
      imageUrl: property.images.isNotEmpty ? property.images.first : '',
      title: property.title,
      location: '${property.area}, ${property.city}',
      priceDisplay:
          property.displayPrice, // Uses the new discount logic from the model
      heroTag: 'image_${property.id}',
      destinationScreen: PropertyDetailScreen(property: property),
      isProperty: true,
      property: property, // Pass the full property object
    );
  }

  factory ListingCard.fromHotel({required Hotel hotel}) {
    // This part remains the same as hotels don't have the same dynamic features
    return ListingCard(
      id: hotel.id,
      imageUrl: hotel.images.isNotEmpty ? hotel.images.first : '',
      title: hotel.name,
      location: '${hotel.area}, ${hotel.city}',
      priceDisplay: hotel.displayPrice,
      heroTag: 'hotel_image_${hotel.id}',
      destinationScreen: HotelDetailScreen(hotel: hotel),
      isProperty: false,
      property: null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    // Logic to check status from the model
    final bool isRented = property?.status == 'rented_out';
    final bool hasValidDiscount = property?.hasValidDiscount ?? false;

    return GestureDetector(
      onTap: () {
        // Prevent navigation if rented
        if (isRented) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => destinationScreen,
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
                  tag: heroTag,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl.isNotEmpty
                          ? imageUrl
                          : 'https://placehold.co/600x400/grey/white?text=No+Image',
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                          height: 200,
                          color: Colors.grey[300],
                          child: Icon(
                              isProperty ? Icons.apartment : Icons.hotel,
                              color: Colors.grey[400],
                              size: 50)),
                      errorWidget: (context, url, error) => Container(
                          height: 200,
                          color: Colors.grey[300],
                          child: Icon(Icons.error_outline,
                              color: Colors.grey[400], size: 50)),
                    ),
                  ),
                ),
                if (isProperty)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _FavoriteButton(id: id, isProperty: isProperty),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          color: theme.textTheme.bodyMedium?.color, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          location,
                          style: theme.textTheme.bodyMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // --- "RENTED" CHIP LOGIC ---
                      if (isProperty && isRented)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text('Rented',
                              style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12)),
                        ),
                    ],
                  ),
                  // --- DYNAMIC FEATURES ADDED TO LISTING CARD ---
                  if (property != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16.0,
                      runSpacing: 8.0,
                      children: property!.featuresForUI.map((feature) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(feature['icon'],
                                size: 16,
                                color: theme.textTheme.bodySmall?.color),
                            const SizedBox(width: 4),
                            Text(feature['label'],
                                style: theme.textTheme.bodySmall),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // --- PRICE AND DISCOUNT LOGIC ---
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        priceDisplay,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                      if (isProperty && hasValidDiscount) ...[
                        const SizedBox(width: 8),
                        Text(
                          property!.originalPriceDisplay,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            decoration: TextDecoration.lineThrough,
                            color: theme.textTheme.bodyMedium?.color
                                ?.withOpacity(0.7),
                            fontSize: 14,
                          ),
                        ),
                      ],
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

class _FavoriteButton extends StatelessWidget {
  final String id;
  final bool isProperty;
  const _FavoriteButton({required this.id, required this.isProperty});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<FavoriteProvider>(
      builder: (context, favoriteProvider, child) {
        final isFavorited = isProperty
            ? favoriteProvider.isFavorited(id)
            : favoriteProvider.isHotelFavorited(id);
        return GestureDetector(
          onTap: () {
            if (isProperty) {
              favoriteProvider.toggleFavorite(id);
            } else {
              favoriteProvider.toggleHotelFavorite(id);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor.withOpacity(0.8),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFavorited ? Icons.favorite : Icons.favorite_border,
              color: isFavorited
                  ? theme.primaryColor
                  : theme.textTheme.bodyLarge?.color,
              size: 22,
            ),
          ),
        );
      },
    );
  }
}

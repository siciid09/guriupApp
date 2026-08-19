import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math' as math;

import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';

// ✅ FIX 3: Converted to StatefulWidget to stop the FutureBuilder Billing Trap Loop
class ListingCard extends StatefulWidget {
  final String id;
  final String imageUrl;
  final String title;
  final String location;
  final String priceDisplay;
  final String heroTag;
  final Widget destinationScreen;
  final bool isProperty;
  final String? ownerId;
  final bool isVerified;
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
    this.isProperty = true,
    this.isVerified = false,
    this.property,
    this.ownerId,
  });

  factory ListingCard.fromProperty({required Property property}) {
    return ListingCard(
      id: property.id,
      imageUrl: property.images.isNotEmpty ? property.images.first : '',
      title: property.title,
      location: "${property.area}, ${property.city}",
      priceDisplay: property.displayPrice,
      heroTag: 'property_${property.id}',
      destinationScreen: PropertyDetailScreen(property: property),
      isProperty: true,
      isVerified: property.agentVerified,
      property: property,
      ownerId: property.agentId,
    );
  }

  factory ListingCard.fromHotel({required Hotel hotel}) {
    return ListingCard(
      id: hotel.id,
      imageUrl: hotel.images.isNotEmpty ? hotel.images.first : '',
      title: hotel.name,
      location: "${hotel.area}, ${hotel.city}",
      priceDisplay: hotel.displayPrice,
      heroTag: 'hotel_${hotel.id}',
      destinationScreen: HotelDetailScreen(hotel: hotel),
      isProperty: false,
      isVerified: hotel.isPro,
      ownerId: hotel.hotelAdminId,
    );
  }

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  bool _isProUser = false;
  String _displayName = "";

  @override
  void initState() {
    super.initState();
    _displayName = widget.title;
    _fetchOwnerData(); // Fetch exactly ONCE when the card is created
  }

 Future<void> _fetchOwnerData() async {
    if (widget.ownerId == null || widget.ownerId!.trim().isEmpty) return;

    try {
      // PRIORITY 1: Fetch from API (agents endpoint)
      final agentData = await ApiService.getAgent(widget.ownerId!.trim());
      
      if (agentData != null && agentData['agent'] != null) {
        final data = agentData['agent'];
        if (mounted) {
          setState(() {
            _isProUser = (data['planTier'] ?? 'free') != 'free';
            if (widget.isProperty) {
              _displayName = data['businessName'] ?? data['agencyName'] ?? widget.title;
            } else {
              _displayName = data['hotelName'] ?? data['name'] ?? widget.title;
            }
          });
        }
        return; // Exit if agent was found successfully
      }

      // PRIORITY 2: Fallback to User profile via API
      final userData = await ApiService.getUserProfile(widget.ownerId!.trim());
      
      if (mounted && userData != null) {
        setState(() {
          _isProUser = (userData['planTier'] ?? 'free') != 'free';
          if (widget.isProperty) {
            _displayName = userData['businessName'] ?? userData['agencyName'] ?? widget.title;
          } else {
            _displayName = userData['hotelName'] ?? userData['name'] ?? widget.title;
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching owner via API: $e");
    }
  }
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => widget.destinationScreen,
        ));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          // Removed outer border entirely to stop full card stroke!
          border: Border.all(color: Colors.transparent, width: 0),
          boxShadow: [
            if (!isDarkMode)
              BoxShadow(
                color: _isProUser
                    ? Colors.amber.withOpacity(0.2)
                    : Colors.grey.withOpacity(0.1),
                blurRadius: _isProUser ? 15 : 10,
                offset: _isProUser ? const Offset(0, 6) : const Offset(0, 4),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    Hero(
                      tag: widget.heroTag,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: CachedNetworkImage(
                          imageUrl: widget.imageUrl,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          memCacheWidth:
                              400, // ✅ FIX 1: OOM CRASH FIX (Shrinks image in RAM)
                          placeholder: (context, url) => Container(
                            height: 180,
                            color: Colors.grey[200],
                            child: const Center(
                                child: CircularProgressIndicator()),
                          ),
                          errorWidget: (context, url, error) => Container(
                            height: 180,
                            color: Colors.grey[200],
                            child: const Icon(Icons.error),
                          ),
                        ),
                      ),
                    ),
                    if (!_isProUser)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: Transform.rotate(
                              angle: -math.pi / 4,
                              child: Text(
                                'GuriUp.com',
                                style: GoogleFonts.poppins(
                                  fontSize: 32,
                                  color: Colors.white.withOpacity(0.25),
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // ✅ NEW: PREMIUM "FEATURED" BANNER
                    if (_isProUser)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.amber.shade600,
                                Colors.orange.shade600
                              ],
                            ),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.orange.withOpacity(0.4),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2))
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                "FEATURED",
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: _FavoriteButton(
                          id: widget.id, isProperty: widget.isProperty),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                _displayName,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: isDarkMode
                                      ? Colors.white
                                      : const Color(0xFF1A1A2E),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (_isProUser)
                              const Icon(Icons.verified,
                                  color: Colors.blue, size: 18)
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? Colors.grey[800]
                                      : Colors.grey[200],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  context.tr('unverified') ??
                                      "Unverified", // ✅ FIX 2: TRANSLATION FIX
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        widget.isProperty
                            ? widget.priceDisplay
                            : widget.priceDisplay
                                .replaceAll('/ night', context.tr('per_night')),
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                          color: theme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          widget.location,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
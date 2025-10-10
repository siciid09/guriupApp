// lib/src/features/hotels/models/hotel_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class Hotel {
  final String id;
  final String name;
  final String description;
  final List<String> images;
  final String city;
  final String area;
  final LatLng? coordinates;
  final double rating;
  final bool featured;
  final Timestamp createdAt;
  final HotelAmenities amenities;
  final int pricePerNight;

  // --- PHASE 1 ADDITIONS (NEW DATABASE FIELDS) ---
  final num discountPrice;
  final bool hasDiscount;
  final String hotelAdminId;
  // --- END PHASE 1 ADDITIONS ---

  Hotel({
    required this.id,
    required this.name,
    required this.description,
    required this.images,
    required this.city,
    required this.area,
    this.coordinates,
    required this.rating,
    required this.featured,
    required this.createdAt,
    required this.amenities,
    required this.pricePerNight,

    // --- PHASE 1 ADDITIONS (NEW CONSTRUCTOR PARAMS) ---
    required this.discountPrice,
    required this.hasDiscount,
    required this.hotelAdminId,
    // --- END PHASE 1 ADDITIONS ---
  });

  // --- MODIFIED LOGIC TO SUPPORT DISCOUNTS ---
  // This getter will now intelligently show the discount price if it's active
  String get displayPrice {
    final bool hasValidDiscount =
        hasDiscount && discountPrice > 0 && discountPrice < pricePerNight;
    final num priceToShow = hasValidDiscount ? discountPrice : pricePerNight;
    return '\$${priceToShow.toStringAsFixed(0)}/night';
  }

  // NEW GETTER: We need this to show the old price with a strike-through
  String get originalPriceDisplay {
    return '\$${pricePerNight.toStringAsFixed(0)}/night';
  }
  // --- END MODIFIED LOGIC ---

  List<Map<String, dynamic>> get featuresForUI {
    final List<Map<String, dynamic>> features = [];
    if (amenities.hasWifi) {
      features.add({'icon': Icons.wifi, 'label': 'WiFi'});
    }
    if (amenities.hasPool) {
      features.add({'icon': Icons.pool, 'label': 'Pool'});
    }
    if (amenities.hasGym) {
      features.add({'icon': Icons.fitness_center, 'label': 'Gym'});
    }
    if (amenities.hasRestaurant) {
      features.add({'icon': Icons.restaurant, 'label': 'Restaurant'});
    }
    if (amenities.hasParking) {
      features.add({'icon': Icons.local_parking, 'label': 'Parking'});
    }
    return features;
  }

  factory Hotel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    LatLng? coords;
    if (data['location'] != null && data['location']['coordinates'] != null) {
      final geoPoint = data['location']['coordinates'] as GeoPoint;
      coords = LatLng(geoPoint.latitude, geoPoint.longitude);
    }

    HotelAmenities parsedAmenities;
    final amenitiesData = data['amenities'];

    if (amenitiesData is Map) {
      parsedAmenities =
          HotelAmenities.fromMap(amenitiesData as Map<String, dynamic>);
    } else if (amenitiesData is List) {
      parsedAmenities = HotelAmenities.fromList(amenitiesData.cast<String>());
    } else {
      parsedAmenities = HotelAmenities();
    }

    return Hotel(
      id: doc.id,
      name: data['name'] ?? 'No Name',
      description: data['description'] ?? 'No Description',
      images: List<String>.from(data['images'] ?? []),
      city: data['location']?['city'] ?? 'No City',
      area: data['location']?['area'] ?? 'No Area',
      coordinates: coords,
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      featured: data['featured'] ?? false,
      createdAt: data['createdAt'] ?? Timestamp.now(),
      amenities: parsedAmenities,
      pricePerNight: (data['pricePerNight'] as num?)?.toInt() ?? 0,

      // --- PHASE 1 ADDITIONS (READING NEW FIELDS FROM FIRESTORE) ---
      // Add fallbacks (??) so your app doesn't crash when reading old hotel data
      discountPrice: data['discountPrice'] ?? 0,
      hasDiscount: data['hasDiscount'] ?? false,
      hotelAdminId: data['hotelAdminId'] ?? '', // Default to empty string
      // --- END PHASE 1 ADDITIONS ---
    );
  }

  get policies => null;

  get location => null;
}

// lib/src/features/hotels/models/hotel_model.dart

class HotelAmenities {
  final bool hasWifi;
  final bool hasPool;
  final bool hasGym;
  final bool hasRestaurant;
  final bool hasParking;
  final bool hasAirConditioning;

  HotelAmenities({
    this.hasWifi = false,
    this.hasPool = false,
    this.hasGym = false,
    this.hasRestaurant = false,
    this.hasParking = false,
    this.hasAirConditioning = false,
  });

  factory HotelAmenities.fromMap(Map<String, dynamic> map) {
    return HotelAmenities(
      hasWifi: map['hasWifi'] ?? false,
      hasPool: map['hasPool'] ?? false,
      hasGym: map['hasGym'] ?? false,
      hasRestaurant: map['hasRestaurant'] ?? false,
      hasParking: map['hasParking'] ?? false,
      hasAirConditioning: map['hasAirConditioning'] ?? false,
    );
  }

  factory HotelAmenities.fromList(List<String> list) {
    final amenitiesSet = list.map((e) => e.toString()).toSet();
    return HotelAmenities(
      hasWifi: amenitiesSet.contains('Wi-Fi'),
      hasPool: amenitiesSet.contains('Swimming Pool'),
      hasGym: amenitiesSet.contains('Gym'),
      hasRestaurant: amenitiesSet.contains('Restaurant'),
      hasParking: amenitiesSet.contains('Parking'),
      hasAirConditioning: amenitiesSet.contains('Air Conditioning'),
    );
  }

  // --- THIS IS THE NEW METHOD THAT FIXES THE BUG ---
  bool hasAmenity(String amenityName) {
    switch (amenityName) {
      case 'Wi-Fi':
        return hasWifi;
      case 'Swimming Pool':
        return hasPool;
      case 'Gym':
        return hasGym;
      case 'Restaurant':
        return hasRestaurant;
      case 'Parking':
        return hasParking;
      case 'Air Conditioning':
        return hasAirConditioning;
      default:
        return false;
    }
  }
}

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

  final bool isVerified;
  final Timestamp createdAt;
  final HotelAmenities amenities;
  final int pricePerNight;

  final String planTier;
  final num discountPrice;
  final bool hasDiscount;
  final String hotelAdminId;

  // --- ✅ NEW VIDEO FIELDS ADDED HERE ---
  final String? videoUrl;
  final bool hasVideo;
  final int videoViews;

  // --- ✅ POLICIES & LOGISTICS FIELDS ---
  final String cancellationPolicy;
  final String refundPolicy;
  final String checkInTime;
  final String checkOutTime;
  final List<String> paymentMethods;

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
    required this.isVerified,
    required this.createdAt,
    required this.amenities,
    required this.pricePerNight,
    required this.planTier,
    required this.discountPrice,
    required this.hasDiscount,
    required this.hotelAdminId,
    // --- ✅ ADDED TO CONSTRUCTOR ---
    this.videoUrl,
    this.hasVideo = false,
    this.videoViews = 0,
    required this.cancellationPolicy,
    required this.refundPolicy,
    required this.checkInTime,
    required this.checkOutTime,
    required this.paymentMethods,
  });

  bool get isPremium => planTier.toLowerCase().trim() != 'free' || featured;
  bool get isPro => isPremium;

  String get displayPrice {
    final bool hasValidDiscount =
        hasDiscount && discountPrice > 0 && discountPrice < pricePerNight;
    final num priceToShow = hasValidDiscount ? discountPrice : pricePerNight;
    return '\$${priceToShow.toStringAsFixed(0)}'; // Removed /night since it's hardcoded in UI
  }

  String get originalPriceDisplay {
    return '\$${pricePerNight.toStringAsFixed(0)}';
  }

  // ✅ FIXED: Smart dynamic feature mapper
  List<Map<String, dynamic>> get featuresForUI {
    final List<Map<String, dynamic>> features = [];

    // 1. Map standard primary amenities
    if (amenities.hasWifi) features.add({'icon': Icons.wifi, 'label': 'WiFi'});
    if (amenities.hasPool) features.add({'icon': Icons.pool, 'label': 'Pool'});
    if (amenities.hasGym)
      features.add({'icon': Icons.fitness_center, 'label': 'Gym'});
    if (amenities.hasRestaurant)
      features.add({'icon': Icons.restaurant, 'label': 'Dining'});
    if (amenities.hasParking)
      features.add({'icon': Icons.local_parking, 'label': 'Parking'});

    // 2. Dynamically map other active amenities from the database
    for (String amenity in amenities.activeAmenities) {
      // Skip if we already added a primary category for this
      if (amenity.contains('Wi-Fi') || amenity.contains('Internet')) continue;
      if (amenity.contains('Pool')) continue;
      if (amenity.contains('Gym') || amenity.contains('Fitness')) continue;
      if (amenity.contains('Restaurant')) continue;
      if (amenity.contains('Parking')) continue;

      IconData icon = Icons.check_circle_outline;
      String label = amenity;

      // Assign smart icons based on text
      String lowerA = amenity.toLowerCase();
      if (lowerA.contains('sauna') ||
          lowerA.contains('spa') ||
          lowerA.contains('jacuzzi')) {
        icon = Icons.spa;
      } else if (lowerA.contains('coffee') || lowerA.contains('breakfast')) {
        icon = Icons.local_cafe;
      } else if (lowerA.contains('bar') || lowerA.contains('lounge')) {
        icon = Icons.local_bar;
      } else if (lowerA.contains('business') || lowerA.contains('meeting')) {
        icon = Icons.business_center;
      } else if (lowerA.contains('prayer') ||
          lowerA.contains('qibla') ||
          lowerA.contains('halal')) {
        icon = Icons.mosque;
      } else if (lowerA.contains('room service')) {
        icon = Icons.room_service;
      }

      // Keep label super short for the UI card (e.g. "Room Service" instead of "24/7 Room Service")
      if (label.length > 12) {
        label = label.split(' ').take(2).join(' ');
      }

      features.add({'icon': icon, 'label': label});
    }

    return features;
  }

  // ✅ ADDED: Standard JSON constructor for Supabase API responses
  factory Hotel.fromJson(Map<String, dynamic> data) {
    LatLng? coords;
    if (data['location'] != null) {
      try {
        if (data['location']['coordinates'] is GeoPoint) {
          final geoPoint = data['location']['coordinates'] as GeoPoint;
          coords = LatLng(geoPoint.latitude, geoPoint.longitude);
        } else if (data['location']['latDisplay'] != null && data['location']['lngDisplay'] != null) {
          coords = LatLng(
            double.parse(data['location']['latDisplay'].toString()), 
            double.parse(data['location']['lngDisplay'].toString())
          );
        }
      } catch (e) {
        debugPrint("Warning: Bad coordinate format skipped.");
      }
    }

    HotelAmenities parsedAmenities;
    final amenitiesData = data['amenities'];

    if (amenitiesData is Map<String, dynamic>) {
      parsedAmenities = HotelAmenities.fromMap(amenitiesData);
    } else if (amenitiesData is List) {
      parsedAmenities = HotelAmenities(activeAmenities: List<String>.from(amenitiesData));
    } else {
      parsedAmenities = HotelAmenities();
    }

    Timestamp parsedDate;
    if (data['createdAt'] is Timestamp) {
      parsedDate = data['createdAt'];
    } else if (data['createdAt'] is String) {
      parsedDate = Timestamp.fromDate(DateTime.parse(data['createdAt']));
    } else {
      parsedDate = Timestamp.now();
    }

    return Hotel(
      id: data['_id'] ?? data['id'] ?? '',
      name: data['name'] ?? 'No Name',
      description: data['description'] ?? 'No Description',
      images: List<String>.from(data['images'] ?? []),
      city: data['location']?['city'] ?? 'No City',
      area: data['location']?['area'] ?? 'No Area',
      coordinates: coords,
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      featured: data['featured'] ?? false,
      isVerified: data['isVerified'] ?? data['isPro'] ?? false,
      createdAt: parsedDate,
      amenities: parsedAmenities,
      pricePerNight: (data['pricePerNight'] as num?)?.toInt() ?? 0,
      planTier: data['planTier'] ?? data['planTierAtUpload'] ?? 'free',
      discountPrice: data['discountPrice'] ?? 0,
      hasDiscount: data['hasDiscount'] ?? false,
      hotelAdminId: data['hotelAdminId'] ?? '',
      videoUrl: data['videoUrl'],
      hasVideo: data['hasVideo'] ?? false,
      videoViews: data['videoViews'] ?? 0,
      cancellationPolicy: (data['policies']?['cancellation'] ?? data['policies']?['cancellationPolicy'] ?? '').toString().isNotEmpty
          ? (data['policies']?['cancellation'] ?? data['policies']?['cancellationPolicy']).toString()
          : 'Free cancellation is allowed up to 24 hours prior to check-in...',
      refundPolicy: (data['policies']?['refundPolicy'] ?? data['policies']?['refund'] ?? '').toString().isNotEmpty
          ? (data['policies']?['refundPolicy'] ?? data['policies']?['refund']).toString()
          : 'Full refunds are issued if the hotel fails to provide key promised amenities...',
      checkInTime: data['policies']?['checkInTime'] ?? '02:00 PM',
      checkOutTime: data['policies']?['checkOutTime'] ?? '11:00 AM',
      paymentMethods: List<String>.from(data['policies']?['paymentMethodsList'] ?? []),
    );
  }

  factory Hotel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    LatLng? coords;
    if (data['location'] != null) {
      try {
        if (data['location']['coordinates'] is GeoPoint) {
          final geoPoint = data['location']['coordinates'] as GeoPoint;
          coords = LatLng(geoPoint.latitude, geoPoint.longitude);
        } else if (data['location']['latDisplay'] != null && data['location']['lngDisplay'] != null) {
          // ✅ Parse Supabase API lat/lng strings securely
          coords = LatLng(
            double.parse(data['location']['latDisplay'].toString()), 
            double.parse(data['location']['lngDisplay'].toString())
          );
        }
      } catch (e) {
        debugPrint("Warning: Bad coordinate format skipped.");
      }
    }

    // ✅ Parse amenities dynamically for BOTH Firebase Maps and Supabase Arrays
    HotelAmenities parsedAmenities;
    final amenitiesData = data['amenities'];

    if (amenitiesData is Map<String, dynamic>) {
      parsedAmenities = HotelAmenities.fromMap(amenitiesData);
    } else if (amenitiesData is List) {
      parsedAmenities = HotelAmenities(activeAmenities: List<String>.from(amenitiesData));
    } else {
      parsedAmenities = HotelAmenities();
    }

    // ✅ Stop the crash: Safely parse Supabase ISO strings to Firebase Timestamps
    Timestamp parsedDate;
    if (data['createdAt'] is Timestamp) {
      parsedDate = data['createdAt'];
    } else if (data['createdAt'] is String) {
      parsedDate = Timestamp.fromDate(DateTime.parse(data['createdAt']));
    } else {
      parsedDate = Timestamp.now();
    }

    return Hotel(
      // ✅ Supabase _id parsing
      id: data['_id'] ?? data['id'] ?? doc.id,
      name: data['name'] ?? 'No Name',
      description: data['description'] ?? 'No Description',
      images: List<String>.from(data['images'] ?? []),
      city: data['location']?['city'] ?? 'No City',
      area: data['location']?['area'] ?? 'No Area',
      coordinates: coords,
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      featured: data['featured'] ?? false,
      isVerified: data['isVerified'] ?? data['isPro'] ?? false,
      createdAt: parsedDate,
      amenities: parsedAmenities,
      pricePerNight: (data['pricePerNight'] as num?)?.toInt() ?? 0,
      planTier: data['planTier'] ?? data['planTierAtUpload'] ?? 'free',
      discountPrice: data['discountPrice'] ?? 0,
      hasDiscount: data['hasDiscount'] ?? false,
      hotelAdminId: data['hotelAdminId'] ?? '',
      videoUrl: data['videoUrl'],
      hasVideo: data['hasVideo'] ?? false,
      videoViews: data['videoViews'] ?? 0,
      cancellationPolicy: (data['policies']?['cancellation'] ?? data['policies']?['cancellationPolicy'] ?? '').toString().isNotEmpty
          ? (data['policies']?['cancellation'] ?? data['policies']?['cancellationPolicy']).toString()
          : 'Free cancellation is allowed up to 24 hours prior to check-in...',
      refundPolicy: (data['policies']?['refundPolicy'] ?? data['policies']?['refund'] ?? '').toString().isNotEmpty
          ? (data['policies']?['refundPolicy'] ?? data['policies']?['refund']).toString()
          : 'Full refunds are issued if the hotel fails to provide key promised amenities...',
      checkInTime: data['policies']?['checkInTime'] ?? '02:00 PM',
      checkOutTime: data['policies']?['checkOutTime'] ?? '11:00 AM',
      paymentMethods: List<String>.from(data['policies']?['paymentMethodsList'] ?? []),
    );
  }
}

class HotelAmenities {
  final bool hasWifi;
  final bool hasPool;
  final bool hasGym;
  final bool hasRestaurant;
  final bool hasParking;
  final bool hasAirConditioning;

  // ✅ NEW: Tracks ALL true values from the database
  final List<String> activeAmenities;

  HotelAmenities({
    this.hasWifi = false,
    this.hasPool = false,
    this.hasGym = false,
    this.hasRestaurant = false,
    this.hasParking = false,
    this.hasAirConditioning = false,
    this.activeAmenities = const [],
  });

  factory HotelAmenities.fromMap(Map<String, dynamic> map) {
    // 1. Grab everything the hotel actually checked "True" for
    List<String> active = [];
    map.forEach((key, value) {
      if (value == true) active.add(key);
    });

    // Helper to check if ANY of a list of strings exist in the database map
    bool hasAnyOf(List<String> keys) {
      return keys.any((k) => map[k] == true);
    }

    // 2. Map the database strings to the UI booleans
    return HotelAmenities(
      activeAmenities: active,
      hasWifi: map['hasWifi'] == true ||
          hasAnyOf(
              ['Free Wi-Fi (Public Areas)', 'Paid Wi-Fi', 'Business Internet']),
      hasPool: map['hasPool'] == true ||
          hasAnyOf(
              ['Outdoor Swimming Pool', 'Indoor Swimming Pool', 'Kids Pool']),
      hasGym: map['hasGym'] == true ||
          hasAnyOf(['Fitness Center / Gym', 'Yoga / Fitness Classes']),
      hasRestaurant: map['hasRestaurant'] == true ||
          hasAnyOf(['Restaurant', 'Multiple Restaurants']),
      hasParking: map['hasParking'] == true ||
          hasAnyOf([
            'Free Parking',
            'Paid Parking',
            'Private Parking',
            'Valet Parking'
          ]),
      hasAirConditioning:
          map['hasAirConditioning'] == true || hasAnyOf(['Air Conditioning']),
    );
  }

  // Legacy fallback
  bool hasAmenity(String amenityName) {
    return activeAmenities.contains(amenityName);
  }
}

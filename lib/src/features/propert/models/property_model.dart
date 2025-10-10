// lib/src/features/propert/models/property_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

class Property {
  // --- Core Details ---
  final String id;
  final String title;
  final String type;
  final String description;
  final List<String> images;
  final List<String> keywords;
  final Timestamp createdAt;
  final String status;

  // --- Agent-Specific ---
  final bool isArchived;

  // --- Pricing ---
  final num price;
  final bool isForSale;
  final num discountPrice;
  final bool hasDiscount;

  // --- Location ---
  final Map<String, dynamic> location;

  // --- Agent Info ---
  final String agentId;
  final String agentName;

  // --- Universal & Residential Features ---
  final num size;
  final int bedrooms;
  final int bathrooms;
  final bool isFurnished;
  final int floorLevel;
  final bool hasBalcony;
  final bool hasGarden;
  final bool hasPool;
  final bool isSingleFloor;
  final bool hasPorch;
  final bool hasKitchenette;
  final bool hasGate;
  final bool waterAvailable;

  // --- Commercial Features ---
  final num workspaceArea;
  final bool hasMeetingRoom;
  final bool hasInternet;
  final bool hasParking;
  final String roadAccess;
  final bool hasFence;
  final bool hasShopfront;
  final bool hasStorage;
  final bool hasRestroom;

  // --- Hall-Specific ---
  final bool hasStage;
  final int seatingCapacity;

  // --- Mall/Building-Specific ---
  final bool hasAirConditioning;
  final int shopCount;
  final bool hasFoodCourt;
  final bool hasSecurity;
  final int floorCount;
  final bool hasElevators;

  // --- Metadata ---
  final bool isFeatured;
  final List<String> favoritedBy;

  Property({
    required this.id,
    required this.title,
    required this.type,
    required this.description,
    required this.images,
    required this.keywords,
    required this.createdAt,
    required this.status,
    required this.isArchived,
    required this.price,
    required this.isForSale,
    required this.discountPrice,
    required this.hasDiscount,
    required this.location,
    required this.agentId,
    required this.agentName,
    required this.size,
    required this.bedrooms,
    required this.bathrooms,
    required this.isFurnished,
    required this.floorLevel,
    required this.hasBalcony,
    required this.hasGarden,
    required this.hasPool,
    required this.isSingleFloor,
    required this.hasPorch,
    required this.hasKitchenette,
    required this.hasGate,
    required this.waterAvailable,
    required this.workspaceArea,
    required this.hasMeetingRoom,
    required this.hasInternet,
    required this.hasParking,
    required this.roadAccess,
    required this.hasFence,
    required this.hasShopfront,
    required this.hasStorage,
    required this.hasRestroom,
    required this.hasStage,
    required this.seatingCapacity,
    required this.hasAirConditioning,
    required this.shopCount,
    required this.hasFoodCourt,
    required this.hasSecurity,
    required this.floorCount,
    required this.hasElevators,
    required this.isFeatured,
    required this.favoritedBy,
  });

  // --- GETTERS for UI display ---

  String get city => location['city'] as String? ?? 'Unknown City';
  String get area => location['area'] as String? ?? 'Unknown Area';

  LatLng? get coordinates {
    final gpsString = location['gpsCoordinates'] as String?;
    if (gpsString != null && gpsString.isNotEmpty) {
      final parts = gpsString.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0].trim());
        final lng = double.tryParse(parts[1].trim());
        if (lat != null && lng != null) {
          return LatLng(lat, lng);
        }
      }
    }
    return null;
  }

  String get displayPrice {
    final format =
        NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 0);
    final priceToFormat = hasValidDiscount ? discountPrice : price;
    if (isForSale) {
      return format.format(priceToFormat);
    } else {
      return '${format.format(priceToFormat)}/month';
    }
  }

  bool get hasValidDiscount => hasDiscount && discountPrice > 0;

  String get originalPriceDisplay {
    final format =
        NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 0);
    return format.format(price);
  }

  List<Map<String, dynamic>> get featuresForUI {
    List<Map<String, dynamic>> features = [];
    if (bedrooms > 0)
      features.add({'icon': Icons.bed_outlined, 'label': '$bedrooms Beds'});
    if (bathrooms > 0)
      features
          .add({'icon': Icons.bathtub_outlined, 'label': '$bathrooms Baths'});
    if (size > 0)
      features.add({'icon': Icons.square_foot_outlined, 'label': '$size m²'});
    if (hasParking)
      features.add({'icon': Icons.local_parking_outlined, 'label': 'Parking'});
    return features.take(4).toList();
  }

  factory Property.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data()! as Map<String, dynamic>;

    final featuresMap = data['features'] as Map<String, dynamic>? ?? {};
    final locationMap = data['location'] as Map<String, dynamic>? ?? {};

    return Property(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      type: data['type'] ?? 'Unknown',
      description: data['description'] ?? 'No description available.',
      images: List<String>.from(data['images'] ?? []),
      keywords: List<String>.from(data['searchKeywords'] ?? []),
      createdAt: data['createdAt'] ?? Timestamp.now(),
      status: data['status'] ?? 'available',
      isArchived: data['isArchived'] ?? false,
      price: data['price'] ?? 0,
      isForSale: data['isForSale'] ?? false,
      discountPrice: data['discountPrice'] ?? 0,
      hasDiscount: data['hasDiscount'] ?? false,
      location: locationMap,
      agentId: data['agentId'] ?? '',
      agentName: data['agentName'] ?? 'GuriUp Admin',
      size: featuresMap['size'] ?? 0,
      bedrooms: featuresMap['bedrooms'] ?? 0,
      bathrooms: featuresMap['bathrooms'] ?? 0,
      isFurnished: featuresMap['isFurnished'] ?? false,
      floorLevel: featuresMap['floorLevel'] ?? 0,
      hasBalcony: featuresMap['hasBalcony'] ?? false,
      hasGarden: featuresMap['hasGarden'] ?? false,
      hasPool: featuresMap['hasPool'] ?? false,
      isSingleFloor: featuresMap['isSingleFloor'] ?? false,
      hasPorch: featuresMap['hasPorch'] ?? false,
      hasKitchenette: featuresMap['hasKitchenette'] ?? false,
      hasGate: featuresMap['hasGate'] ?? false,
      waterAvailable: featuresMap['waterAvailable'] ?? false,
      workspaceArea: featuresMap['workspaceArea'] ?? 0,
      hasMeetingRoom: featuresMap['hasMeetingRoom'] ?? false,
      hasInternet: featuresMap['hasInternet'] ?? false,
      hasParking: featuresMap['hasParking'] ?? false,
      roadAccess: featuresMap['roadAccess'] ?? 'N/A',
      hasFence: featuresMap['hasFence'] ?? false,
      hasShopfront: featuresMap['hasShopfront'] ?? false,
      hasStorage: featuresMap['hasStorage'] ?? false,
      hasRestroom: featuresMap['hasRestroom'] ?? false,
      hasStage: featuresMap['hasStage'] ?? false,
      seatingCapacity: featuresMap['seatingCapacity'] ?? 0,
      hasAirConditioning: featuresMap['hasAirConditioning'] ?? false,
      shopCount: featuresMap['shopCount'] ?? 0,
      hasFoodCourt: featuresMap['hasFoodCourt'] ?? false,
      hasSecurity: featuresMap['hasSecurity'] ?? false,
      floorCount: featuresMap['floorCount'] ?? 0,
      hasElevators: featuresMap['hasElevators'] ?? false,
      isFeatured: data['featured'] ?? false,
      favoritedBy: List<String>.from(data['favoritedBy'] ?? []),
    );
  }
}

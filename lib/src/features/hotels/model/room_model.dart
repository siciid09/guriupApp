// lib/src/features/hotels/models/room_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class Room {
  final String id;

  // --- Global Query & UI Keys ---
  final String hotelId;
  final String hotelName;
  final bool isFeatured;
  final String status; // e.g., 'available', 'maintenance'

  final String roomTypeName;
  final String maxOccupancy;
  final String roomSize;
  final double pricePerNight;
  final double discountPrice;
  final List<String> images;
  final Map<String, bool> features;

  // --- Multi-Tiered Plan Logic ---
  final String planTier;
  final DateTime? planExpiryDate;

  // --- FIX: CLOSES FREE PREMIUM LOOPHOLE FOR ROOMS ---
  bool get isPremium {
    if (planTier.toLowerCase() == 'free') return false;
    if (planExpiryDate != null && DateTime.now().isAfter(planExpiryDate!)) {
      return false;
    }
    return true;
  }

  // ✅ 500-Room Capacity Booking Logic
  final Map<String, int> dailyBookings;

  // ✅ UI HELPERS
  final int adults;
  final int children;
  final int numberOfRooms;

  // ✅ PRICE MATH
  bool get hasDiscount => discountPrice > 0 && discountPrice < pricePerNight;
  double get activePrice => hasDiscount ? discountPrice : pricePerNight;

  // Helper to check if room has capacity on a specific date
  bool isAvailableOn(String dateString) {
    int currentlyBooked = dailyBookings[dateString] ?? 0;
    return currentlyBooked < numberOfRooms;
  }

  Room({
    required this.id,
    required this.hotelId,
    required this.hotelName,
    required this.isFeatured,
    required this.status,
    required this.roomTypeName,
    required this.maxOccupancy,
    required this.roomSize,
    required this.pricePerNight,
    required this.discountPrice,
    required this.images,
    required this.features,
    required this.planTier,
    this.planExpiryDate,
    required this.dailyBookings,
    required this.adults,
    required this.children,
    required this.numberOfRooms,
  });

  // Helper to get a list of features with icons for the UI
  List<Map<String, dynamic>> get featuresForUI {
    final List<Map<String, dynamic>> uiFeatures = [];
    if (features['Air Conditioning'] == true) {
      uiFeatures.add({'icon': Icons.ac_unit, 'label': 'A/C'});
    }
    if (features['TV'] == true) {
      uiFeatures.add({'icon': Icons.tv, 'label': 'TV'});
    }
    if (features['Private Bathroom'] == true) {
      uiFeatures.add({'icon': Icons.bathtub_outlined, 'label': 'Bathroom'});
    }
    if (features['Balcony'] == true) {
      uiFeatures.add({'icon': Icons.balcony, 'label': 'Balcony'});
    }
    if (features['Sea View'] == true) {
      uiFeatures.add({'icon': Icons.waves, 'label': 'Sea View'});
    }
    if (features['City View'] == true) {
      uiFeatures.add({'icon': Icons.location_city, 'label': 'City View'});
    }
    if (features['Mini Fridge'] == true) {
      uiFeatures.add({'icon': Icons.kitchen_outlined, 'label': 'Fridge'});
    }
    if (features['Safe Box'] == true) {
      uiFeatures.add({'icon': Icons.lock_outline, 'label': 'Safe'});
    }
    return uiFeatures;
  }

  factory Room.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    String occupancyString = data['maxOccupancy'] ?? '2 Adults';
    int adults = data['adults'] ?? 2;
    int children = data['children'] ?? 0;

    // ✅ Backward compatibility parsing safeguard for older DB entries
    if (data['adults'] == null || data['children'] == null) {
      try {
        if (occupancyString.contains('Adult')) {
          adults = int.parse(occupancyString.split(' ')[0]);
        }
        if (occupancyString.contains('Children')) {
          children = int.parse(occupancyString
              .split('Children')[0]
              .split(' ')
              .last
              .replaceAll(RegExp(r'[^0-9]'), ''));
        } else if (occupancyString.contains('Child')) {
          children = int.parse(occupancyString
              .split('Child')[0]
              .split(' ')
              .last
              .replaceAll(RegExp(r'[^0-9]'), ''));
        }
      } catch (e) {
        // ✅ PROBLEM 37 FIX: Changed print to debugPrint
        debugPrint('Error parsing legacy maxOccupancy: $e');
      }
    }

    return Room(
      // ✅ FIX: Supabase API Compatibility for ID parsing
      id: data['_id'] ?? data['id'] ?? doc.id,
      hotelId: data['hotelId'] ?? '',
      hotelName: data['hotelName'] ?? '',
      isFeatured: data['isFeatured'] ?? false,
      status: data['status'] ?? 'available',
      roomTypeName: data['roomTypeName'] ?? 'No Name',
      maxOccupancy: occupancyString,
      roomSize: data['roomSize'] ?? 'N/A',
      pricePerNight: (data['pricePerNight'] as num?)?.toDouble() ?? 0.0,
      discountPrice: (data['discountPrice'] as num?)?.toDouble() ?? 0.0,
      images: List<String>.from(data['images'] ?? []),
      features: Map<String, bool>.from(data['features'] ?? {}),
      planTier: data['planTier'] ?? data['planTierAtUpload'] ?? 'free',
      planExpiryDate: data['planExpiryDate'] is Timestamp 
          ? (data['planExpiryDate'] as Timestamp).toDate() 
          : (data['planExpiryDate'] is String ? DateTime.tryParse(data['planExpiryDate']) : null),
      dailyBookings: Map<String, int>.from(data['dailyBookings'] ?? {}),
      adults: adults,
      children: children,
      numberOfRooms: (data['numberOfRooms'] as num?)?.toInt() ?? 1,
    );
  }

  // ✅ Missing serialization method for updating capacities & rooms
  Map<String, dynamic> toFirestore() {
    return {
      'hotelId': hotelId,
      'hotelName': hotelName,
      'isFeatured': isFeatured,
      'status': status,
      'roomTypeName': roomTypeName,
      'maxOccupancy': maxOccupancy,
      'roomSize': roomSize,
      'pricePerNight': pricePerNight,
      'discountPrice': discountPrice,
      'images': images,
      'features': features,
      'planTier': planTier,
      'planExpiryDate':
          planExpiryDate != null ? Timestamp.fromDate(planExpiryDate!) : null,
      'dailyBookings': dailyBookings,
      'adults': adults,
      'children': children,
      'numberOfRooms': numberOfRooms,
    };
  }
}

// ─────────────────────────────────────────────────────────────
// ✅ NEW: PhysicalRoom — the actual walk-into room (101, 102...)
// Lives at: hotels/{hotelId}/physicalRooms/{physicalRoomId}
// Room (above) is now your "Room Type" — the sellable category.
// PhysicalRoom is the real unit that gets cleaned, blocked for
// maintenance, and checked a guest into.
// ─────────────────────────────────────────────────────────────
class PhysicalRoom {
  final String id;
  final String hotelId;
  final String roomTypeId;   // -> points at a Room.id (the room type)
  final String roomTypeName; // cached for display only, not source of truth

  final String roomNumber;   // "101"
  final String floor;
  final String building;
  final String notes;

  final String operationalStatus;  // active | out_of_order | out_of_service
  final String housekeepingStatus; // clean | dirty | inspected

  final String? viewOverride; // optional per-unit exception (e.g. sea view)

  final DateTime createdAt;
  final DateTime updatedAt;

  const PhysicalRoom({
    required this.id,
    required this.hotelId,
    required this.roomTypeId,
    required this.roomTypeName,
    required this.roomNumber,
    required this.floor,
    required this.building,
    required this.notes,
    required this.operationalStatus,
    required this.housekeepingStatus,
    this.viewOverride,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => operationalStatus == 'active';
  bool get isClean => housekeepingStatus == 'clean';

  factory PhysicalRoom.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PhysicalRoom(
      // ✅ FIX: Supabase API Compatibility for ID parsing
      id: data['_id'] ?? data['id'] ?? doc.id,
      hotelId: data['hotelId'] ?? '',
      roomTypeId: data['roomTypeId'] ?? '',
      roomTypeName: data['roomTypeName'] ?? '',
      roomNumber: data['roomNumber'] ?? '',
      floor: data['floor'] ?? '',
      building: data['building'] ?? '',
      notes: data['notes'] ?? '',
      operationalStatus: data['operationalStatus'] ?? 'active',
      housekeepingStatus: data['housekeepingStatus'] ?? 'clean',
      viewOverride: data['viewOverride'],
      createdAt: data['createdAt'] is Timestamp 
          ? (data['createdAt'] as Timestamp).toDate() 
          : (data['createdAt'] is String ? DateTime.tryParse(data['createdAt']) ?? DateTime.now() : DateTime.now()),
      updatedAt: data['updatedAt'] is Timestamp 
          ? (data['updatedAt'] as Timestamp).toDate() 
          : (data['updatedAt'] is String ? DateTime.tryParse(data['updatedAt']) ?? DateTime.now() : DateTime.now()),
    );
  }

Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> map = {
      'hotelId': hotelId,
      'roomTypeId': roomTypeId,
      'roomTypeName': roomTypeName,
      'roomNumber': roomNumber,
      'floor': floor,
      'building': building,
      'notes': notes,
      'operationalStatus': operationalStatus,
      'housekeepingStatus': housekeepingStatus,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };

    if (viewOverride != null) {
      map['viewoverride'] = viewOverride; // ✅ Lowercase 'o' to match DB
    }
    return map;
  }

  // ✅ API-safe JSON mapping (Strings instead of Timestamps)
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = {
      'hotelId': hotelId,
      'roomTypeId': roomTypeId,
      'roomTypeName': roomTypeName,
      'roomNumber': roomNumber,
      'floor': floor,
      'building': building,
      'notes': notes,
      'operationalStatus': operationalStatus,
      'housekeepingStatus': housekeepingStatus,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };

    if (viewOverride != null) {
      map['viewoverride'] = viewOverride; // ✅ Safely drops nulls & uses lowercase 'o'
    }
    return map;
  }
}

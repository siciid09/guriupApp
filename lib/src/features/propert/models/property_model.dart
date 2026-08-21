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
  final String? videoUrl; // Added video support
  final List<String> keywords;
  final Timestamp createdAt;
  final String status;
  final DateTime? statusChangeDate; // ✅ FIX: Added statusChangeDate field

  // --- Agent-Specific ---
  final bool isArchived;

  // --- REFACTORED: Consolidated Plan Logic ---
  final String planTier;
  final DateTime? planExpiryDate;

  // --- Pricing ---
  final num price;
  final String currency;
  final bool isForSale;
  final num discountPrice;
  final bool hasDiscount;

  // --- Location ---
  final Map<String, dynamic> location;

  // --- Agent Info ---
  final String agentId;
  final String agentName;
  final bool agentVerified; // Agent Verification Status
  final String? agentPhoto; // Agent Photo URL (Optional but useful for UI)
  final String? contactPhone; // Added for Detail Screen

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

  // --- Studio ---
  final bool kitchenIncluded;
  final bool openPlan;
  final bool hasLaundry;

  // --- Metadata ---
  final bool isFeatured;
  final List<String> favoritedBy;

  Property({
    required this.id,
    required this.title,
    required this.type,
    required this.description,
    required this.images,
    this.videoUrl,
    required this.keywords,
    required this.createdAt,
    required this.status,
    this.statusChangeDate, // ✅ FIX: Added to constructor
    required this.isArchived,

    // --- REFACTORED: Unified constructor param ---
    required this.planTier,
    this.planExpiryDate,
    required this.price,
    required this.currency,
    required this.isForSale,
    required this.discountPrice,
    required this.hasDiscount,
    required this.location,
    required this.agentId,
    required this.agentName,
    required this.agentVerified,
    this.agentPhoto,
    this.contactPhone,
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
    required this.kitchenIncluded,
    required this.openPlan,
    required this.hasLaundry,
    required this.isFeatured,
    required this.favoritedBy,
  });

  // --- REFACTORED: MATCHES WEB BACKEND LOGIC ---
  // FIX: Closes the loophole where agents get free premium if backend fails to downgrade them
  bool get isPremium {
    if (planTier.toLowerCase() == 'free') return false;
    // Strictly evaluate the expiration date if it exists
    if (planExpiryDate != null && DateTime.now().isAfter(planExpiryDate!)) {
      return false;
    }
    return true;
  }

  // Alias retained so we don't break existing UI files checking for `isPro`
  bool get isPro => isPremium || agentVerified;

  // --- GETTERS for UI display ---

  String get city => location['city'] as String? ?? 'Unknown City';
  String get area => location['area'] as String? ?? 'Unknown Area';

  LatLng? get coordinates {
    final lat = location['lat'];
    final lng = location['lng'];
    if (lat is double && lng is double) {
      return LatLng(lat, lng);
    }
    final gpsString = location['gpsCoordinates'] as String?;
    if (gpsString != null && gpsString.isNotEmpty) {
      final parts = gpsString.split(',');
      if (parts.length == 2) {
        final dLat = double.tryParse(parts[0].trim());
        final dLng = double.tryParse(parts[1].trim());
        if (dLat != null && dLng != null) {
          return LatLng(dLat, dLng);
        }
      }
    }
    return null;
  }

  String _getCurrencySymbol(String code) {
    final String upperCode = code.toUpperCase();
    const symbols = {
      'KES': 'KSh', 'ETB': 'Br', 'TZS': 'TSh', 'UGX': 'USh',
      'SOS': 'Sh', 'SLSH': 'Slsh', 'ZAR': 'R', 'NGN': '₦',
      'GHS': 'GH₵', 'RWF': 'FRw', 'USD': '\$', 'EUR': '€', 'GBP': '£'
    };
    return symbols[upperCode] ?? code;
  }

  String get displayPrice {
    final symbol = _getCurrencySymbol(currency);
    final format = NumberFormat.currency(locale: 'en_US', symbol: '$symbol ', decimalDigits: 0);
    final priceToFormat = hasValidDiscount ? discountPrice : price;
    if (isForSale) {
      return format.format(priceToFormat);
    } else {
      return '${format.format(priceToFormat)}/mo';
    }
  }

  bool get hasValidDiscount => hasDiscount && discountPrice > 0;

  String get originalPriceDisplay {
    final symbol = _getCurrencySymbol(currency);
    final format = NumberFormat.currency(locale: 'en_US', symbol: '$symbol ', decimalDigits: 0);
    return format.format(price);
  }

  // Alias 'isFeatured' to 'featured' for UI compatibility
  bool get featured => isFeatured;

  // Reconstruct the 'features' map for grouped access
  Map<String, dynamic> get features => {
        'size': size,
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'isFurnished': isFurnished,
        'floorLevel': floorLevel,
        'hasBalcony': hasBalcony,
        'hasGarden': hasGarden,
        'hasPool': hasPool,
        'isSingleFloor': isSingleFloor,
        'hasPorch': hasPorch,
        'hasKitchenette': hasKitchenette,
        'hasGate': hasGate,
        'waterAvailable': waterAvailable,
        'workspaceArea': workspaceArea,
        'hasMeetingRoom': hasMeetingRoom,
        'hasInternet': hasInternet,
        'hasParking': hasParking,
        'roadAccess': roadAccess,
        'hasFence': hasFence,
        'hasShopfront': hasShopfront,
        'hasStorage': hasStorage,
        'hasRestroom': hasRestroom,
        'hasStage': hasStage,
        'seatingCapacity': seatingCapacity,
        'hasAirConditioning': hasAirConditioning,
        'shopCount': shopCount,
        'hasFoodCourt': hasFoodCourt,
        'hasSecurity': hasSecurity,
        'floorCount': floorCount,
        'hasElevators': hasElevators,
        'kitchenIncluded': kitchenIncluded,
        'openPlan': openPlan,
        'hasLaundry': hasLaundry,
      };

  List<Map<String, dynamic>> get featuresForUI {
    List<Map<String, dynamic>> featuresList = [];
    if (bedrooms > 0)
      featuresList.add({'icon': Icons.bed_outlined, 'label': '$bedrooms Beds'});
    if (bathrooms > 0)
      featuresList
          .add({'icon': Icons.bathtub_outlined, 'label': '$bathrooms Baths'});
    if (size > 0)
      featuresList
          .add({'icon': Icons.square_foot_outlined, 'label': '$size m²'});
    if (hasParking)
      featuresList
          .add({'icon': Icons.local_parking_outlined, 'label': 'Parking'});
    return featuresList.take(4).toList();
  }

  factory Property.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data()! as Map<String, dynamic>;

    final featuresMap = data['features'] as Map<String, dynamic>? ?? {};
    final locationMap = data['location'] as Map<String, dynamic>? ?? {};

    return Property(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      type: data['type'] ?? 'Unknown',
      description: data['description'] ?? '',
      images: List<String>.from(data['images'] ?? []),
      videoUrl: data['videoUrl'],
      keywords: List<String>.from(data['searchKeywords'] ?? []),
      createdAt: data['createdAt'] ?? Timestamp.now(),
      status: data['status'] ?? 'available',

      statusChangeDate: (data['statusChangeDate'] as Timestamp?)
          ?.toDate(), // ✅ FIX: Added to parsing

      isArchived: data['isArchived'] ?? false,

      // --- REFACTORED: Map existing DB field to the new consolidated model logic ---
      planTier: data['planTier'] ?? data['planTierAtUpload'] ?? 'free',
      planExpiryDate: (data['planExpiryDate'] as Timestamp?)?.toDate(),

      price: (data['price'] as num?) ?? 0,
      currency: data['currency']?.toString() ?? '\$',
      isForSale: data['isForSale'] ?? false,
      discountPrice: (data['discountPrice'] as num?) ?? 0,
      hasDiscount: data['hasDiscount'] ?? false,
      location: locationMap,
      agentId: data['agentId'] ?? '',
      agentName: data['agentName'] ?? 'GuriUp Admin',
      agentVerified: data['agentVerified'] ?? false,
      agentPhoto: data['agentPhoto'],
      contactPhone: data['contactPhone'] ?? data['agentPhone'],

      // ✅ Cross-platform sync. Checks root level first (Web), then falls back to features map (Flutter)
      size: (data['area'] as num?) ??
          (data['size'] as num?) ??
          (featuresMap['size'] as num?) ??
          0,
      bedrooms: (data['bedrooms'] as num?)?.toInt() ??
          (featuresMap['bedrooms'] as num?)?.toInt() ??
          0,
      bathrooms: (data['bathrooms'] as num?)?.toInt() ??
          (featuresMap['bathrooms'] as num?)?.toInt() ??
          0,
      isFurnished: featuresMap['isFurnished'] ?? false,
      floorLevel: (featuresMap['floorLevel'] as num?)?.toInt() ?? 0,
      hasBalcony: featuresMap['hasBalcony'] ?? false,
      hasGarden: featuresMap['hasGarden'] ?? false,
      hasPool: featuresMap['hasPool'] ?? false,
      isSingleFloor: featuresMap['isSingleFloor'] ?? false,
      hasPorch: featuresMap['hasPorch'] ?? false,
      hasKitchenette: featuresMap['hasKitchenette'] ?? false,
      hasGate: featuresMap['hasGate'] ?? false,
      waterAvailable: featuresMap['waterAvailable'] ?? false,
      workspaceArea: (featuresMap['workspaceArea'] as num?) ?? 0,
      hasMeetingRoom: featuresMap['hasMeetingRoom'] ?? false,
      hasInternet: featuresMap['hasInternet'] ?? false,
      hasParking: featuresMap['hasParking'] ?? false,
      roadAccess: featuresMap['roadAccess'] ?? 'Paved',
      hasFence: featuresMap['hasFence'] ?? false,
      hasShopfront: featuresMap['hasShopfront'] ?? false,
      hasStorage: featuresMap['hasStorage'] ?? false,
      hasRestroom: featuresMap['hasRestroom'] ?? false,
      hasStage: featuresMap['hasStage'] ?? false,
      seatingCapacity: (featuresMap['seatingCapacity'] as num?)?.toInt() ?? 0,
      hasAirConditioning: featuresMap['hasAirConditioning'] ?? false,
      shopCount: (featuresMap['shopCount'] as num?)?.toInt() ?? 0,
      hasFoodCourt: featuresMap['hasFoodCourt'] ?? false,
      hasSecurity: featuresMap['hasSecurity'] ?? false,
      floorCount: (featuresMap['floorCount'] as num?)?.toInt() ?? 0,
      hasElevators: featuresMap['hasElevators'] ?? false,
      kitchenIncluded: featuresMap['kitchenIncluded'] ?? false,
      openPlan: featuresMap['openPlan'] ?? false,
      hasLaundry: featuresMap['hasLaundry'] ?? false,

      isFeatured: data['featured'] ?? false,
      favoritedBy: List<String>.from(data['favoritedBy'] ?? []),
    );
  }

  // ✅ ADDED: API JSON Parser
  factory Property.fromJson(Map<String, dynamic> data) {
    final locationMap = data['location'] as Map<String, dynamic>? ?? {};
    
    // Safely parse timestamps from ISO strings to Firestore Timestamps for backward compatibility
    Timestamp parsedCreatedAt = Timestamp.now();
    if (data['createdAt'] != null) {
      try {
        parsedCreatedAt = Timestamp.fromDate(DateTime.parse(data['createdAt']));
      } catch (e) {
        debugPrint("Error parsing createdAt: $e");
      }
    }

    return Property(
      id: data['id'] ?? data['_id'] ?? '',
      title: data['title'] ?? data['name'] ?? 'No Title',
      type: data['type'] ?? data['propertyType'] ?? 'Unknown',
      description: data['description'] ?? data['details'] ?? '',
      images: List<String>.from(data['images'] ?? []),
      videoUrl: data['videoUrl'],
      keywords: List<String>.from(data['keywords'] ?? data['searchKeywords'] ?? []),
      createdAt: parsedCreatedAt,
      status: data['status'] ?? 'available',
      statusChangeDate: data['statusChangeDate'] != null ? DateTime.tryParse(data['statusChangeDate']) : null,
      isArchived: data['isArchived'] ?? data['is_archived'] ?? false,
      planTier: data['agentPlanTier'] ?? data['planTier'] ?? 'free',
      planExpiryDate: data['planExpiryDate'] != null ? DateTime.tryParse(data['planExpiryDate']) : null,
      price: (data['price'] as num?) ?? 0,
      currency: data['currency']?.toString() ?? 'USD',
      isForSale: data['isForSale'] ?? data['is_for_sale'] ?? false,
      discountPrice: (data['discountPrice'] ?? data['discount_price'] as num?) ?? 0,
      hasDiscount: data['hasDiscount'] ?? data['has_discount'] ?? false,
      location: locationMap,
      agentId: data['agentId'] ?? data['agent_id'] ?? '',
      agentName: data['agentName'] ?? 'Unknown Agent',
      agentVerified: data['agentVerified'] ?? false,
      agentPhoto: data['agentPhoto'] ?? data['profileImageUrl'],
      contactPhone: data['agentPhone'] ?? data['contactPhone'],
      
      // ✅ Map direct properties or fallback to features
      size: (data['area'] as num?) ?? (data['size'] as num?) ?? 0,
      bedrooms: (data['bedrooms'] as num?)?.toInt() ?? 0,
      bathrooms: (data['bathrooms'] as num?)?.toInt() ?? 0,
      isFurnished: (data['amenities'] as List?)?.contains('Furnished') ?? false,
      floorLevel: (data['floorLevel'] as num?)?.toInt() ?? 0,
      hasBalcony: data['hasBalcony'] ?? false,
      hasGarden: data['hasGarden'] ?? false,
      hasPool: (data['amenities'] as List?)?.contains('Swimming Pool') ?? false,
      isSingleFloor: data['isSingleFloor'] ?? false,
      hasPorch: data['hasPorch'] ?? false,
      hasKitchenette: data['hasKitchenette'] ?? false,
      hasGate: data['hasGate'] ?? false,
      waterAvailable: data['waterAvailable'] ?? false,
      workspaceArea: (data['workspaceArea'] as num?) ?? 0,
      hasMeetingRoom: data['hasMeetingRoom'] ?? false,
      hasInternet: data['hasInternet'] ?? false,
      hasParking: (data['amenities'] as List?)?.contains('Parking') ?? false,
      roadAccess: data['roadAccess'] ?? 'Paved',
      hasFence: data['hasFence'] ?? false,
      hasShopfront: data['hasShopfront'] ?? false,
      hasStorage: data['hasStorage'] ?? false,
      hasRestroom: data['hasRestroom'] ?? false,
      hasStage: data['hasStage'] ?? false,
      seatingCapacity: (data['seatingCapacity'] as num?)?.toInt() ?? 0,
      hasAirConditioning: data['hasAirConditioning'] ?? false,
      shopCount: (data['shopCount'] as num?)?.toInt() ?? 0,
      hasFoodCourt: data['hasFoodCourt'] ?? false,
      hasSecurity: data['hasSecurity'] ?? false,
      floorCount: (data['floorCount'] as num?)?.toInt() ?? 0,
      hasElevators: data['hasElevators'] ?? false,
      kitchenIncluded: data['kitchenIncluded'] ?? false,
      openPlan: data['openPlan'] ?? false,
      hasLaundry: data['hasLaundry'] ?? false,
      isFeatured: data['featured'] ?? data['isFeatured'] ?? false,
      favoritedBy: List<String>.from(data['favoritedBy'] ?? []),
    );
  }

  // ✅ FIX: Getter to prevent compile errors in admin dashboards
  String get formattedStatusChangeDate {
    if (statusChangeDate != null) {
      return DateFormat('MMM dd, yyyy').format(statusChangeDate!);
    }
    return 'Date unavailable';
  }
}
// lib/src/features/hotels/models/restaurant_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';

class Restaurant {
  final String id;

  // --- Global Query Keys ---
  final String hotelId;
  final String hotelName;
  final bool isFeatured;

  // --- Core Details ---
  final String name;
  final String description;
  final String cuisineType;
  final String restaurantType;
  final String priceLevel; // e.g., "$$$"
  final bool isPublic;
  final List<String> images;
  final List<String> tags;
  final String status; // e.g., "active"

  // --- Nested Data ---
  final OperatingHours operatingHours;
  final ContactInfo contact;
  final MenuData menu;
  
  // ✅ FIX: Added to hold the JSONB array returned by the API
  final List<dynamic> menuItems;

  Restaurant({
    required this.id,
    required this.hotelId,
    required this.hotelName,
    required this.isFeatured,
    required this.name,
    required this.description,
    required this.cuisineType,
    required this.restaurantType,
    required this.priceLevel,
    required this.isPublic,
    required this.images,
    required this.tags,
    required this.status,
    required this.operatingHours,
    required this.contact,
    required this.menu,
    required this.menuItems,
  });

  factory Restaurant.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    return Restaurant(
      // ✅ FIX: Supabase API Compatibility for ID parsing
      id: data['_id'] ?? data['id'] ?? doc.id,
      hotelId: data['hotelId'] ?? '',
      hotelName: data['hotelName'] ?? '',
      isFeatured: data['isFeatured'] ?? false,
      name: data['name'] ?? 'No Name',
      description: data['description'] ?? '',
      cuisineType: data['cuisineType'] ?? '',
      restaurantType: data['restaurantType'] ?? '',
      priceLevel: data['priceLevel'] ?? '\$\$',
      isPublic: data['isPublic'] ?? true,
      images: List<String>.from(data['images'] ?? []),
      tags: List<String>.from(data['tags'] ?? []),
      status: data['status'] ?? 'active',
      operatingHours: OperatingHours.fromMap(data['operatingHours'] ?? {}),
      contact: ContactInfo.fromMap(data['contact'] ?? {}),
      menu: MenuData.fromMap(data['menu'] ?? {}),
      // ✅ FIX: Extract JSONB array locally instead of relying on a subcollection
      menuItems: data['menuItems'] != null ? List<dynamic>.from(data['menuItems']) : [],
    );
  }
}

class OperatingHours {
  final String monday;
  final String tuesday;
  final String wednesday;
  final String thursday;
  final String friday;
  final String saturday;
  final String sunday;
  final bool allDay;
  final String note;

  OperatingHours({
    this.monday = 'Closed',
    this.tuesday = 'Closed',
    this.wednesday = 'Closed',
    this.thursday = 'Closed',
    this.friday = 'Closed',
    this.saturday = 'Closed',
    this.sunday = 'Closed',
    this.allDay = false,
    this.note = '',
  });

  factory OperatingHours.fromMap(Map<String, dynamic> map) {
    return OperatingHours(
      monday: map['monday'] ?? 'Closed',
      tuesday: map['tuesday'] ?? 'Closed',
      wednesday: map['wednesday'] ?? 'Closed',
      thursday: map['thursday'] ?? 'Closed',
      friday: map['friday'] ?? 'Closed',
      saturday: map['saturday'] ?? 'Closed',
      sunday: map['sunday'] ?? 'Closed',
      allDay: map['allDay'] ?? false,
      note: map['note'] ?? '',
    );
  }
}

class ContactInfo {
  final String phone;
  final String extension;
  final String whatsapp;

  ContactInfo({
    required this.phone,
    required this.extension,
    required this.whatsapp,
  });

  factory ContactInfo.fromMap(Map<String, dynamic> map) {
    return ContactInfo(
      phone: map['phone'] ?? '',
      extension: map['extension'] ?? '',
      whatsapp: map['whatsapp'] ?? '',
    );
  }
}

class MenuData {
  final String pdfUrl;
  final List<Map<String, dynamic>> highlights;

  MenuData({
    required this.pdfUrl,
    required this.highlights,
  });

  factory MenuData.fromMap(Map<String, dynamic> map) {
    return MenuData(
      pdfUrl: map['pdfUrl'] ?? '',
      highlights: List<Map<String, dynamic>>.from(map['highlights'] ?? []),
    );
  }
}

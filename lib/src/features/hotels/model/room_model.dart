// lib/src/features/hotels/models/room_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class Room {
  final String id;
  final String roomTypeName;
  final String maxOccupancy;
  final String roomSize;
  final double pricePerNight;
  final double discountPrice;
  final List<String> images;
  final Map<String, bool> features;

  Room({
    required this.id,
    required this.roomTypeName,
    required this.maxOccupancy,
    required this.roomSize,
    required this.pricePerNight,
    required this.discountPrice,
    required this.images,
    required this.features,
  });

  // Helper to get a list of features with icons for the UI
  List<Map<String, dynamic>> get featuresForUI {
    final List<Map<String, dynamic>> uiFeatures = [];
    if (features['Air Conditioning'] == true)
      uiFeatures.add({'icon': Icons.ac_unit, 'label': 'A/C'});
    if (features['TV'] == true)
      uiFeatures.add({'icon': Icons.tv, 'label': 'TV'});
    if (features['Private Bathroom'] == true)
      uiFeatures.add({'icon': Icons.bathtub_outlined, 'label': 'Bathroom'});
    if (features['Balcony'] == true)
      uiFeatures.add({'icon': Icons.balcony, 'label': 'Balcony'});
    if (features['Sea View'] == true)
      uiFeatures.add({'icon': Icons.waves, 'label': 'Sea View'});
    if (features['City View'] == true)
      uiFeatures.add({'icon': Icons.location_city, 'label': 'City View'});
    if (features['Mini Fridge'] == true)
      uiFeatures.add({'icon': Icons.kitchen_outlined, 'label': 'Fridge'});
    if (features['Safe Box'] == true)
      uiFeatures.add({'icon': Icons.lock_outline, 'label': 'Safe'});
    return uiFeatures;
  }

  factory Room.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    return Room(
      id: doc.id,
      roomTypeName: data['roomTypeName'] ?? 'No Name',
      maxOccupancy: data['maxOccupancy'] ?? '',
      roomSize: data['roomSize'] ?? '',
      pricePerNight: (data['pricePerNight'] as num?)?.toDouble() ?? 0.0,
      discountPrice: (data['discountPrice'] as num?)?.toDouble() ?? 0.0,
      images: List<String>.from(data['images'] ?? []),
      // Convert the Map<String, dynamic> from Firestore to Map<String, bool>
      features: Map<String, bool>.from(data['features'] ?? {}),
    );
  }
}

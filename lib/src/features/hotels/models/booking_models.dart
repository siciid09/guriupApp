// lib/src/features/hotels/models/booking_models.dart
// FINAL: This file now contains the corrected Booking model.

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
  final int numberOfRooms;
  final int adults;
  final int children;

  Room({
    required this.id,
    required this.roomTypeName,
    required this.maxOccupancy,
    required this.roomSize,
    required this.pricePerNight,
    required this.discountPrice,
    required this.images,
    required this.features,
    required this.numberOfRooms,
    required this.adults,
    required this.children,
  });

  factory Room.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    String occupancyString = data['maxOccupancy'] ?? '1 Adult';
    int adults = 1;
    int children = 0;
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
      print('Error parsing maxOccupancy: $e');
    }
    return Room(
      id: doc.id,
      roomTypeName: data['roomTypeName'] ?? 'Unnamed Room',
      maxOccupancy: occupancyString,
      roomSize: data['roomSize'] ?? 'N/A',
      pricePerNight: (data['pricePerNight'] as num?)?.toDouble() ?? 0.0,
      discountPrice: (data['discountPrice'] as num?)?.toDouble() ?? 0.0,
      images: List<String>.from(data['images'] ?? []),
      features: Map<String, bool>.from(data['features'] ?? {}),
      numberOfRooms: (data['numberOfRooms'] as num?)?.toInt() ?? 1,
      adults: adults,
      children: children,
    );
  }

  List<Map<String, dynamic>> get featuresForUI {
    List<Map<String, dynamic>> uiFeatures = [];
    features.forEach((key, value) {
      if (value == true) {
        IconData icon = Icons.check;
        if (key == 'Air Conditioning') icon = Icons.ac_unit;
        if (key == 'TV') icon = Icons.tv;
        if (key == 'Private Bathroom') icon = Icons.bathtub_outlined;
        if (key == 'Balcony') icon = Icons.balcony;
        if (key == 'Sea View') icon = Icons.waves;
        if (key == 'City View') icon = Icons.location_city;
        if (key == 'Mini Fridge') icon = Icons.kitchen_outlined;
        if (key == 'Safe Box') icon = Icons.lock_outline;
        uiFeatures.add({'icon': icon, 'label': key});
      }
    });
    return uiFeatures;
  }

  double get activePrice => (discountPrice > 0 && discountPrice < pricePerNight)
      ? discountPrice
      : pricePerNight;

  bool get hasDiscount => (discountPrice > 0 && discountPrice < pricePerNight);
}

class Review {
  final String id;
  final String userName;
  final String comment;
  final double rating;
  final DateTime createdAt;
  final String? userId;

  Review({
    required this.id,
    required this.userName,
    required this.comment,
    required this.rating,
    required this.createdAt,
    this.userId,
  });

  factory Review.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Review(
      id: doc.id,
      userName: data['userName'] ?? 'Anonymous',
      comment: data['comment'] ?? '',
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      userId: data['userId'],
    );
  }
}

class Booking {
  final String id;
  final String hotelId;
  final String hotelName;
  final String roomId;
  final String roomName;
  final String userName;
  final String userPhone;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final int adults;
  final int children;
  final int roomsBooked;
  final double totalAmount;
  final String paymentStatus;
  final String? paymentMethod;
  final DateTime createdAt;
  final String userId;

  Booking({
    required this.id,
    required this.hotelId,
    required this.hotelName,
    required this.roomId,
    required this.roomName,
    required this.userName,
    required this.userPhone,
    required this.checkInDate,
    required this.checkOutDate,
    required this.adults,
    required this.children,
    required this.roomsBooked,
    required this.totalAmount,
    this.paymentStatus = 'pending',
    this.paymentMethod,
    required this.createdAt,
    required this.userId,
  });

  // FIX: Added the missing toFirestore method
  Map<String, dynamic> toFirestore() {
    return {
      'hotelId': hotelId,
      'hotelName': hotelName,
      'roomId': roomId,
      'roomName': roomName,
      'userName': userName,
      'userPhone': userPhone,
      'checkInDate': Timestamp.fromDate(checkInDate),
      'checkOutDate': Timestamp.fromDate(checkOutDate),
      'adults': adults,
      'children': children,
      'roomsBooked': roomsBooked,
      'totalAmount': totalAmount,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      'createdAt': Timestamp.fromDate(createdAt),
      'userId': userId,
    };
  }

  factory Booking.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Booking(
      id: doc.id,
      hotelId: data['hotelId'] ?? '',
      hotelName: data['hotelName'] ?? '',
      roomId: data['roomId'] ?? '',
      roomName: data['roomName'] ?? '',
      userName: data['userName'] ?? '',
      userPhone: data['userPhone'] ?? '',
      checkInDate: (data['checkInDate'] as Timestamp).toDate(),
      checkOutDate: (data['checkOutDate'] as Timestamp).toDate(),
      adults: (data['adults'] as num?)?.toInt() ?? 0,
      children: (data['children'] as num?)?.toInt() ?? 0,
      roomsBooked: (data['roomsBooked'] as num?)?.toInt() ?? 0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      paymentStatus: data['paymentStatus'] ?? 'pending',
      paymentMethod: data['paymentMethod'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      userId: data['userId'] ?? '',
    );
  }
}

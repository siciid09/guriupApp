// lib/src/features/hotels/models/booking_models.dart
// FINAL: This file now contains the corrected Booking and Review models, exporting Room from room_model.dart.

import 'package:cloud_firestore/cloud_firestore.dart';

// ✅ FIX: Export the single source of truth for Room model to prevent silent data mismatches
// ⚠️ CHECK THIS: fixed "model" -> "models" to match room_model.dart's own
// header comment. Confirm this matches your real folder before saving.
export 'package:guriup/src/features/hotels/model/room_model.dart'
    show Room, PhysicalRoom;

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
      id: data['_id'] ?? data['id'] ?? doc.id,
      userName: data['userName'] ?? 'Anonymous',
      comment: data['comment'] ?? '',
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      createdAt: data['createdAt'] is Timestamp 
          ? (data['createdAt'] as Timestamp).toDate() 
          : (data['createdAt'] is String ? DateTime.tryParse(data['createdAt']) ?? DateTime.now() : DateTime.now()),
      userId: data['userId'],
    );
  }
}

class Booking {
  final String id;
  final String hotelId;
  final String hotelName;
  final String roomId; // = the RoomType id (kept for backward-compat)
  final String roomName;
  // ✅ NEW: which exact physical room (101, 102...) this stay is in.
  // Null until the hotel assigns one — that's expected and fine.
  final String? physicalRoomId;
  final String userName;
  final String userPhone;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final int adults;
  final int children;
  final int roomsBooked;
  final double totalAmount;
  final String status;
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
    this.physicalRoomId,
    required this.userName,
    required this.userPhone,
    required this.checkInDate,
    required this.checkOutDate,
    required this.adults,
    required this.children,
    required this.roomsBooked,
    required this.totalAmount,
    this.status = 'pending',
    this.paymentStatus = 'pending',
    this.paymentMethod,
    required this.createdAt,
    required this.userId,
  });

  // ✅ roomId IS the room type id today — this getter just gives it the
  // correct name in new code without touching your Firestore schema.
  String get roomTypeId => roomId;

  // ✅ HELPER GETTERS FOR UI
  bool get isCancelled =>
      status.toLowerCase() == 'cancelled' ||
      paymentStatus.toLowerCase() == 'cancelled';
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isAssignedToRoom =>
      physicalRoomId != null && physicalRoomId!.isNotEmpty;

  Map<String, dynamic> toFirestore() {
    return {
      'hotelId': hotelId,
      'hotelName': hotelName,
      'roomId': roomId,
      'roomName': roomName,
      'physicalRoomId': physicalRoomId,
      'userName': userName,
      'userPhone': userPhone,
      'checkInDate': Timestamp.fromDate(checkInDate),
      'checkOutDate': Timestamp.fromDate(checkOutDate),
      'adults': adults,
      'children': children,
      'roomsBooked': roomsBooked,
      'totalAmount': totalAmount,
      'status': status,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      'createdAt': Timestamp.fromDate(createdAt),
      'userId': userId,
    };
  }

  factory Booking.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    
    DateTime safeParseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return Booking(
      id: data['_id'] ?? data['id'] ?? doc.id,
      hotelId: data['hotelId'] ?? '',
      hotelName: data['hotelName'] ?? '',
      roomId: data['roomId'] ?? '',
      roomName: data['roomName'] ?? '',
      physicalRoomId: data['physicalRoomId'],
      userName: data['userName'] ?? '',
      userPhone: data['userPhone'] ?? '',
      checkInDate: safeParseDate(data['checkInDate'] ?? data['checkIn']),
      checkOutDate: safeParseDate(data['checkOutDate'] ?? data['checkOut']),
      adults: (data['adults'] as num?)?.toInt() ?? 0,
      children: (data['children'] as num?)?.toInt() ?? 0,
      roomsBooked: (data['roomsBooked'] as num?)?.toInt() ?? 0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      status: data['status'] ?? 'pending',
      paymentStatus: data['paymentStatus'] ?? 'pending',
      paymentMethod: data['paymentMethod'],
      createdAt: safeParseDate(data['createdAt']),
      userId: data['userId'] ?? '',
    );
  }
}

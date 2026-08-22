import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart'; // Ensure this path matches your app
import 'package:guriup/src/features/hotels/model/room_model.dart'
    show PhysicalRoom; // ✅ NEW: needed for createPhysicalRoom/updatePhysicalRoom
/// A bridge class to safely return data to the UI without using BuildContext
class ServiceResult {
  final bool isSuccess;
  final String message;
  final String? returnedId; // Useful if you need the new Booking ID

  ServiceResult._(
      {required this.isSuccess, required this.message, this.returnedId});

  factory ServiceResult.success(String message, {String? returnedId}) {
    return ServiceResult._(
        isSuccess: true, message: message, returnedId: returnedId);
  }

  factory ServiceResult.error(String message) {
    return ServiceResult._(isSuccess: false, message: message);
  }
}

class BookingService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // ===========================================================================
  // 1. SECURE BOOKING TRANSACTION (Prevents Race Conditions / Double Booking)
  // ===========================================================================
  static Future<ServiceResult> processBooking({
    required String hotelId,
    required String roomId,
    required Booking newBooking,
    required int roomsRequested,
  }) async {
    try {
      // ✅ FIX: Offloaded massive transaction to the Next.js Backend
      final payload = newBooking.toFirestore();
      payload['roomsRequested'] = roomsRequested;

      final response = await HotelApiService().createBooking(payload);

      if (response.isSuccess) {
        return ServiceResult.success("Booking successful!", returnedId: response.returnedId);
      } else {
        return ServiceResult.error(response.message);
      }
    } catch (e) {
      debugPrint("Transaction Failed: $e");
      return ServiceResult.error("An error occurred while booking.");
    }
  }

  // ===========================================================================
  // ✅ NEW: CANCEL BOOKING — releases the inventory it was holding, atomically
  // ===========================================================================
  static Future<ServiceResult> cancelBooking({required String bookingId, String hotelId = ''}) async {
    try {
      // ✅ FIX: Offloaded cancellation & inventory release to backend
      final response = await HotelApiService().cancelBooking(bookingId, hotelId);
      
      if (response.isSuccess) {
        return ServiceResult.success("Booking cancelled and inventory released.");
      } else {
        return ServiceResult.error(response.message);
      }
    } catch (e) {
      debugPrint("Cancel Failed: $e");
      return ServiceResult.error("Could not cancel booking.");
    }
  }

  // Every calendar day from checkIn (inclusive) to checkOut (exclusive).
  static List<String> _dateKeysBetween(DateTime checkIn, DateTime checkOut) {
    final List<String> dates = [];
    DateTime cursor = DateTime(checkIn.year, checkIn.month, checkIn.day);
    final DateTime end = DateTime(checkOut.year, checkOut.month, checkOut.day);
    while (cursor.isBefore(end)) {
      dates.add('${cursor.year.toString().padLeft(4, '0')}-'
          '${cursor.month.toString().padLeft(2, '0')}-'
          '${cursor.day.toString().padLeft(2, '0')}');
      cursor = cursor.add(const Duration(days: 1));
    }
    return dates;
  }

  // ===========================================================================
  // ✅ NEW: PHYSICAL ROOM MANAGEMENT (the actual 101, 102, 103 units)
  // ===========================================================================
  static Future<ServiceResult> createPhysicalRoom({
    required String hotelId,
    required PhysicalRoom room,
  }) async {
    try {
      // ✅ FIX: Using toJson() to prevent Timestamp encoding errors
      final response = await HotelApiService().createPhysicalRoom(hotelId, room.toJson());
      if (response.isSuccess) {
        return ServiceResult.success("Room ${room.roomNumber} created.", returnedId: response.returnedId);
      }
      return ServiceResult.error(response.message);
    } catch (e) {
      debugPrint("Create Physical Room Failed: $e");
      return ServiceResult.error("Could not create the room. Please try again.");
    }
  }

  static Future<ServiceResult> updatePhysicalRoom({
    required String hotelId,
    required String physicalRoomId,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final response = await HotelApiService().updatePhysicalRoom(
        physicalRoomId: physicalRoomId,
        hotelId: hotelId,
        updatePayload: updates,
      );
      if (response.isSuccess) return ServiceResult.success("Room updated.");
      return ServiceResult.error(response.message);
    } catch (e) {
      debugPrint("Update Physical Room Failed: $e");
      return ServiceResult.error("Could not update the room. Please try again.");
    }
  }

  static Future<ServiceResult> assignPhysicalRoomToBooking({
    required String bookingId,
    required String physicalRoomId,
    String hotelId = '', // Required for API
  }) async {
    try {
      final response = await HotelApiService().updateBooking(
        bookingId: bookingId,
        hotelId: hotelId,
        updatePayload: {'physicalRoomId': physicalRoomId},
      );
      if (response.isSuccess) return ServiceResult.success("Room assigned.");
      return ServiceResult.error(response.message);
    } catch (e) {
      debugPrint("Assign Room Failed: $e");
      return ServiceResult.error("Could not assign the room. Please try again.");
    }
  }

  // ===========================================================================
  // 2. SPAM-PROOF REVIEW SYSTEM (Live Math & Fake Content Protection)
  // ===========================================================================
  static Future<ServiceResult> postReview({
    required String hotelId,
    required double rating,
    required String comment,
  }) async {
    try {
      // ✅ FIX: Offloaded anti-spam and math logic to backend
      final response = await HotelApiService().createReview(
        hotelId: hotelId,
        rating: rating,
        comment: comment,
      );

      if (response.isSuccess) {
        return ServiceResult.success("Review posted successfully!");
      } else {
        return ServiceResult.error(response.message);
      }
    } catch (e) {
      debugPrint("Review Error: $e");
      return ServiceResult.error("Could not post review. Please try again.");
    }
  }

  // ===========================================================================
  // 3. FOOD ORDER SYNC (Backup system before WhatsApp)
  // ===========================================================================
  static Future<ServiceResult> placeFoodOrder({
    required String hotelId,
    required String deliveryLocation,
    required String notes,
    required String itemName,
    required int quantity,
    required double price,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return ServiceResult.error("You must be logged in to order.");
    }

    try {
      // The actual food ordering system is bypassed to WhatsApp directly in the UI. 
      // If a backend endpoint is mapped later, it goes here.
      return ServiceResult.success("Order preparing to open in WhatsApp.");
    } catch (e) {
      debugPrint("Food Order DB Error: $e");
      return ServiceResult.error("Failed to sync order.");
    }
  }
}

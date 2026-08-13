import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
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
      final roomRef =
          _db.collection('hotels').doc(hotelId).collection('rooms').doc(roomId);
      final bookingRef = _db.collection('bookings').doc(); // Generate new ID

      // Assign the generated ID to the booking model
      final bookingData = newBooking.toFirestore();
      bookingData['id'] = bookingRef.id;

      // ✅ Every calendar night this stay covers ("yyyy-MM-dd"). Checkout
      // day itself is not consumed — standard hotel convention.
      final List<String> stayDates =
          _dateKeysBetween(newBooking.checkInDate, newBooking.checkOutDate);

      if (stayDates.isEmpty) {
        return ServiceResult.error("Check-out date must be after check-in date.");
      }

      // Fetch physical rooms to calculate true dynamic capacity for maintenance blocks before transaction
      final physicalRoomsSnap = await _db
          .collection('hotels')
          .doc(hotelId)
          .collection('physicalRooms')
          .where('roomTypeId', isEqualTo: roomId)
          .get();
          
      final physicalRooms = physicalRoomsSnap.docs;

      await _db.runTransaction((transaction) async {
        // 1. Read the current room data INSIDE the transaction
        final roomSnapshot = await transaction.get(roomRef);

        if (!roomSnapshot.exists) {
          throw Exception("Room does not exist.");
        }

        final roomData = roomSnapshot.data() as Map<String, dynamic>;

        if (roomData['status'] != 'published') {
          throw Exception("This room is no longer available.");
        }

        final int baseCapacity = physicalRooms.isNotEmpty ? physicalRooms.length : ((roomData['numberOfRooms'] as num?)?.toInt() ?? 1);
        final Map<String, dynamic> dailyBookings =
            Map<String, dynamic>.from(roomData['dailyBookings'] ?? {});

        // 2. Real capacity check — EVERY night of the stay must have room
        final Map<String, int> updatedDailyBookings = {};
        for (final dateKey in stayDates) {
          final checkDate = DateTime.parse(dateKey);
          int roomsInMaintenance = 0;
          
          for (var pr in physicalRooms) {
            final prData = pr.data();
            if (prData['operationalStatus'] == 'maintenance' && prData['maintenanceStart'] != null && prData['maintenanceEnd'] != null) {
              final start = (prData['maintenanceStart'] as Timestamp).toDate();
              final end = (prData['maintenanceEnd'] as Timestamp).toDate();
              final mStart = DateTime(start.year, start.month, start.day);
              final mEnd = DateTime(end.year, end.month, end.day);
              
              if ((checkDate.isAtSameMomentAs(mStart) || checkDate.isAfter(mStart)) &&
                  (checkDate.isAtSameMomentAs(mEnd) || checkDate.isBefore(mEnd))) {
                roomsInMaintenance++;
              }
            }
          }
          
          final int effectiveMaxRooms = baseCapacity - roomsInMaintenance;
          if (effectiveMaxRooms <= 0) {
             throw Exception("All rooms are out of order/maintenance on $dateKey.");
          }

          final int currentlyBooked = (dailyBookings[dateKey] as num?)?.toInt() ?? 0;
          final int afterThisBooking = currentlyBooked + roomsRequested;

          if (afterThisBooking > effectiveMaxRooms) {
            throw Exception("Sold out on $dateKey — only ${effectiveMaxRooms - currentlyBooked} room(s) left.");
          }
          updatedDailyBookings[dateKey] = afterThisBooking;
        }

        // 3. Write the new booking
        transaction.set(bookingRef, bookingData);

        // 4. Lock in the updated per-night counts, atomically
        final Map<String, dynamic> mergedDailyBookings = {
          ...dailyBookings,
          ...updatedDailyBookings,
        };
        transaction.update(roomRef, {'dailyBookings': mergedDailyBookings});

        // 5. Create real-time notification for the Hotel Admin
        final hotelSnapshot = await transaction.get(_db.collection('hotels').doc(hotelId));
        final adminId = hotelSnapshot.data()?['hotelAdminId'] ?? hotelId;

        final notificationRef = _db.collection('notifications').doc();
        transaction.set(notificationRef, {
          'userId': adminId, // Targets the hotel admin's notification feed
          'title': 'New Booking! 🎉',
          'body': '${newBooking.userName} booked ${newBooking.roomName}.',
          'type': 'booking_confirmation', // Matches your NotificationType model
          'hotelId': hotelId,
          'bookingId': bookingRef.id,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      return ServiceResult.success("Booking successful!",
          returnedId: bookingRef.id);
    } catch (e) {
      debugPrint("Transaction Failed: $e");
      return ServiceResult.error(e.toString().replaceAll('Exception: ', ''));
    }
  }

  // ===========================================================================
  // ✅ NEW: CANCEL BOOKING — releases the inventory it was holding, atomically
  // ===========================================================================
  static Future<ServiceResult> cancelBooking({required String bookingId}) async {
    try {
      final bookingRef = _db.collection('bookings').doc(bookingId);

      await _db.runTransaction((transaction) async {
        final bookingSnap = await transaction.get(bookingRef);
        if (!bookingSnap.exists) throw Exception("Booking not found.");

        final booking = Booking.fromFirestore(bookingSnap);
        if (booking.isCancelled) {
          throw Exception("This booking is already cancelled.");
        }

        final roomRef = _db
            .collection('hotels')
            .doc(booking.hotelId)
            .collection('rooms')
            .doc(booking.roomId);
        final roomSnap = await transaction.get(roomRef);

        if (roomSnap.exists) {
          final roomData = roomSnap.data() as Map<String, dynamic>;
          final Map<String, dynamic> dailyBookings =
              Map<String, dynamic>.from(roomData['dailyBookings'] ?? {});
          final stayDates =
              _dateKeysBetween(booking.checkInDate, booking.checkOutDate);

          for (final dateKey in stayDates) {
            final int currentlyBooked =
                (dailyBookings[dateKey] as num?)?.toInt() ?? 0;
            final int released = currentlyBooked - booking.roomsBooked;
            dailyBookings[dateKey] = released < 0 ? 0 : released;
          }

          transaction.update(roomRef, {'dailyBookings': dailyBookings});
        }

        transaction.update(bookingRef, {
          'status': 'cancelled',
          'physicalRoomId': null, // Releases the physical room assignment
        });
      });

      return ServiceResult.success("Booking cancelled and inventory released.");
    } catch (e) {
      debugPrint("Cancel Failed: $e");
      return ServiceResult.error(e.toString().replaceAll('Exception: ', ''));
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
      final ref =
          _db.collection('hotels').doc(hotelId).collection('physicalRooms').doc();
      await ref.set(room.toFirestore());
      return ServiceResult.success("Room ${room.roomNumber} created.",
          returnedId: ref.id);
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
      updates['updatedAt'] = Timestamp.fromDate(DateTime.now());
      await _db
          .collection('hotels')
          .doc(hotelId)
          .collection('physicalRooms')
          .doc(physicalRoomId)
          .update(updates);
      return ServiceResult.success("Room updated.");
    } catch (e) {
      debugPrint("Update Physical Room Failed: $e");
      return ServiceResult.error("Could not update the room. Please try again.");
    }
  }

  static Future<ServiceResult> assignPhysicalRoomToBooking({
    required String bookingId,
    required String physicalRoomId,
  }) async {
    try {
      await _db
          .collection('bookings')
          .doc(bookingId)
          .update({'physicalRoomId': physicalRoomId});
      return ServiceResult.success("Room assigned.");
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
    final user = _auth.currentUser;
    if (user == null) return ServiceResult.error("You must be logged in.");

    try {
      final reviewsRef =
          _db.collection('hotels').doc(hotelId).collection('reviews');
      final hotelRef = _db.collection('hotels').doc(hotelId);

      // STEP 1: SPAM CHECK - Did they already review this hotel?
      final existingReview =
          await reviewsRef.where('userId', isEqualTo: user.uid).get();
      if (existingReview.docs.isNotEmpty) {
        return ServiceResult.error("You have already reviewed this hotel.");
      }

      // STEP 2: FAKE CONTENT CHECK - Did they actually book here?
      // ✅ FIX: paymentStatus is never 'completed' (it's paid/unpaid/pending).
      // A finished stay is a booking STATUS of 'completed', not a payment status.
      final pastBookings = await _db
          .collection('bookings')
          .where('userId', isEqualTo: user.uid)
          .where('hotelId', isEqualTo: hotelId)
          .where('status', isEqualTo: 'completed')
          .get();

      if (pastBookings.docs.isEmpty) {
        return ServiceResult.error(
            "You can only review hotels you have stayed at.");
      }

      // STEP 3: TRANSACTION - Safely update the hotel's average rating
      await _db.runTransaction((transaction) async {
        final hotelSnapshot = await transaction.get(hotelRef);

        if (!hotelSnapshot.exists) throw Exception("Hotel not found.");

        final data = hotelSnapshot.data() as Map<String, dynamic>;

        // Grab current stats (default to 0 if they don't exist yet)
        final double currentRating =
            (data['rating'] as num?)?.toDouble() ?? 0.0;
        final int reviewCount = (data['reviewCount'] as num?)?.toInt() ?? 0;

        // Calculate the new live average
        final double newRating =
            ((currentRating * reviewCount) + rating) / (reviewCount + 1);

        // Write the review
        final newReviewRef = reviewsRef.doc();
        transaction.set(newReviewRef, {
          'comment': comment.trim(),
          'rating': rating,
          'userName': user.displayName ?? 'Anonymous',
          'userId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Update the hotel's main document
        transaction.update(hotelRef, {
          'rating': newRating,
          'reviewCount': reviewCount + 1,
        });
      });

      return ServiceResult.success("Review posted successfully!");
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
    if (user == null)
      return ServiceResult.error("You must be logged in to order.");

    try {
      await _db
          .collection('hotels')
          .doc(hotelId)
          .collection('room_service_orders')
          .add({
        'userId': user.uid,
        'status': 'pending',
        'deliveryLocation': deliveryLocation,
        'notes': notes,
        'items': [
          {
            'name': itemName,
            'quantity': quantity,
            'price': price,
          }
        ],
        'totalAmount': price * quantity,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return ServiceResult.success("Order logged to dashboard.");
    } catch (e) {
      debugPrint("Food Order DB Error: $e");
      return ServiceResult.error("Failed to sync order with the kitchen.");
    }
  }
}

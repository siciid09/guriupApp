import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Generic response wrapper for API calls
class ApiResponse<T> {
  final bool isSuccess;
  final String message;
  final T? data;
  final int? statusCode;
  final String? returnedId; // ✅ ADDED THIS

  ApiResponse({
    required this.isSuccess,
    required this.message,
    this.data,
    this.statusCode,
    this.returnedId, // ✅ ADDED THIS
  });

  factory ApiResponse.success(T data, {String message = 'Success', int? statusCode, String? returnedId}) {
    return ApiResponse(
      isSuccess: true,
      message: message,
      data: data,
      statusCode: statusCode ?? 200,
      returnedId: returnedId, // ✅ ADDED THIS
    );
  }

  factory ApiResponse.error(String message, {int? statusCode}) {
    return ApiResponse(
      isSuccess: false,
      message: message,
      statusCode: statusCode ?? 500,
    );
  }
}

/// Centralized Hotel & Hospitality API Service
class HotelApiService {
  // Base URL pointing to Next.js API Routes
    static const String _baseUrl = 'https://www.guriup.com/api';

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ---------------------------------------------------------------------------
  // AUTHENTICATION & HEADERS HELPER
  // ---------------------------------------------------------------------------

  /// Attaches Bearer ID token from Firebase Auth to secure API requests
  Future<Map<String, String>> _getHeaders({bool isJson = true}) async {
    final Map<String, String> headers = {};
    
    if (isJson) {
      headers['Content-Type'] = 'application/json';
    }

    final User? currentUser = _auth.currentUser;
    if (currentUser != null) {
      try {
        final String? token = await currentUser.getIdToken();
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        } else {
          debugPrint("HotelApiService Warning: Retrieved token is empty.");
        }
      } catch (e) {
        debugPrint("HotelApiService Token Error: $e");
      }
    } else {
      debugPrint("HotelApiService Error: currentUser is null when building headers.");
    }

    return headers;
  }

  /// Parses HTTP response errors cleanly
  String _parseErrorMessage(http.Response response) {
    try {
      final Map<String, dynamic> body = jsonDecode(response.body);
      return body['error'] ?? body['message'] ?? 'An unknown error occurred.';
    } catch (_) {
      return 'Server error (${response.statusCode}): ${response.reasonPhrase}';
    }
  }

  // ===========================================================================
  // 1. HOTEL APIS
  // ===========================================================================

  /// Get List of Hotels with optional Filters (Search, City, Type, Featured, Price, etc.)
  Future<ApiResponse<List<Map<String, dynamic>>>> getHotels({
    String? searchQuery,
    String? city,
    String? type,
    bool? isFeatured,
    double? minPrice,
    double? maxPrice,
    double? minRating,
    List<String>? amenities,
    String? adminId,
    int limit = 200,
  }) async {
    try {
      final Map<String, String> queryParams = {
        'limit': limit.toString(),
      };

      if (searchQuery != null && searchQuery.isNotEmpty) queryParams['q'] = searchQuery;
      if (city != null && city.isNotEmpty) queryParams['city'] = city;
      if (type != null && type.isNotEmpty) queryParams['type'] = type;
      if (isFeatured != null) queryParams['featured'] = isFeatured.toString();
      if (minPrice != null) queryParams['minPrice'] = minPrice.toString();
      if (maxPrice != null) queryParams['maxPrice'] = maxPrice.toString();
      if (minRating != null) queryParams['minRating'] = minRating.toString();
      if (adminId != null) queryParams['adminId'] = adminId;
      if (amenities != null && amenities.isNotEmpty) {
        queryParams['amenities'] = amenities.join(',');
      }

      final uri = Uri.parse('$_baseUrl/hotels').replace(queryParameters: queryParams);
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        final List<dynamic> list = body['hotels'] ?? [];
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Get Single Hotel by ID or Slug
  Future<ApiResponse<Map<String, dynamic>>> getHotelById(String idOrSlug) async {
    try {
      final uri = Uri.parse('$_baseUrl/hotels?id=$idOrSlug');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        final hotelData = body['hotel'] ?? body;
        return ApiResponse.success(hotelData as Map<String, dynamic>);
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Hotel (Admin / Hoadmin)
  Future<ApiResponse<Map<String, dynamic>>> createHotel(Map<String, dynamic> hotelPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/hotels');
      final headers = await _getHeaders(isJson: true);
      final response = await http.post(uri, headers: headers, body: jsonEncode(hotelPayload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['hotel'] as Map<String, dynamic>, message: 'Hotel created successfully!');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Hotel (Admin / Hoadmin)
  Future<ApiResponse<void>> updateHotel(String hotelId, Map<String, dynamic> updatePayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/hotels');
      final headers = await _getHeaders(isJson: true);
      final body = {'_id': hotelId, 'id': hotelId, ...updatePayload};

      final response = await http.patch(uri, headers: headers, body: jsonEncode(body));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Hotel updated successfully!');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Hotel (Admin / Hoadmin)
  Future<ApiResponse<void>> deleteHotel(String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/hotels?id=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Hotel deleted permanently.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 2. ROOM TYPE (ROOMS) APIS
  // ===========================================================================

  /// Get Rooms / Room Types for a Hotel
  Future<ApiResponse<List<Map<String, dynamic>>>> getRooms(String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/rooms?hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Get Single Room Type by ID
  Future<ApiResponse<Map<String, dynamic>>> getRoomById(String roomId) async {
    try {
      final uri = Uri.parse('$_baseUrl/rooms?id=$roomId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body);
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Room Type
  Future<ApiResponse<Map<String, dynamic>>> createRoom(String hotelId, Map<String, dynamic> roomPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/rooms');
      final headers = await _getHeaders(isJson: true);
      final payload = {'hotelId': hotelId, ...roomPayload};

      final response = await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['room'] as Map<String, dynamic>, message: 'Room created successfully!');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Room Type
  Future<ApiResponse<void>> updateRoom(String roomId, String hotelId, Map<String, dynamic> updatePayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/rooms?id=$roomId');
      final headers = await _getHeaders(isJson: true);
      final payload = {'_id': roomId, 'id': roomId, 'hotelId': hotelId, ...updatePayload};

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Room updated successfully.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Room Type
  Future<ApiResponse<void>> deleteRoom(String roomId, String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/rooms?id=$roomId&hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Room deleted permanently.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 3. PHYSICAL ROOMS APIS (Units: e.g., 101, 102)
  // ===========================================================================

  /// Get Physical Units by Hotel ID or Room Type ID
  Future<ApiResponse<List<Map<String, dynamic>>>> getPhysicalRooms({
    required String hotelId,
    String? roomTypeId,
  }) async {
    try {
      String path = '$_baseUrl/physical-rooms?hotelId=$hotelId';
      if (roomTypeId != null && roomTypeId.isNotEmpty) {
        path += '&roomTypeId=$roomTypeId';
      }

      final uri = Uri.parse(path);
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Physical Unit
  Future<ApiResponse<Map<String, dynamic>>> createPhysicalRoom(
      String hotelId, Map<String, dynamic> unitPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/physical-rooms');
      final headers = await _getHeaders(isJson: true);
      final payload = {'hotelId': hotelId, ...unitPayload};

      final response = await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['room'] as Map<String, dynamic>, message: 'Physical room created.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Physical Unit Status/Housekeeping
  Future<ApiResponse<void>> updatePhysicalRoom({
    required String physicalRoomId,
    required String hotelId,
    required Map<String, dynamic> updatePayload,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/physical-rooms?id=$physicalRoomId');
      final headers = await _getHeaders(isJson: true);
      final payload = {'_id': physicalRoomId, 'hotelId': hotelId, ...updatePayload};

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Physical room updated.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Physical Unit
  Future<ApiResponse<void>> deletePhysicalRoom(String physicalRoomId, String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/physical-rooms?id=$physicalRoomId&hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Physical unit deleted.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 4. BOOKING & RESERVATION APIS
  // ===========================================================================

  /// Get Bookings by Hotel ID or User ID
  Future<ApiResponse<List<Map<String, dynamic>>>> getBookings({
    String? hotelId,
    String? userId,
  }) async {
    try {
      String query = '$_baseUrl/bookings?';
      if (hotelId != null) query += 'hotelId=$hotelId';
      if (userId != null) query += '${hotelId != null ? '&' : ''}userId=$userId';

      final uri = Uri.parse(query);
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Booking (Includes Inventory Deduction Engine via Web Route)
  Future<ApiResponse<Map<String, dynamic>>> createBooking(Map<String, dynamic> bookingPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/bookings');
      final headers = await _getHeaders(isJson: true);

      // ✅ FIX: The Ultimate Supabase Schema Filter
      final Map<String, dynamic> cleanPayload = Map<String, dynamic>.from(bookingPayload);
      
      // 1. Map Flutter's camelCase variables to your DB's lowercase columns
      if (cleanPayload.containsKey('paymentMethod')) {
        cleanPayload['paymentmethod'] = cleanPayload.remove('paymentMethod');
      }
      if (cleanPayload.containsKey('specialRequests')) {
        cleanPayload['specialrequests'] = cleanPayload.remove('specialRequests');
      }

      // 2. Define exactly what is in your DB dump (Added idempotency and restaurant fields)
      final allowedKeys = {
        '_id', 'hotelId', 'hotelName', 'userId', 'name', 'phone', 'roomId', 
        'checkIn', 'checkOut', 'adults', 'children', 'roomCount', 'status', 
        'source', 'createdAt', 'userPhone', 'userName', 'checkInDate', 'roomName', 
        'totalAmount', 'checkOutDate', 'roomsBooked', 'paymentStatus', 'systemNote', 
        'updatedAt', 'createdBy', 'guestPhone', 'roomTypeName', 'guestName', 
        'isApproved', 'paymentmethod', 'specialrequests', 'physicalroomid', 
        'physicalRoomId', 'assignedRoomNumber', 'id', 'idempotencyKey', 'bookingType', 
        'restaurantId', 'restaurantName', 'bookingTime', 'guestCount'
      };

      // 3. Strictly scrub ANYTHING that isn't in your database (like 'roomsRequested')
      cleanPayload.removeWhere((key, value) => !allowedKeys.contains(key));

      // Auto-inject Idempotency Key to prevent duplicate network retries on the backend
      if (!cleanPayload.containsKey('idempotencyKey')) {
        cleanPayload['idempotencyKey'] = DateTime.now().millisecondsSinceEpoch.toRadixString(36) + DateTime.now().microsecondsSinceEpoch.toString();
      }

      final response = await http.post(
        uri, 
        headers: headers, 
        body: jsonEncode(cleanPayload, toEncodable: (item) {
          if (item.runtimeType.toString() == 'Timestamp') return (item as dynamic)?.toDate()?.toIso8601String();
          if (item is DateTime) return item?.toIso8601String();
          return item.toString();
        })
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(
          body['booking'] as Map<String, dynamic>,
          message: 'Booking confirmed!',
          returnedId: body['booking']?['_id'],
        );
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Booking Status, Assign Physical Unit, or Mark Paid
  Future<ApiResponse<void>> updateBooking({
    required String bookingId,
    required String hotelId,
    required Map<String, dynamic> updatePayload,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/bookings');
      final headers = await _getHeaders(isJson: true);
      final payload = {
        'id': bookingId,
        '_id': bookingId,
        'hotelId': hotelId,
        ...updatePayload,
      };

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Booking status updated.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Cancel Booking & Release Inventory
  Future<ApiResponse<void>> cancelBooking(String bookingId, String hotelId) async {
    return updateBooking(
      bookingId: bookingId,
      hotelId: hotelId,
      updatePayload: {
        'status': 'cancelled',
        'paymentStatus': 'cancelled',
        'physicalRoomId': null,
      },
    );
  }

  /// Quick-update for booking status (Confirm / Cancel from Dashboard)
  Future<ApiResponse<void>> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/bookings');
      final headers = await _getHeaders(isJson: true);
      
      final payload = {
        'id': bookingId,
        '_id': bookingId,
        'status': status,
      };

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Booking status updated to $status.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Booking (Admin only)
  Future<ApiResponse<void>> deleteBooking(String bookingId, String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/bookings?id=$bookingId&hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Booking record deleted.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 5. RESTAURANTS & MENU ITEMS APIS
  // ===========================================================================

  /// Get Restaurants for a Hotel
  Future<ApiResponse<List<Map<String, dynamic>>>> getRestaurants(String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants?hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Restaurant
  Future<ApiResponse<Map<String, dynamic>>> createRestaurant(
      String hotelId, Map<String, dynamic> restaurantPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants');
      final headers = await _getHeaders(isJson: true);
      final payload = {'entity': 'restaurant', 'hotelId': hotelId, ...restaurantPayload};

      final response = await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['restaurant'] as Map<String, dynamic>, message: 'Restaurant created.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Restaurant
  Future<ApiResponse<void>> updateRestaurant(
      String restaurantId, String hotelId, Map<String, dynamic> updatePayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants');
      final headers = await _getHeaders(isJson: true);
      final payload = {'entity': 'restaurant', '_id': restaurantId, 'id': restaurantId, 'hotelId': hotelId, ...updatePayload};

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Restaurant updated.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Restaurant
  Future<ApiResponse<void>> deleteRestaurant(String restaurantId, String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants?id=$restaurantId&hotelId=$hotelId&entity=restaurant');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Restaurant deleted.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Get Menu Items (Parses JSONB from Restaurants Table)
  Future<ApiResponse<List<Map<String, dynamic>>>> getMenuItems({
    required String hotelId,
    String? restaurantId,
  }) async {
    try {
      String path = '$_baseUrl/restaurants?entity=menu_item&hotelId=$hotelId';
      if (restaurantId != null) path += '&restaurantId=$restaurantId';

      final uri = Uri.parse(path);
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Add Menu Item to Restaurant (Connected to new menu_items SQL Table)
  Future<ApiResponse<Map<String, dynamic>>> createMenuItem({
    required String hotelId,
    required String restaurantId,
    required Map<String, dynamic> menuItemPayload,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants');
      final headers = await _getHeaders(isJson: true);
      
      // ✅ FIX: Clean empty strings to null for strict SQL number columns
      final Map<String, dynamic> cleanPayload = Map<String, dynamic>.from(menuItemPayload);
      cleanPayload.forEach((key, value) {
        if (value == "") cleanPayload[key] = null;
      });

      final payload = {
        'entity': 'menu_item',
        'hotelId': hotelId,
        'restaurantId': restaurantId,
        ...cleanPayload,
      };

      final response = await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['menuItem'] as Map<String, dynamic>, message: 'Menu item created.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Update Menu Item (Connected to new menu_items SQL Table)
  Future<ApiResponse<void>> updateMenuItem({
    required String itemId,
    required String hotelId,
    required String restaurantId,
    required Map<String, dynamic> updatePayload,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants');
      final headers = await _getHeaders(isJson: true);

      // ✅ FIX: Clean empty strings to null for strict SQL number columns
      final Map<String, dynamic> cleanPayload = Map<String, dynamic>.from(updatePayload);
      cleanPayload.forEach((key, value) {
        if (value == "") cleanPayload[key] = null;
      });

      final payload = {
        'entity': 'menu_item',
        '_id': itemId,
        'id': itemId,
        'hotelId': hotelId,
        'restaurantId': restaurantId,
        ...cleanPayload,
      };

      final response = await http.patch(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Menu item updated.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Menu Item
  Future<ApiResponse<void>> deleteMenuItem({
    required String itemId,
    required String hotelId,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/restaurants?id=$itemId&hotelId=$hotelId&entity=menu_item');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Menu item removed.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 6. REVIEWS APIS
  // ===========================================================================

  /// Get Hotel Reviews
  Future<ApiResponse<List<Map<String, dynamic>>>> getReviews(String hotelId) async {
    try {
      final uri = Uri.parse('$_baseUrl/reviews?hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return ApiResponse.success(list.cast<Map<String, dynamic>>());
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Create Review & Auto-Recalculate Hotel Average Rating
  Future<ApiResponse<void>> createReview({
    required String hotelId,
    required double rating,
    required String comment,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/reviews');
      final headers = await _getHeaders(isJson: true);
      final payload = {
        'hotelId': hotelId,
        'targetId': hotelId,
        'targetType': 'hotel',
        'rating': rating,
        'comment': comment,
      };

      final response = await http.post(uri, headers: headers, body: jsonEncode(payload));

      if (response.statusCode == 201 || response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Review posted successfully!');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Delete Review
  Future<ApiResponse<void>> deleteReview(String reviewId, {String tableType = 'hotel_reviews'}) async {
    try {
      final uri = Uri.parse('$_baseUrl/reviews?id=$reviewId&type=$tableType');
      final headers = await _getHeaders(isJson: false);
      final response = await http.delete(uri, headers: headers);

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'Review deleted.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  // ===========================================================================
  // 7. ANALYTICS APIS
  // ===========================================================================

  /// Get Hotel Analytics Data
  Future<ApiResponse<Map<String, dynamic>>> getHotelAnalytics({required String hotelId}) async {
    try {
      final uri = Uri.parse('$_baseUrl/analytics?hotelId=$hotelId');
      final headers = await _getHeaders(isJson: false);
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return ApiResponse.success(body['data'] ?? body);
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }

  /// Track View / Click Event
  Future<void> trackEvent({
    required String eventType, // e.g., 'view_hotel', 'click_whatsapp', 'click_call', 'click_chat'
    required String hotelId,
    String? roomId,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/analytics');
      final headers = await _getHeaders(isJson: true);
      final payload = {
        'eventType': eventType,
        'type': eventType,
        'hotelId': hotelId,
        if (roomId != null) 'propertyId': roomId,
      };

      await http.post(uri, headers: headers, body: jsonEncode(payload));
    } catch (_) {
      // Analytics failure shouldn't disrupt UI experience
    }
  }

  // ===========================================================================
  // 8. FILE & IMAGE UPLOAD APIS
  // ===========================================================================

  /// Upload File / Image to Storage Bucket
  Future<ApiResponse<String>> uploadFile(File file, {String folder = 'hotels'}) async {
    try {
      final uri = Uri.parse('$_baseUrl/upload');
      final request = http.MultipartRequest('POST', uri);

      // Attach Authentication
      final headers = await _getHeaders(isJson: false);
      request.headers.addAll(headers);

      // Attach Form Data
      request.fields['folder'] = folder;

      // Infer MIME type
      String extension = file.path.split('.').last.toLowerCase();
      if (extension == 'jpg') extension = 'jpeg';
      
      final multipartFile = await http.MultipartFile.fromPath(
        'file',
        file.path,
        contentType: MediaType('image', extension),
      );
      request.files.add(multipartFile);

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        final String? url = body['url'];
        if (url != null) {
          return ApiResponse.success(url, message: 'Upload successful');
        }
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Upload Exception: $e");
    }
  }

  /// Delete Uploaded File by Public URL
  Future<ApiResponse<void>> deleteFile(String fileUrl) async {
    try {
      final uri = Uri.parse('$_baseUrl/upload');
      final headers = await _getHeaders(isJson: true);
      final response = await http.delete(
        uri,
        headers: headers,
        body: jsonEncode({'fileUrl': fileUrl}),
      );

      if (response.statusCode == 200) {
        return ApiResponse.success(null, message: 'File deleted.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Delete Exception: $e");
    }
  }

  /// 🚩 Submits a Report for a Hotel
  Future<ApiResponse<void>> createReport(Map<String, dynamic> reportPayload) async {
    try {
      final uri = Uri.parse('$_baseUrl/reports');
      final headers = await _getHeaders(isJson: true);
      
      final response = await http.post(uri, headers: headers, body: jsonEncode(reportPayload));
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResponse.success(null, message: 'Report submitted successfully.');
      }
      return ApiResponse.error(_parseErrorMessage(response), statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse.error("Network Exception: $e");
    }
  }
}
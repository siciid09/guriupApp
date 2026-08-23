import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:http/http.dart' as http;
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';

class ApiService {
  // Change to 'http://10.0.2.2:3000/api' if testing locally on Android Emulator
   static const String baseUrl = 'https://www.guriup.com/api';
  /// Fetches a single agent perfectly matched to your GET /api/agents endpoint
  static Future<Map<String, dynamic>?> getAgent(String agentId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/agents?id=$agentId'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        debugPrint('Failed to load agent. Status: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('API Error (getAgent): $e');
      return null;
    }
  }

  /// 🗑️ Deletes a property via API
  static Future<bool> deleteProperty(String propertyId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final idToken = await user.getIdToken();
      
      final response = await http.delete(
        Uri.parse('$baseUrl/properties?id=$propertyId'),
        headers: {'Authorization': 'Bearer $idToken'},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Error (deleteProperty): $e');
      return false;
    }
  }

  // ==========================================
  // TENANTS API
  // ==========================================

  /// 👥 Fetches all tenants for an agent
  static Future<List<Map<String, dynamic>>> getTenants(String agentId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      final response = await http.get(
        Uri.parse('$baseUrl/tenants?agentId=$agentId'),
        headers: {'Authorization': 'Bearer $idToken'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['tenants'] != null) {
          return List<Map<String, dynamic>>.from(data['tenants']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getTenants): $e');
    }
    return [];
  }

  /// 👥 Saves (Add/Edit) a tenant
  static Future<bool> saveTenant(Map<String, dynamic> tenantData, {bool isUpdate = false}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      final response = await (isUpdate ? http.patch : http.post)(
        Uri.parse('$baseUrl/tenants'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(tenantData),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('API Error (saveTenant): $e');
      return false;
    }
  }

  /// 👥 Deletes a tenant
  static Future<bool> deleteTenant(String tenantId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      final response = await http.delete(
        Uri.parse('$baseUrl/tenants?id=$tenantId'),
        headers: {'Authorization': 'Bearer $idToken'},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Error (deleteTenant): $e');
      return false;
    }
  }

  /// ⚡ Quick-updates specific fields (like status or isArchived) via API
  static Future<bool> updatePropertyFields(String propertyId, Map<String, dynamic> fields) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final idToken = await user.getIdToken();
      
      final payload = {'id': propertyId, ...fields};

      final response = await http.patch(
        Uri.parse('$baseUrl/properties'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(payload),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Error (updatePropertyFields): $e');
      return false;
    }
  }

  /// Fetches all verified/elite agents matched to GET /api/agents
  static Future<List<Map<String, dynamic>>> getAgents({int limit = 20}) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/agents?limit=$limit'));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic> && data['agents'] != null) {
          return List<Map<String, dynamic>>.from(data['agents']);
        }
      } else {
        debugPrint('Failed to load agents. Status: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('API Error (getAgents): $e');
    }
    return [];
  }
// ==========================================
  // LOCATIONS API
  // ==========================================
  
  static Future<List<Map<String, dynamic>>> getCountries() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/locations'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getCountries): $e');
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> getCities(String countryId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/locations?countryId=$countryId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getCities): $e');
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> getDistricts(String cityId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/locations?cityId=$cityId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getDistricts): $e');
    }
    return [];
  }
  /// Extends your code to allow filtering by Agent OR City (needed for Related Properties)
  static Future<List<Property>> getProperties({String? agentId, String? city, bool featured = false, int limit = 10}) async {
    try {
      String url = '$baseUrl/properties?limit=$limit';
      if (agentId != null) url += '&agentId=$agentId';
      if (city != null) url += '&city=$city';
      if (featured) url += '&featured=true'; // ✅ ADDED FEATURED FLAG

      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['properties'] != null) {
          final List propertiesList = data['properties'];
          return propertiesList.map((p) => Property.fromJson(p as Map<String, dynamic>)).toList();
        }
      } else {
        debugPrint('Failed to load properties. Status: ${response.statusCode}');
      }
      return [];
    } catch (e) {
      debugPrint('API Error (getProperties): $e');
      return [];
    }
  }

  /// 🔎 Advanced Search API for the Search & Filter Screen
  static Future<List<Property>> searchProperties({
    required String saleType, // 'rent' or 'sale'
    String keyword = '',
    List<String> propertyTypes = const [],
    num? minPrice,
    num? maxPrice,
    int? minBedrooms,
    int limit = 50,
  }) async {
    try {
      // The Next.js API uses 'buy' instead of 'sale'
      String url = '$baseUrl/properties?limit=$limit';
      url += '&mode=${saleType == 'sale' ? 'buy' : 'rent'}';

      if (keyword.isNotEmpty) url += '&q=${Uri.encodeComponent(keyword)}';
      if (minPrice != null) url += '&minPrice=$minPrice';
      if (maxPrice != null) url += '&maxPrice=$maxPrice';
      if (minBedrooms != null) url += '&bedrooms=$minBedrooms';
      
      // If multiple types are selected, send the first one (or adapt based on your backend)
      if (propertyTypes.isNotEmpty) {
        url += '&type=${Uri.encodeComponent(propertyTypes.first)}';
      }

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['properties'] != null) {
          final List propertiesList = data['properties'];
          return propertiesList.map((p) => Property.fromJson(p as Map<String, dynamic>)).toList();
        }
      } else {
        debugPrint('Search API Error: ${response.statusCode}');
      }
      return [];
    } catch (e) {
      debugPrint('API Error (searchProperties): $e');
      return [];
    }
  }

  /// 📊 Fetches Agent Analytics from Next.js API
  static Future<Map<String, dynamic>?> getAgentAnalytics(String agentId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/analytics?agentId=$agentId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      } else {
        debugPrint('Failed to load analytics. Status: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('API Error (getAgentAnalytics): $e');
    }
    return null;
  }

  /// 📅 Fetches Tour Requests (Bookings) via API
  static Future<List<Map<String, dynamic>>> getTourRequests(String agentId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      final response = await http.get(
        Uri.parse('$baseUrl/tours?agentId=$agentId'), // ✅ FIX: Points to new tours endpoint
        headers: {'Authorization': 'Bearer $idToken'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getTourRequests): $e');
    }
    return [];
  }

  /// 📅 Creates a Tour Request via API
  static Future<bool> createTourRequest(Map<String, dynamic> requestData) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      
      // Attach Idempotency Key for secure network retries
      if (!requestData.containsKey('idempotencyKey')) {
        requestData['idempotencyKey'] = DateTime.now().millisecondsSinceEpoch.toRadixString(36) + DateTime.now().microsecondsSinceEpoch.toString();
      }
      
      // ✅ FIX: Point directly to the secure API route
      final response = await http.post(
        Uri.parse('$baseUrl/tour_requests'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(requestData),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        throw Exception('Backend Error (${response.statusCode}):\n${response.body}');
      }
    } catch (e) {
      debugPrint('API Error (createTourRequest): $e');
      throw e; 
    }
  }

 // ==========================================
  // FAVORITES API
  // ==========================================
  static Future<Map<String, List<String>>> getFavorites() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return {'properties': [], 'hotels': []};
      final idToken = await user.getIdToken();
      final response = await http.get(
        Uri.parse('$baseUrl/favorites'),
        headers: {'Authorization': 'Bearer $idToken'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return {
            'properties': List<String>.from(data['propertyFavorites'] ?? []),
            'hotels': List<String>.from(data['hotelFavorites'] ?? []),
          };
        }
      }
    } catch (e) {
      debugPrint('API Error (getFavorites): $e');
    }
    return {'properties': [], 'hotels': []};
  }

  static Future<bool> toggleFavorite({String? propertyId, String? hotelId, required bool isAdding}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final idToken = await user.getIdToken();
      
      final payload = {};
      if (propertyId != null) payload['propertyId'] = propertyId;
      if (hotelId != null) payload['hotelId'] = hotelId;

      final response = await (isAdding ? http.post : http.delete)(
        Uri.parse('$baseUrl/favorites'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(payload),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Error (toggleFavorite): $e');
      return false;
    }
  }

  // Helper for single property fetch (for the Favorites Screen)
  static Future<Property?> getPropertyById(String id) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/properties?id=$id'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['property'] != null) {
          return Property.fromJson(data['property']);
        }
      }
    } catch (e) {
      debugPrint('API Error (getPropertyById): $e');
    }
    return null;
  }
  
  // Helper for single hotel fetch (for the Favorites Screen)
  static Future<Hotel?> getHotelById(String id) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/hotels?id=$id')); 
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['hotel'] != null) {
          return Hotel.fromJson(data['hotel']); 
        }
      }
    } catch (e) {
      debugPrint('API Error (getHotelById): $e');
    }
    return null;
  }
// ==========================================
  // USERS & AUTH API
  // ==========================================

  /// 👤 Fetches a User Profile from Supabase
  static Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      
      // 🔥 1. FORCE REFRESH TOKEN 
      final idToken = await user.getIdToken(true);
      
      print("=== FLUTTER NETWORK DEBUG ===");
      print("1. Target URL: $baseUrl/users/me");
      print("2. Token length: ${idToken?.length ?? 0}");
      
      var requestUri = Uri.parse('$baseUrl/users/me');
      var response = await http.get(
        requestUri,
        headers: {
          'Authorization': 'Bearer $idToken',
          'Accept': 'application/json',
        },
      );

      print("3. Final URL reached: ${response.request?.url}");
      print("4. Status Code: ${response.statusCode}");
      print("=============================");

      // Fallback just in case
      if (response.statusCode != 200) {
        response = await http.get(
          Uri.parse('$baseUrl/users?uid=$uid'),
          headers: {'Authorization': 'Bearer $idToken'},
        );
      }

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Safely extract regardless of API nesting
        return data['user'] ?? data['data'] ?? data;
      } else {
        debugPrint('API Error (getUserProfile): ${response.body}');
      }
    } catch (e) {
      debugPrint('API Error (getUserProfile): $e');
    }
    return null;
  }

  /// 🚀 Registers a new User or upgrades them to an Agent via Supabase
  static Future<bool> registerUser(Map<String, dynamic> payload) async {
    try {
      // Calls your Next.js signup/setup route
      final response = await http.post(
        Uri.parse('$baseUrl/signup'), // Adjust this if your route is named /api/setup
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        debugPrint('API Error (registerUser): ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('API Error (registerUser): $e');
      return false;
    }
  }

  /// 👤 Updates a User Profile in Supabase
  static Future<bool> updateUserProfile(Map<String, dynamic> payload) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      
      final response = await http.patch(
        Uri.parse('$baseUrl/users'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken'
        },
        body: jsonEncode(payload),
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('API Error (updateUserProfile): $e');
      return false;
    }
  }

  /// 🚩 Submits a Report (Property/Hotel/Agent)
  static Future<bool> createReport(Map<String, dynamic> reportPayload) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = user != null ? await user.getIdToken() : '';
      
      final response = await http.post(
        Uri.parse('$baseUrl/reports'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(reportPayload),
      );
      
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('API Error (createReport): $e');
      return false;
    }
  }
}
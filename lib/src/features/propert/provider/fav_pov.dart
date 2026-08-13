import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'package:guriup/src/features/hotels/api_service.dart';

class FavoriteProvider with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  StreamSubscription? _authSubscription;

  List<String> _favoritePropertyIds = [];
  List<String> get favoritePropertyIds => _favoritePropertyIds;

  List<String> _favoriteHotelIds = [];
  List<String> get favoriteHotelIds => _favoriteHotelIds;

  String? _userId;

  FavoriteProvider() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _userId = user.uid;
        _fetchFavoritesFromAPI(); // Fetch immediately on login
      } else {
        _userId = null;
        _clearLocalFavorites();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  // ✅ Read from Supabase API
  Future<void> _fetchFavoritesFromAPI() async {
    if (_userId == null) return;
    final favs = await ApiService.getFavorites();
    _favoritePropertyIds = favs['properties'] ?? [];
    _favoriteHotelIds = favs['hotels'] ?? [];
    notifyListeners();
  }

  void _clearLocalFavorites() {
    _favoritePropertyIds = [];
    _favoriteHotelIds = [];
    notifyListeners();
  }

  // --- Properties Logic ---
  bool isFavorited(String propertyId) {
    return _favoritePropertyIds.contains(propertyId);
  }

  Future<void> toggleFavorite(String propertyId) async {
    if (_userId == null) {
      _showToast("You must be logged in to save favorites.", isError: true);
      return;
    }

    final isCurrentlyFavorited = isFavorited(propertyId);

    // Optimistic UI Update (Instant feedback)
    if (isCurrentlyFavorited) {
      _favoritePropertyIds.remove(propertyId);
      _showToast("Property removed from Favorites", isError: true);
    } else {
      _favoritePropertyIds.add(propertyId);
      _showToast("Property saved to Favorites");
    }
    notifyListeners();

    // Background API Sync
    final success = await ApiService.toggleFavorite(
      propertyId: propertyId,
      isAdding: !isCurrentlyFavorited,
    );

    // Revert if API failed
    if (!success) {
      if (isCurrentlyFavorited) {
        _favoritePropertyIds.add(propertyId); 
      } else {
        _favoritePropertyIds.remove(propertyId); 
      }
      notifyListeners();
      _showToast("Sync failed. Check your internet.", isError: true);
    }
  }

  // --- Hotels Logic ---
  bool isHotelFavorited(String hotelId) {
    return _favoriteHotelIds.contains(hotelId);
  }

  Future<void> toggleHotelFavorite(String hotelId) async {
    if (_userId == null) {
      _showToast("You must be logged in to save favorites.", isError: true);
      return;
    }

    final isCurrentlyFavorited = isHotelFavorited(hotelId);

    // Optimistic UI Update (Instant feedback)
    if (isCurrentlyFavorited) {
      _favoriteHotelIds.remove(hotelId);
      _showToast("Hotel removed from Favorites", isError: true);
    } else {
      _favoriteHotelIds.add(hotelId);
      _showToast("Hotel saved to Favorites");
    }
    notifyListeners();

    // Background API Sync
    final success = await ApiService.toggleFavorite(
      hotelId: hotelId,
      isAdding: !isCurrentlyFavorited,
    );

    // Revert if API failed
    if (!success) {
      if (isCurrentlyFavorited) {
        _favoriteHotelIds.add(hotelId);
      } else {
        _favoriteHotelIds.remove(hotelId);
      }
      notifyListeners();
      _showToast("Sync failed. Check your internet.", isError: true);
    }
  }

  void _showToast(String message, {bool isError = false}) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: isError ? Colors.redAccent : Colors.black87,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }
}
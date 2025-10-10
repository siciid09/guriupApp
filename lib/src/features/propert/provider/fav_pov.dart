// lib/src/features/propert/provider/fav_pov.dart (TOTAL REWRITE)

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class FavoriteProvider with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription? _authSubscription;
  StreamSubscription? _userDocSubscription;

  // --- PHASE 5 MODIFICATION: State is now held in the provider, synced from Firestore ---
  List<String> _favoritePropertyIds = [];
  List<String> get favoritePropertyIds => _favoritePropertyIds;

  List<String> _favoriteHotelIds = [];
  List<String> get favoriteHotelIds => _favoriteHotelIds;

  String? _userId;
  // --- END PHASE 5 MODIFICATION ---

  FavoriteProvider() {
    // Listen for authentication changes (login/logout)
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _userId = user.uid;
        _listenToUserFavorites(); // Start listening to user's favorites document
      } else {
        _userId = null;
        _clearLocalFavorites(); // User logged out, clear local cache
      }
    });
  }

  // New method to listen to the user's document in Firestore
  void _listenToUserFavorites() {
    _userDocSubscription?.cancel(); // Cancel any previous listener
    if (_userId == null) return;

    _userDocSubscription = _firestore
        .collection('users')
        .doc(_userId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data();
        // Update local lists from Firestore document
        _favoritePropertyIds =
            List<String>.from(data?['favoriteProperties'] ?? []);
        _favoriteHotelIds = List<String>.from(data?['favoriteHotels'] ?? []);
      } else {
        // This case can happen if the user doc is deleted while they are logged in
        _clearLocalFavorites();
      }
      notifyListeners();
    });
  }

  void _clearLocalFavorites() {
    _userDocSubscription?.cancel();
    _favoritePropertyIds = [];
    _favoriteHotelIds = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _userDocSubscription?.cancel();
    super.dispose();
  }

  // --- Properties Logic (Rewritten for Firestore) ---
  bool isFavorited(String propertyId) {
    return _favoritePropertyIds.contains(propertyId);
  }

  Future<void> toggleFavorite(String propertyId) async {
    if (_userId == null) {
      _showToast("You must be logged in to save favorites.", isError: true);
      return;
    }

    final userDocRef = _firestore.collection('users').doc(_userId);

    if (isFavorited(propertyId)) {
      // Remove from favorites
      await userDocRef.update({
        'favoriteProperties': FieldValue.arrayRemove([propertyId])
      });
      _showToast("Property removed from Favorites", isError: true);
    } else {
      // Add to favorites
      await userDocRef.update({
        'favoriteProperties': FieldValue.arrayUnion([propertyId])
      });
      _showToast("Property saved to Favorites");
    }
    // No need to call notifyListeners() here, the stream listener will do it automatically.
  }

  // --- Hotels Logic (Rewritten for Firestore) ---
  bool isHotelFavorited(String hotelId) {
    return _favoriteHotelIds.contains(hotelId);
  }

  Future<void> toggleHotelFavorite(String hotelId) async {
    if (_userId == null) {
      _showToast("You must be logged in to save favorites.", isError: true);
      return;
    }

    final userDocRef = _firestore.collection('users').doc(_userId);
    if (isHotelFavorited(hotelId)) {
      await userDocRef.update({
        'favoriteHotels': FieldValue.arrayRemove([hotelId])
      });
      _showToast("Hotel removed from Favorites", isError: true);
    } else {
      await userDocRef.update({
        'favoriteHotels': FieldValue.arrayUnion([hotelId])
      });
      _showToast("Hotel saved to Favorites");
    }
  }

  // --- Toast Helper (No change) ---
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

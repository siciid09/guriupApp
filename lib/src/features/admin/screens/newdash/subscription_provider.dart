import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/hotels/api_service.dart';

class SubscriptionProvider extends ChangeNotifier {
  PlanTier currentTier = PlanTier.free;
  StreamSubscription<User?>? _authSubscription;

  // Getters for your app to use
  PlanLimits get limits => PlanConfig.getLimits(currentTier);
  bool get isPro => PlanConfig.isPro(currentTier);

  SubscriptionProvider() {
    _initAuthListener();
  }

  // 1. Listen for logins and logouts
  void _initAuthListener() {
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _listenToUserPlan(user.uid);
      } else {
        // User logged out, reset to free plan
        currentTier = PlanTier.free;
        notifyListeners();
      }
    });
  }

  // 2. Fetch the specific user's database document via API
  void _listenToUserPlan(String uid) async {
    try {
      var data = await ApiService.getAgent(uid);
      if (data == null) {
         data = await ApiService.getUserProfile(uid);
      }

      if (data != null) {
        // --- FIX: ENFORCE SUBSCRIPTION EXPIRY DATE GLOBALLY ---
        String tierString = data['planTier'] ?? 'free';

        if (tierString.toLowerCase() != 'free' &&
            data['planExpiryDate'] != null) {
          DateTime expiry;
          if (data['planExpiryDate'] is Timestamp) {
            expiry = (data['planExpiryDate'] as Timestamp).toDate();
          } else {
            expiry = DateTime.parse(data['planExpiryDate'].toString());
          }
          
          if (DateTime.now().isAfter(expiry)) {
            tierString = 'free'; // Instantly lock features if time ran out
          }
        }
        
        currentTier = PlanConfig.parseTier(tierString);
        notifyListeners(); // Instantly updates the UI across the whole app
      }
    } catch (error) {
      debugPrint("Error loading user plan: $error");
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
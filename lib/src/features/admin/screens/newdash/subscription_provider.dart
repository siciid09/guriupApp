import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
//import 'package:guriup/src/core/config/plans.dart';
import 'package:guriup/src/features/admin/screens/plans.dart'; // Ensure this path matches your plans.dart

class SubscriptionProvider extends ChangeNotifier {
  PlanTier currentTier = PlanTier.free;
  StreamSubscription<DocumentSnapshot>? _userStreamSubscription;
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
        // User logged out, reset to free plan and cancel stream
        _cancelStream();
        currentTier = PlanTier.free;
        notifyListeners();
      }
    });
  }

  // 2. Listen to the specific user's database document
  // 2. Listen to the specific user's database document
  void _listenToUserPlan(String uid) async {
    _cancelStream(); // Cancel any existing stream before starting a new one

    // Check 'agents' collection first; if missing, fall back to 'users' for legacy accounts
    var agentDoc =
        await FirebaseFirestore.instance.collection('agents').doc(uid).get();
    String targetCollection = agentDoc.exists ? 'agents' : 'users';

    _userStreamSubscription = FirebaseFirestore.instance
        .collection(targetCollection)
        .doc(uid)
        .snapshots()
        .listen((doc) {
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;

        // --- FIX: ENFORCE SUBSCRIPTION EXPIRY DATE GLOBALLY ---
        String tierString = data['planTier'] ?? 'free';

        if (tierString.toLowerCase() != 'free' &&
            data['planExpiryDate'] != null) {
          DateTime expiry = (data['planExpiryDate'] as Timestamp).toDate();
          if (DateTime.now().isAfter(expiry)) {
            tierString = 'free'; // Instantly lock features if time ran out
          }
        }

        currentTier = PlanConfig.parseTier(tierString);
        notifyListeners(); // Instantly updates the UI across the whole app
      }
    }, onError: (error) {
      debugPrint("Error listening to user plan: $error");
    });
  }

  // 3. Prevent memory leaks
  void _cancelStream() {
    _userStreamSubscription?.cancel();
    _userStreamSubscription = null;
  }

  @override
  void dispose() {
    _cancelStream();
    _authSubscription?.cancel();
    super.dispose();
  }
}

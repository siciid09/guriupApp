// lib/src/features/propert/provider/notification_provider.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/features/propert/models/notification_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String LAST_PROMPT_KEY = 'last_system_prompt_timestamp';

class NotificationProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  List<NotificationModel> _notifications = [];
  StreamSubscription? _notificationSubscription;
  StreamSubscription? _authSubscription;
  int _unreadCount = 0;

  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;

  NotificationProvider() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchNotifications(user.uid);
      } else {
        _notificationSubscription?.cancel();
        _notifications = [];
        _unreadCount = 0;
        notifyListeners();
      }
    });
  }

  void fetchNotifications(String userId) {
    _notificationSubscription?.cancel();
    _notificationSubscription = _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen((snapshot) async {
      final firestoreNotifications = snapshot.docs
          .map((doc) => NotificationModel.fromFirestore(doc))
          .toList();

      _notifications = firestoreNotifications;
      await _conditionallyAddSystemMessage();
      _calculateUnreadCount();
      notifyListeners();
    });
  }

  Future<void> _conditionallyAddSystemMessage() async {
    final prefs = await SharedPreferences.getInstance();
    final lastPromptTimestamp = prefs.getInt(LAST_PROMPT_KEY) ?? 0;
    final oneDayAgo =
        DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;

    if (lastPromptTimestamp < oneDayAgo) {
      if (!_notifications
          .any((n) => n.type == NotificationType.systemMessage)) {
        _notifications.add(NotificationModel.systemMessage());
      }
    }
  }

  //############################################################################
  //--- NEW METHOD ADDED HERE ---
  //############################################################################
  /// Marks a single notification as read given its ID.
  Future<void> markAsRead(String notificationId) async {
    // First, handle the special case for the local system message
    if (notificationId == 'system_message_id') {
      await _handleSystemMessageRead();
      return;
    }

    // For regular Firestore notifications
    final userId = _auth.currentUser?.uid;
    if (userId == null) return; // Not logged in

    try {
      // Find the specific notification document and update its isRead status
      await _firestore
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
      // The stream listening in fetchNotifications will automatically update the UI.
    } catch (e) {
      debugPrint("Error marking notification as read: $e");
    }
  }
  //############################################################################

  Future<void> markAllAsRead() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    final unreadDocs = await _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();

    if (unreadDocs.docs.isEmpty) {
      await _handleSystemMessageRead();
      return;
    }

    WriteBatch batch = _firestore.batch();
    for (var doc in unreadDocs.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  Future<void> _handleSystemMessageRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LAST_PROMPT_KEY, DateTime.now().millisecondsSinceEpoch);
    _notifications.removeWhere((n) => n.type == NotificationType.systemMessage);
    _calculateUnreadCount();
    notifyListeners();
  }

  Future<void> addNotFoundRequest({
    required String name,
    required String phone,
    required String description,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    await _firestore.collection('notFound').add({
      'name': name,
      'phone': phone,
      'description': description,
      'submittedAt': Timestamp.now(),
      'userId': userId,
    });

    await _handleSystemMessageRead();
  }

  void _calculateUnreadCount() {
    int systemMessageCount =
        _notifications.any((n) => n.type == NotificationType.systemMessage)
            ? 1
            : 0;
    int firestoreUnreadCount = _notifications
        .where((n) => n.type != NotificationType.systemMessage && !n.isRead)
        .length;
    _unreadCount = systemMessageCount + firestoreUnreadCount;
  }

  @override
  void dispose() {
    _notificationSubscription?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }
}

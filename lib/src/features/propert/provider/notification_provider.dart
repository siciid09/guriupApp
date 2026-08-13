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
  StreamSubscription? _chatSubscription; // <-- NEW: Subscription for chats
  StreamSubscription? _authSubscription;

  int _unreadCount = 0;
  int _unreadChatCount = 0; // <-- NEW: Dedicated chat count

  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  int get unreadChatCount => _unreadChatCount; // <-- NEW: Getter for UI badges

  /// Returns the grand total of all unread items (Notifications + Chats)
  int get totalUnread => _unreadCount + _unreadChatCount;

  NotificationProvider() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        // ✅ FIX 1: Corrected method name to match your code
        fetchNotifications(user.uid);

        // Start the NEW optimized chat counter stream
        _listenToChatUnreadCount(user.uid);
      } else {
        // ✅ MEMORY LEAK FIX: Explicitly cancel streams on logout
        _cancelSubscriptions();
        _notifications.clear();
        _unreadCount = 0;
        _unreadChatCount = 0;
        notifyListeners();
      }
    });
  }

  /// Cancels all active Firestore streams
  void _cancelSubscriptions() {
    _notificationSubscription?.cancel();
    _chatSubscription?.cancel();
  }

  /// Fetches standard notifications (New listings, Bookings, etc.)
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

  // ✅ DESYNC FIX: Listen to the user's document for total unread chats
  void _listenToChatUnreadCount(String userId) {
    _chatSubscription?.cancel();
    _chatSubscription =
        _firestore.collection('users').doc(userId).snapshots().listen((doc) {
      if (doc.exists) {
        _unreadChatCount = doc.data()?['totalUnreadChats'] ?? 0;
        notifyListeners();
      }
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

  /// Marks a single notification as read given its ID.
  Future<void> markAsRead(String notificationId) async {
    if (notificationId == 'system_message_id') {
      await _handleSystemMessageRead();
      return;
    }

    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    try {
      await _firestore
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      debugPrint("Error marking notification as read: $e");
    }
  }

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

  // ✅ FIX 2: Only ONE dispose method in the entire class
  @override
  void dispose() {
    _cancelSubscriptions();
    _authSubscription?.cancel();
    super.dispose();
  }
}

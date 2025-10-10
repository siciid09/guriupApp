import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum NotificationType {
  newListing,
  priceDrop,
  bookingConfirmation,
  bookingApproved,
  systemMessage,
  chatMessage, // <-- 1. ADDED NEW TYPE
  unknown,
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final Timestamp createdAt;
  bool isRead; // Made mutable to allow marking as read

  // Linking fields
  final String? propertyId;
  final String? hotelId;
  final String? bookingId;

  // --- 2. ADDED NEW FIELDS FOR CHAT NOTIFICATIONS ---
  final String? chatId;
  final String? senderId;
  final String? senderName;
  // --- END ---

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.propertyId,
    this.hotelId,
    this.bookingId,
    // --- 3. ADDED NEW FIELDS TO CONSTRUCTOR ---
    this.chatId,
    this.senderId,
    this.senderName,
    // --- END ---
  });

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      body: data['body'] ?? 'No content.',
      type: _stringToType(data['type']),
      createdAt: data['createdAt'] ?? Timestamp.now(),
      isRead: data['isRead'] ?? false,
      propertyId: data['propertyId'],
      hotelId: data['hotelId'],
      bookingId: data['bookingId'],
      // --- 4. ADDED NEW FIELDS TO FACTORY ---
      chatId: data['chatId'],
      senderId: data['senderId'],
      senderName: data['senderName'],
      // --- END ---
    );
  }

  static NotificationType _stringToType(String? typeString) {
    switch (typeString) {
      case 'new_listing':
        return NotificationType.newListing;
      case 'price_drop':
        return NotificationType.priceDrop;
      case 'booking_confirmation':
        return NotificationType.bookingConfirmation;
      case 'booking_approved':
        return NotificationType.bookingApproved;
      case 'system_message':
        return NotificationType.systemMessage;
      // --- 5. ADDED NEW CASE FOR CHAT TYPE ---
      case 'chat_message':
        return NotificationType.chatMessage;
      // --- END ---
      default:
        return NotificationType.unknown;
    }
  }

  factory NotificationModel.systemMessage() {
    return NotificationModel(
      id: 'system_message_id',
      title: "Still Searching for the Perfect Property? 🏡",
      body:
          "Let us help you find it! Tell us what you're looking for, and we'll send you personalized matches. Your dream home is just a click away!",
      type: NotificationType.systemMessage,
      createdAt: Timestamp.now(),
      isRead: false,
    );
  }

  IconData get icon {
    switch (type) {
      case NotificationType.newListing:
        return Icons.house_rounded;
      case NotificationType.priceDrop:
        return Icons.sell_rounded;
      case NotificationType.bookingConfirmation:
        return Icons.book_online_rounded;
      case NotificationType.bookingApproved:
        return Icons.check_circle_rounded;
      // --- 6. ADDED ICON FOR CHAT ---
      case NotificationType.chatMessage:
        return Icons.chat_bubble_rounded;
      // --- END ---
      case NotificationType.systemMessage:
        return Icons.support_agent_rounded;
      default:
        return Icons.notifications;
    }
  }

  Color get iconColor {
    switch (type) {
      case NotificationType.newListing:
        return Colors.green;
      case NotificationType.priceDrop:
        return Colors.blue;
      case NotificationType.bookingConfirmation:
        return Colors.orange;
      case NotificationType.bookingApproved:
        return Colors.purple;
      // --- 7. ADDED COLOR FOR CHAT ---
      case NotificationType.chatMessage:
        return Colors.cyan;
      // --- END ---
      case NotificationType.systemMessage:
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }
}

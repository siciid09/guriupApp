// lib/src/features/propert/models/notification_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum NotificationType {
  newListing,
  priceDrop,
  bookingConfirmation,
  bookingApproved,
  systemMessage,
  chatMessage,
  analytics, // <-- NEW: For view tracking and search stats
  marketing, // <-- NEW: For PRO upgrade reminders
  summary, // <-- NEW: For weekly performance reports
  suggestion, // <-- NEW: For personalized house matches
  unknown,
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final Timestamp createdAt;
  bool isRead;

  // Linking fields
  final String? propertyId;
  final String? hotelId;
  final String? bookingId;

  // Chat-specific fields
  final String? chatId;
  final String? senderId;
  final String? senderName;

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
    this.chatId,
    this.senderId,
    this.senderName,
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
      chatId: data['chatId'],
      senderId: data['senderId'],
      senderName: data['senderName'],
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
      case 'chat_message':
        return NotificationType.chatMessage;
      case 'analytics_alert': // Matches Cloud Function keys
        return NotificationType.analytics;
      case 'marketing_upgrade': // Matches Cloud Function keys
        return NotificationType.marketing;
      case 'weekly_summary':
        return NotificationType.summary;
      case 'property_suggestion':
        return NotificationType.suggestion;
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
      case NotificationType.chatMessage:
        return Icons.chat_bubble_rounded;
      case NotificationType.analytics:
        return Icons.insights_rounded;
      case NotificationType.marketing:
        return Icons.rocket_launch_rounded;
      case NotificationType.summary:
        return Icons.assessment_outlined;
      case NotificationType.suggestion:
        return Icons.auto_awesome_rounded;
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
      case NotificationType.chatMessage:
        return Colors.cyan;
      case NotificationType.analytics:
        return Colors.indigo;
      case NotificationType.marketing:
        return Colors.deepOrange;
      case NotificationType.summary:
        return Colors.teal;
      case NotificationType.suggestion:
        return Colors.pinkAccent;
      case NotificationType.systemMessage:
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }
}

// lib/src/features/propert/screens/notify.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/chat/chat_screen.dart'; // Import chat screen
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/hotels/screens/mybookings.dart';
import 'package:guriup/src/features/propert/models/notification_model.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  void _handleNotificationTap(
      BuildContext context, NotificationModel notification) {
    FocusScope.of(context).unfocus();

    // Mark the specific notification as read when tapped
    Provider.of<NotificationProvider>(context, listen: false)
        .markAsRead(notification.id);

    switch (notification.type) {
      case NotificationType.newListing:
      case NotificationType.priceDrop:
        if (notification.propertyId != null) {
          _navigateToProperty(context, notification.propertyId!);
        }
        break;

      //######################################################
      //--- NEW CASE TO HANDLE TAPPING ON CHAT NOTIFICATIONS ---
      //######################################################
      case NotificationType.chatMessage:
        if (notification.chatId != null &&
            notification.senderId != null &&
            notification.senderName != null) {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (context) => ChatScreen(
              chatId: notification.chatId!,
              // From user's view, the sender of the notification is the recipient in chat
              recipientId: notification.senderId!,
              recipientName: notification.senderName!,
            ),
          ));
        }
        break;
      //######################################################

      case NotificationType.bookingConfirmation:
      case NotificationType.bookingApproved:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const MyBookingsScreen()),
        );
        break;
      case NotificationType.systemMessage:
        _showNotFoundDialog(
            context, Provider.of<NotificationProvider>(context, listen: false));
        break;
      default:
        break;
    }
  }

  Future<void> _navigateToProperty(
      BuildContext context, String propertyId) async {
    try {
      // ✅ API FIX: Fetch property directly from backend
      final property = await ApiService.getPropertyById(propertyId);
      
      if (property != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (context) => PropertyDetailScreen(property: property)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('This property is no longer available.')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load property details.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<NotificationProvider>(context, listen: false);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(context.tr('notifications') ?? 'Notifications'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all_rounded),
            tooltip: context.tr('mark_all_read') ?? 'Mark all as read',
            onPressed: () {
              provider.markAllAsRead();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(context.tr('all_read_success') ??
                      'All notifications marked as read.'),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
      body: Consumer<NotificationProvider>(
        builder: (context, notificationProvider, child) {
          final currentUser = context.watch<User?>();
          if (currentUser == null) {
            return _buildEmptyState(context, theme,
                title: context.tr('please_log_in') ?? "Please Log In",
                message: context.tr('login_see_notifications') ??
                    "Log in to see your notifications.");
          }

          final notifications = notificationProvider.notifications;

          if (notifications.isEmpty) {
            return _buildEmptyState(context, theme);
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16.0),
            itemCount: notifications.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return _NotificationCard(
                notification: notification,
                onTap: () => _handleNotificationTap(context, notification),
              );
            },
          );
        },
      ),
    );
  }

  void _showNotFoundDialog(
      BuildContext context, NotificationProvider provider) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final descriptionController = TextEditingController();
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Tell Us What You Need'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Your Name'),
                    validator: (value) =>
                        value!.isEmpty ? 'Please enter your name' : null,
                  ),
                  TextFormField(
                    controller: phoneController,
                    decoration:
                        const InputDecoration(labelText: 'Phone Number'),
                    keyboardType: TextInputType.phone,
                    validator: (value) => value!.isEmpty
                        ? 'Please enter your phone number'
                        : null,
                  ),
                  TextFormField(
                    controller: descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Describe your dream house...',
                      alignLabelWithHint: true,
                    ),
                    maxLines: 4,
                    validator: (value) =>
                        value!.isEmpty ? 'Please provide a description' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Send Request'),
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) =>
                        const Center(child: CircularProgressIndicator()),
                  );

                  await provider.addNotFoundRequest(
                    name: nameController.text,
                    phone: phoneController.text,
                    description: descriptionController.text,
                  );

                  Navigator.of(context).pop(); // Close loading dialog
                  Navigator.of(context).pop(); // Close form dialog

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Your request has been sent! We will contact you soon.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme,
      {String? title, String? message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 80,
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text(
                title ??
                    context.tr('no_notifications') ??
                    'No Notifications Yet',
                style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              message ??
                  context.tr('notification_empty_sub') ??
                  'Important updates and new listings will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const _NotificationCard({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isUnread = !notification.isRead;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.0),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16.0),
          border: isUnread
              ? Border.all(color: theme.primaryColor.withOpacity(0.5), width: 1)
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: notification.iconColor.withOpacity(0.1),
              radius: 24,
              child: Icon(
                notification.icon,
                color: notification.iconColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(notification.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(notification.body, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Text(
                    notification.createdAt != null
                        ? timeago.format(notification.createdAt.toDate())
                        : 'Just now',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            theme.textTheme.bodySmall?.color?.withOpacity(0.6)),
                  ),
                ],
              ),
            ),
            if (isUnread)
              Container(
                margin: const EdgeInsets.only(left: 16, top: 4),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: theme.primaryColor,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

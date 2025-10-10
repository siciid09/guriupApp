// lib/src/features/chat/user_chats_screen.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:intl/intl.dart';

class UserChatsScreen extends StatefulWidget {
  const UserChatsScreen({super.key});

  @override
  State<UserChatsScreen> createState() => _UserChatsScreenState();
}

class _UserChatsScreenState extends State<UserChatsScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Chats"),
        centerTitle: true,
      ),
      body: _currentUser == null
          ? const Center(child: Text("Please log in to see your chats."))
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .where('participants', arrayContains: _currentUser!.uid)
                  .orderBy('lastMessageTimestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(child: Text("Error loading chats."));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "You have no active chats yet.",
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  );
                }

                final chatDocs = snapshot.data!.docs;
                return ListView.builder(
                  itemCount: chatDocs.length,
                  itemBuilder: (context, index) {
                    final doc = chatDocs[index];
                    final chatData = doc.data() as Map<String, dynamic>;
                    return _UserChatListItem(
                      chatId: doc.id,
                      chatData: chatData,
                      currentUserId: _currentUser!.uid,
                    );
                  },
                );
              },
            ),
    );
  }
}

class _UserChatListItem extends StatelessWidget {
  final String chatId;
  final Map<String, dynamic> chatData;
  final String currentUserId;

  const _UserChatListItem({
    required this.chatId,
    required this.chatData,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Find the other person (the agent)
    final agentId = (chatData['participants'] as List<dynamic>)
        .firstWhere((id) => id != currentUserId, orElse: () => '');

    // Get data from the chat document
    final agentName =
        (chatData['participantNames'] as Map<String, dynamic>?)?[agentId] ??
            'Agent';
    final propertyTitle = chatData['propertyTitle'] ?? '...';
    final propertyImage = chatData['propertyImage'] as String? ?? '';
    final lastMessage = chatData['lastMessageText'] ?? 'No messages yet.';
    final timestamp = chatData['lastMessageTimestamp'] as Timestamp?;
    final unreadCount = chatData['unreadCount_$currentUserId'] ?? 0;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      leading: CircleAvatar(
        radius: 28,
        backgroundColor: Colors.grey.shade200,
        backgroundImage:
            propertyImage.isNotEmpty ? NetworkImage(propertyImage) : null,
        child: propertyImage.isEmpty
            ? const Icon(Icons.business_outlined, color: Colors.grey)
            : null,
      ),
      title: Text(
        agentName,
        style: TextStyle(
          fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Re: $propertyTitle",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: unreadCount > 0
                  ? theme.textTheme.bodyLarge?.color
                  : Colors.grey,
              fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (timestamp != null)
            Text(
              DateFormat.jm().format(timestamp.toDate()),
              style: theme.textTheme.bodySmall,
            ),
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: CircleAvatar(
                radius: 10,
                backgroundColor: theme.primaryColor,
                child: Text(
                  '$unreadCount',
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ),
        ],
      ),
      onTap: () {
        // Reset unread count for the user when they open the chat
        FirebaseFirestore.instance
            .collection('chats')
            .doc(chatId)
            .update({'unreadCount_$currentUserId': 0});

        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              chatId: chatId,
              recipientId: agentId,
              recipientName: agentName,
            ),
          ),
        );
      },
    );
  }
}

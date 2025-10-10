import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A screen for direct messaging between two users regarding a specific property.
///
/// This screen handles displaying a real-time message stream and provides an
/// input field for sending new messages. It's designed to be robust, with
/// visual feedback for sending states and proper error handling.
class ChatScreen extends StatefulWidget {
  /// A unique identifier for the chat session. Can be pre-generated or derived.
  final String chatId;

  /// The Firestore document ID of the user receiving the messages.
  final String recipientId;

  /// The display name of the recipient, shown in the AppBar.
  final String recipientName;

  //############################################################################
  //--- THIS IS THE UPDATED AND CLEANED-UP CONSTRUCTOR ---
  //############################################################################
  const ChatScreen({
    super.key,
    required this.chatId,
    required this.recipientId,
    required this.recipientName,
  });
  //############################################################################

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  /// A state variable to track the sending process and update the UI accordingly.
  bool _isSending = false;

  /// Sends a new message to Firestore.
  ///
  /// This function performs several key actions:
  /// 1. Validates that the message is not empty.
  /// 2. Sets `_isSending` to true to show a loading indicator in the UI.
  /// 3. Clears the text field for a smooth user experience.
  /// 4. Adds the new message to the `messages` subcollection within the chat document.
  /// 5. Updates the top-level chat document with the latest message details for previews.
  /// 6. **Crucially, increments the `unreadCount` for the recipient**, which powers the
  ///    "unread" badge in the agent's inbox.
  /// 7. Handles potential errors gracefully with a SnackBar and restores the message text.
  /// 8. Ensures the loading indicator is always turned off after the attempt.
  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty || _isSending) return;

    final messageText = _messageController.text.trim();
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You must be logged in to send messages.')));
      return;
    }

    // Update UI immediately to show loading state
    if (mounted) {
      setState(() {
        _isSending = true;
      });
    }

    _messageController.clear();
    FocusScope.of(context).unfocus();

    try {
      final messagePayload = {
        'text': messageText,
        'senderId': currentUser.uid,
        'timestamp': FieldValue.serverTimestamp(),
      };

      // 1. Add the new message to the subcollection
      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add(messagePayload);

      // 2. Update the top-level chat document for inbox previews and unread counts
      // Note: A Cloud Function (`onChatMessageCreated`) will also perform this logic
      // as a reliable backend process. This client-side update provides immediate UI feedback.
      await _firestore.collection('chats').doc(widget.chatId).set({
        'lastMessageText': messageText,
        'lastMessageTimestamp': FieldValue.serverTimestamp(),
        'lastMessageSenderId': currentUser.uid,
        // This is the key update: increment the unread counter for the *other* person.
        'unreadCount_${widget.recipientId}': FieldValue.increment(1),
      }, SetOptions(merge: true));
    } catch (e) {
      // If sending fails, show an error and restore the message so it's not lost.
      if (mounted) {
        _messageController.text = messageText;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to send message. Please try again.'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      // Always hide the loading spinner, regardless of success or failure.
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipientName),
        backgroundColor: theme.primaryColor,
        titleTextStyle: TextStyle(
            color: theme.colorScheme.onPrimary,
            fontSize: 20,
            fontWeight: FontWeight.bold),
        iconTheme: IconThemeData(color: theme.colorScheme.onPrimary),
      ),
      backgroundColor: theme.colorScheme.background,
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('chats')
                  .doc(widget.chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .limit(50) // Load the last 50 messages for performance
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(child: Text("Error loading messages."));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No messages yet. Say hello!',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  );
                }
                final messages = snapshot.data!.docs;
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(10.0),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index].data() as Map<String, dynamic>;
                    final isMe = msg['senderId'] == _auth.currentUser!.uid;
                    return _MessageBubble(text: msg['text'] ?? '', isMe: isMe);
                  },
                );
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  /// Builds the message input bar at the bottom of the screen.
  ///
  /// It includes the text field and a send button that transforms into a
  /// loading indicator when a message is being sent.
  Widget _buildMessageInput() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(8.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        boxShadow: [
          BoxShadow(
            offset: const Offset(0, -1),
            blurRadius: 4,
            color: Colors.black.withOpacity(0.05),
          )
        ],
      ),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                autocorrect: true,
                enableSuggestions: true,
                minLines: 1,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  fillColor: theme.colorScheme.background,
                  filled: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            // Conditionally show a spinner while sending, otherwise show the button.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: _isSending
                  ? const Padding(
                      key: ValueKey('loader'),
                      padding: EdgeInsets.all(12.0),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    )
                  : CircleAvatar(
                      key: const ValueKey('button'),
                      backgroundColor: theme.primaryColor,
                      child: IconButton(
                        icon: Icon(Icons.send,
                            color: theme.colorScheme.onPrimary),
                        onPressed: _sendMessage,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A widget that represents a single message bubble in the chat list.
///
/// It styles itself differently based on whether the message was sent by the
/// current user (`isMe` is true) or by the recipient.
class _MessageBubble extends StatelessWidget {
  final String text;
  final bool isMe;

  const _MessageBubble({required this.text, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        Container(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 18),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          decoration: BoxDecoration(
            color: isMe
                ? theme.primaryColor
                : theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(24),
              topRight: const Radius.circular(24),
              bottomLeft:
                  isMe ? const Radius.circular(24) : const Radius.circular(4),
              bottomRight:
                  isMe ? const Radius.circular(4) : const Radius.circular(24),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            text,
            style: TextStyle(
                color: isMe
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSecondaryContainer,
                fontSize: 16),
          ),
        ),
      ],
    );
  }
}

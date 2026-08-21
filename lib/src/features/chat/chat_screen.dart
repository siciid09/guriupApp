import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:intl/intl.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String recipientId;
  final String recipientName;
  final String? hotelId;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.recipientId,
    required this.recipientName,
    this.hotelId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- STATE VARIABLES ---
  String _userPlan = 'free';
  String _userRole = 'user'; // Default to guest
  bool _recipientIsPro = false; // For safety banner logic
  bool _isLoadingStatus = true;
  bool _isAuthorized = false; // Security check for guessable Chat IDs

  // Constants
  int _messageLimit = 30; // Initial pagination limit
  int _lastLimitUpdate = 0; // Lock to prevent infinite read loops
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    // Listen for scroll to load older messages smoothly
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 50) {
        if (DateTime.now().millisecondsSinceEpoch - _lastLimitUpdate > 1000) {
          setState(() {
            _messageLimit += 30;
            _lastLimitUpdate = DateTime.now().millisecondsSinceEpoch;
          });
        }
      }
    });

    _fetchStatuses();
    _markMessagesAsRead();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  // --- 1. UPDATED STATUS FETCH: Check both Sender and Recipient ---
  Future<void> _fetchStatuses() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // 1. VERIFY USER BELONGS TO THIS CHAT (Stops ID Guessing)
      final chatDoc = await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .get();
      bool authorized = false;

      if (chatDoc.exists) {
        List participants = chatDoc.data()?['participants'] ?? [];
        if (participants.contains(user.uid)) {
          authorized = true;
        }
      } else {
        // If chat doesn't exist yet, it's a brand new chat they are initiating
        authorized = true;
      }

      // ✅ SET AUTHORIZED IMMEDIATELY SO THE CHAT LOADS
      if (mounted) {
        setState(() {
          _isAuthorized = authorized;
        });
      }

      // 2. FETCH PROFILES IN A SEPARATE TRY-CATCH
      // This prevents "Permission Denied" errors on the users table from crashing the chat screen!
      try {
        final senderDoc = await _firestore.collection('users').doc(user.uid).get();
        final recipientDoc = await _firestore.collection('users').doc(widget.recipientId).get();

        if (mounted) {
          setState(() {
            if (senderDoc.exists) {
              _userPlan = senderDoc.data()?['planTier'] ?? 'free';
              _userRole = senderDoc.data()?['role'] ?? 'user';
            }
            if (recipientDoc.exists) {
              _recipientIsPro = recipientDoc.data()?['planTier'] == 'pro';
            }
          });
        }
      } catch (profileError) {
        debugPrint("Profile fetch error ignored: $profileError");
      }

    } catch (e) {
      debugPrint("Error fetching statuses: $e");
    } finally {
      if (mounted) setState(() => _isLoadingStatus = false);
    }
  }

  void _markMessagesAsRead() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final unreadMessages = await _firestore
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages')
        .where('senderId', isEqualTo: widget.recipientId)
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in unreadMessages.docs) {
      await doc.reference.update({'isRead': true});
    }
  }

  // --- 2. UPDATED SEND LOGIC: Role-based limits ---
  void _sendMessage() async {
    final user = _auth.currentUser;
    if (user == null || _messageController.text.trim().isEmpty) return;

    // Enforce Freemium Message Limits
    if (!_recipientIsPro &&
        _userPlan != 'pro' &&
        _userPlan != 'premium' &&
        _userRole != 'admin') {
      final chatDocs = await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .get();
      if (chatDocs.docs.length >= 10) {
        // Limit free chats to 10 messages
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('chat_limit_reached') ??
                  "Free chat limit reached. Upgrade to Pro for unlimited messaging.",
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    final messageText = _messageController.text.trim();
    _messageController.clear();

    try {
      final messageData = {
        'senderId': user.uid,
        'receiverId': widget.recipientId,
        'message': messageText,
        'timestamp': Timestamp.now(), // Locks message at the bottom instantly
        'isRead': false,
      };

      // Add message to the subcollection
      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add(messageData);

      // Update the main chat document for the Inbox view
      Map<String, dynamic> updateData = {
        'lastMessage': messageText,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount_${widget.recipientId}': FieldValue.increment(1),
        // Ensure participants array is present for the Admin's Inbox query
        'participants': FieldValue.arrayUnion([user.uid, widget.recipientId]),
      };

      if (widget.hotelId != null) {
        updateData['hotelId'] = widget.hotelId;
        updateData['guestName'] = widget.recipientName;
      }

      // Using set with merge prevents a crash if the chat document doesn't exist yet
      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .set(updateData, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Error sending message: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoadingStatus) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: theme.primaryColor),
        ),
      );
    }

    // --- BLOCK UNAUTHORIZED ACCESS ---
    if (!_isAuthorized) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(
            context.tr('access_denied') ?? "Access Denied",
            style: GoogleFonts.poppins(
              color: theme.textTheme.bodyLarge?.color,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: theme.cardColor,
          elevation: 0,
          iconTheme: IconThemeData(color: theme.iconTheme.color),
        ),
        body: Center(
          child: Text(
            context.tr('no_permission') ??
                "You do not have permission to view this chat.",
            style: GoogleFonts.poppins(color: Colors.grey),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.recipientName,
              style: GoogleFonts.poppins(
                color: theme.textTheme.bodyLarge?.color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _recipientIsPro
                  ? context.tr('verified_provider') ?? "Verified Provider"
                  : context.tr('community_member') ?? "Community Member",
              style: GoogleFonts.poppins(
                color: _recipientIsPro ? theme.primaryColor : Colors.grey,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        backgroundColor: theme.cardColor,
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.05),
        iconTheme: IconThemeData(color: theme.iconTheme.color),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('chats')
                    .doc(widget.chatId)
                    .collection('messages')
                    .orderBy('timestamp', descending: true)
                    .limit(_messageLimit) // Stops massive Firebase Read Spikes
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData)
                    return Center(
                      child: CircularProgressIndicator(
                        color: theme.primaryColor,
                      ),
                    );

                  final messages = snapshot.data!.docs;
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    reverse: true,
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final data =
                          messages[index].data() as Map<String, dynamic>;
                      final bool isMe =
                          data['senderId'] == _auth.currentUser?.uid;
                      return _buildChatBubble(
                        data['message'],
                        isMe,
                        data['timestamp'],
                        theme,
                      );
                    },
                  );
                },
              ),
            ),
            _buildMessageInput(theme, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput(ThemeData theme, bool isDark) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).padding.bottom,
      ), // OS SafeArea Padding
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: theme.textTheme.bodyLarge?.color,
              ),
              decoration: InputDecoration(
                hintText: context.tr('type_message') ?? "Type a message...",
                hintStyle: GoogleFonts.poppins(color: Colors.grey[500]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.primaryColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: theme.primaryColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(
    String message,
    bool isMe,
    Timestamp? time,
    ThemeData theme,
  ) {
    final isDark = theme.brightness == Brightness.dark;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe
              ? theme.primaryColor
              : (isDark ? Colors.grey[800] : Colors.white),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: isMe
                ? const Radius.circular(20)
                : const Radius.circular(0),
            bottomRight: isMe
                ? const Radius.circular(0)
                : const Radius.circular(20),
          ),
          boxShadow: [
            if (!isDark && !isMe)
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: GoogleFonts.poppins(
                color: isMe ? Colors.white : theme.textTheme.bodyLarge?.color,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            if (time != null)
              Text(
                DateFormat('hh:mm a').format(time.toDate()),
                style: GoogleFonts.poppins(
                  color: isMe ? Colors.white70 : Colors.grey[500],
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

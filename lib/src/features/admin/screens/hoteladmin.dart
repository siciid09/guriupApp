// lib/src/features/admin/screens/hoteladmin.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/bookingman.dart';
import 'package:guriup/src/features/admin/screens/newdash/dash.dart';
import 'package:guriup/src/features/admin/screens/newdash/hotel_analytics.dart';
///import 'package:guriup/src/features/hotels/bookingman.dart';
import 'package:intl/intl.dart';

// Your existing imports
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/admin/screens/newdash/hotel_admin_profile.dart';
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
import 'package:guriup/src/features/admin/screens/newdash/restaurantman.dart';
import 'package:guriup/src/features/admin/screens/newdash/roomsman.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class HotelAdminScreen extends StatefulWidget {
  const HotelAdminScreen({super.key});

  @override
  State<HotelAdminScreen> createState() => _HotelAdminScreenState();
}

class _HotelAdminScreenState extends State<HotelAdminScreen> {
  int _currentIndex = 0;
  bool _isLoading = true;

  // Real User Data
  String? _hotelId;
  String _hotelName = "Loading...";
  bool _isPro = false;
  String? _profilePic;
  Map<String, dynamic>? _fullHotelData;
  DateTime? _planExpiryDate;
  String _userPlan = 'free';

  StreamSubscription<DocumentSnapshot>? _hotelSubscription;

  @override
  void initState() {
    super.initState();
    _fetchAdminContext();
  }

  @override
  void dispose() {
    _hotelSubscription?.cancel();
    super.dispose();
  }

  Future<void> _fetchAdminContext() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // ✅ FIX: Fetch hotel assignment from API, NOT Firebase Firestore
      String? managedHotelId;
      final hotelRes = await HotelApiService().getHotels(adminId: user.uid);
      
      if (hotelRes.isSuccess && hotelRes.data != null && hotelRes.data!.isNotEmpty) {
        final hotelData = hotelRes.data![0];
        managedHotelId = hotelData['id'] ?? hotelData['_id'];
        
        if (hotelData['planExpiryDate'] != null) {
          _planExpiryDate = DateTime.tryParse(hotelData['planExpiryDate'].toString());
        }
      }

      if (managedHotelId != null) {
        if (mounted) {
          setState(() {
            _hotelId = managedHotelId;
          });
        }

        // ✅ Fetch Hotel via API
        final response = await HotelApiService().getHotelById(managedHotelId);
        if (response.isSuccess && response.data != null && mounted) {
          setState(() {
            _hotelName = response.data?['name'] ?? "My Hotel";
            _fullHotelData = response.data;
            List<dynamic> images = response.data?['images'] ?? [];
            _profilePic = images.isNotEmpty ? images.first.toString() : user.photoURL;
            _isLoading = false;
          });
        } else {
          if (mounted) setState(() => _isLoading = false);
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error fetching dashboard context: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // REAL-TIME SYNC: Update the UI instantly if the subscription changes globally
    final subProvider = context.watch<SubscriptionProvider>();
    _isPro = subProvider.isPro;
    _userPlan = subProvider.currentTier.name;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const Center(
            child: CircularProgressIndicator(color: Color(0xFF6366F1))),
      );
    }

    if (_hotelId == null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.domain_disabled_rounded,
                  size: 80, color: Colors.grey[400]),
              const SizedBox(height: 20),
              Text("No Hotel Assigned",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.bodyLarge?.color)),
              const SizedBox(height: 8),
              Text("Please contact support to link your property.",
                  style: GoogleFonts.plusJakartaSans(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    final List<Widget> pages = [
      OverviewTab(
        hotelId: _hotelId!, 
        planTier: _userPlan,
        // Pass the function to change tabs dynamically
        onNavigateTab: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
      HotelAnalyticsTab(
          hotelId: _hotelId!,
          planTier: _userPlan,
          planExpiryDate: _planExpiryDate),
      BookingsDashboardScreen(hotelId: _hotelId!),
      RoomManagementScreen(hotelId: _hotelId!),
      _ChatsTab(hotelId: _hotelId!, isPro: _isPro),
      const RestaurantManScreen(),
    ];

    // ✅ SMART DEVICE ADAPTATION
    // Using extendBody allows the pages (like lists) to scroll BEHIND the floating bottom nav safely.
    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      // Placing the floating nav in the native bottomNavigationBar slot ensures it plays nice with the system.
      bottomNavigationBar: _buildSmartFloatingBottomNav(theme, isDark),
      body: Column(
        children: [
          _buildModernTopBar(theme, isDark),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: pages,
            ),
          ),
        ],
      ),
    );
  }

  // --- MODERN TOP BAR ---
  Widget _buildModernTopBar(ThemeData theme, bool isDark) {
    // Safeguard the top bar from device notches dynamically
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.only(
          top: topPadding == 0 ? 16 : topPadding + 10,
          left: 24,
          right: 24,
          bottom: 16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
            bottom: BorderSide(
                color:
                    isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getGreeting(),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF6366F1),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5),
                ),
                const SizedBox(height: 4),
                Text(
                  _hotelName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      color: theme.textTheme.bodyLarge?.color,
                      fontWeight: FontWeight.w800,
                      fontSize: 22),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: () => _showFullProfileSheet(context),
            child: Hero(
              tag: 'profile_avatar',
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF6366F1), width: 2),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF6366F1).withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: theme.cardColor,
                  backgroundImage:
                      _profilePic != null ? NetworkImage(_profilePic!) : null,
                  child: _profilePic == null
                      ? const Icon(Icons.person, color: Color(0xFF6366F1))
                      : null,
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  // --- AUTO SMART DEVICE BOTTOM NAV ---
  Widget _buildSmartFloatingBottomNav(ThemeData theme, bool isDark) {
    final items = [
      {'icon': Icons.dashboard_rounded, 'label': 'Overview'},
      {'icon': Icons.insights_rounded, 'label': 'Analytics'},
      {'icon': Icons.book_online_rounded, 'label': 'Bookings'},
      {'icon': Icons.bed_rounded, 'label': 'Rooms'},
      {'icon': Icons.chat_bubble_rounded, 'label': 'Chats'},
      {'icon': Icons.restaurant_menu_rounded, 'label': 'Dining'},
    ];

    // Grabbing the bottom safe area to prevent overlapping with iOS indicator / Android gestures
    final bottomSafeArea = MediaQuery.of(context).padding.bottom;

    return Padding(
      // Dynamic padding: If the device has a safe area (bottomSafeArea > 0), use it + slight margin.
      // If it's an older device with physical buttons (0), give it a comfortable 20px padding.
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, bottomSafeArea > 0 ? bottomSafeArea + 10 : 20),
      child: Container(
        height: 75, // Perfect height for icons + always-visible text
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
          borderRadius: BorderRadius.circular(35),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withOpacity(0.5)
                  : Colors.black.withOpacity(0.08),
              blurRadius: 25,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            )
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(35),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(items.length, (index) {
              final isSelected = _currentIndex == index;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    // Instantly switches the visible tab in the IndexedStack
                    setState(() => _currentIndex = index);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutQuint,
                    margin:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF6366F1).withOpacity(0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          items[index]['icon'] as IconData,
                          color: isSelected
                              ? const Color(0xFF6366F1)
                              : (isDark ? Colors.grey[500] : Colors.grey[400]),
                          size: 24,
                        ),
                        const SizedBox(height: 4),
                        // ✅ ALWAYS VISIBLE LABELS: FittedBox guarantees scaling across tight spaces
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              items[index]['label'] as String,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? const Color(0xFF6366F1)
                                      : (isDark
                                          ? Colors.grey[500]
                                          : Colors.grey[400])),
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good Morning,";
    if (hour < 17) return "Good Afternoon,";
    return "Good Evening,";
  }

  // --- PREMIUM FULL SCREEN SETTINGS MODAL ---
  void _showFullProfileSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.95,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 16),
            Expanded(
              child: _ProfileTab(
                hotelId: _hotelId!,
                isPro: _isPro,
                fullHotelData: _fullHotelData, // Passed down for editing
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MODERN CHATS / INBOX
// ============================================================================
class _ChatsTab extends StatefulWidget {
  final String hotelId;
  final bool isPro;
  const _ChatsTab({required this.hotelId, required this.isPro});

  @override
  State<_ChatsTab> createState() => _ChatsTabState();
}

class _ChatsTabState extends State<_ChatsTab> {
  String _searchQuery = "";
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Premium lock removed - Chats are now free for all users!

    return Column(
      children: [
        // --- MODERN SEARCH BAR ---
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Container(
            decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 15,
                        offset: const Offset(0, 8))
                ]),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase()),
              style: GoogleFonts.plusJakartaSans(
                  color: theme.textTheme.bodyLarge?.color),
              decoration: InputDecoration(
                hintText: "Search guests or messages...",
                hintStyle: GoogleFonts.plusJakartaSans(
                    color: Colors.grey, fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF6366F1)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 18),
              ),
            ),
          ),
        ),

        // --- CHAT LIST ---
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('chats')
                .where(Filter.or(
                  Filter('hotelId', isEqualTo: widget.hotelId),
                  Filter('propertyId', isEqualTo: widget.hotelId),
                ))
                // .orderBy is REMOVED here to completely bypass the Missing Index crash
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Text("Error loading chats",
                        style: GoogleFonts.plusJakartaSans(color: Colors.red)));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              // 1. Get docs and sort them LOCALLY in Dart to bypass Firestore index requirements
              var allChats = snapshot.data?.docs.toList() ?? [];
              allChats.sort((a, b) {
                final aData = a.data() as Map<String, dynamic>;
                final bData = b.data() as Map<String, dynamic>;
                final aTime = aData['lastMessageTime'] as Timestamp?;
                final bTime = bData['lastMessageTime'] as Timestamp?;
                
                if (aTime == null && bTime == null) return 0;
                if (aTime == null) return 1;
                if (bTime == null) return -1;
                return bTime.compareTo(aTime); // Descending (newest first)
              });

              // 2. Filter search query
              final filteredChats = allChats.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = (data['guestName'] ??
                        data['userName'] ??
                        data['customerName'] ??
                        'Guest')
                    .toString()
                    .toLowerCase();
                final msg =
                    (data['lastMessage'] ?? '').toString().toLowerCase();
                return _searchQuery.isEmpty ||
                    name.contains(_searchQuery) ||
                    msg.contains(_searchQuery);
              }).toList();

              if (filteredChats.isEmpty) {
                return _buildEmptyState(
                    _searchQuery.isEmpty
                        ? "No Messages Yet"
                        : "No results found",
                    Icons.chat_bubble_outline_rounded,
                    context);
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(24, 0, 24,
                    120), // Padding ensures content scrolls above nav
                itemCount: filteredChats.length,
                itemBuilder: (context, index) {
                  final doc = filteredChats[index];
                  final data = doc.data() as Map<String, dynamic>;

                  final name = data['guestName'] ??
                      data['userName'] ??
                      data['customerName'] ??
                      'Guest';
                  final imageUrl =
                      data['guestImage'] ?? data['userImage'] ?? data['avatar'];
                  final lastMsg = data['lastMessage'] ?? 'Started a chat';
                  final unread = data['unreadCount_${currentUserId}'] ??
                      data['unreadCount'] ??
                      0;
                  final isUnread = unread > 0;

                  String recipientId = 'unknown';
                  if (data['participants'] is List) {
                    final parts = List<String>.from(data['participants']);
                    recipientId = parts.firstWhere((id) => id != currentUserId,
                        orElse: () => 'unknown');
                  } else {
                    recipientId =
                        data['guestId'] ?? data['userId'] ?? 'unknown';
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                            color: isUnread
                                ? const Color(0xFF6366F1).withOpacity(0.5)
                                : Colors.transparent,
                            width: 1.5),
                        boxShadow: [
                          if (!isDark)
                            BoxShadow(
                                color: Colors.black.withOpacity(0.02),
                                blurRadius: 10,
                                offset: const Offset(0, 4))
                        ]),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                        chatId: doc.id,
                                        recipientId: recipientId,
                                        recipientName: name,
                                      )));
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor:
                                    const Color(0xFF6366F1).withOpacity(0.1),
                                backgroundImage: imageUrl != null &&
                                        imageUrl.toString().isNotEmpty
                                    ? NetworkImage(imageUrl)
                                    : null,
                                child: imageUrl == null ||
                                        imageUrl.toString().isEmpty
                                    ? const Icon(Icons.person,
                                        color: Color(0xFF6366F1))
                                    : null,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name,
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 16,
                                            fontWeight: isUnread
                                                ? FontWeight.w800
                                                : FontWeight.bold,
                                            color: theme
                                                .textTheme.bodyLarge?.color)),
                                    const SizedBox(height: 4),
                                    Text(lastMsg,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 14,
                                            fontWeight: isUnread
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            color: isUnread
                                                ? theme
                                                    .textTheme.bodyLarge?.color
                                                : Colors.grey[500])),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (data['lastMessageTime'] != null)
                                    Text(
                                        DateFormat('hh:mm a').format(
                                            (data['lastMessageTime']
                                                    as Timestamp)
                                                .toDate()),
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            color: isUnread
                                                ? const Color(0xFF6366F1)
                                                : Colors.grey,
                                            fontWeight: isUnread
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                  const SizedBox(height: 8),
                                  if (isUnread)
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFF6366F1),
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                        child: Text(unread.toString(),
                                            style: GoogleFonts.plusJakartaSans(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold)))
                                ],
                              )
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPremiumLockState(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.workspace_premium_rounded,
                size: 64, color: Colors.orange),
          ),
          const SizedBox(height: 24),
          Text("Premium Inbox Locked",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: theme.textTheme.bodyLarge?.color)),
          const SizedBox(height: 12),
          Text(
              "Upgrade to a Premium Plan to unlock real-time direct messaging with your guests and drive more sales.",
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.grey[600], fontSize: 15, height: 1.5)),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16))),
              onPressed: () {},
              child: Text("UPGRADE NOW",
                  style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1)),
            ),
          )
        ],
      ),
    );
  }
}

Widget _buildEmptyState(String msg, IconData icon, BuildContext context) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white10
                  : Colors.grey[50],
              shape: BoxShape.circle),
          child: Icon(icon, size: 48, color: Colors.grey[400]),
        ),
        const SizedBox(height: 20),
        Text(msg,
            style: GoogleFonts.plusJakartaSans(
                color: Colors.grey[500],
                fontSize: 16,
                fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

// ============================================================================
// MODERN PROFILE & SETTINGS (Manage Hotel)
// ============================================================================
class _ProfileTab extends StatelessWidget {
  final String hotelId;
  final bool isPro;
  final Map<String, dynamic>? fullHotelData;

  const _ProfileTab({
    required this.hotelId,
    required this.isPro,
    this.fullHotelData,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (user == null) {
      return Center(
          child: Text("Not logged in",
              style: GoogleFonts.plusJakartaSans(
                  color: theme.textTheme.bodyLarge?.color)));
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return Center(
              child: Text("Profile data not found.",
                  style: GoogleFonts.plusJakartaSans(
                      color: theme.textTheme.bodyLarge?.color)));
        }

        final userData = snapshot.data!.data() as Map<String, dynamic>;
        final role = userData['role'] ?? 'User';
        final planTier = userData['planTier'] ?? 'free';
        final isVerified = userData['isVerified'] ?? false;
        final planExpiryDate =
            (userData['planExpiryDate'] as Timestamp?)?.toDate();

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Settings & Management",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: theme.textTheme.bodyLarge?.color)),
              const SizedBox(height: 24),

              // --- 1. PREMIUM HEADER ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                      color: isDark
                          ? Colors.white10
                          : Colors.black.withOpacity(0.05)),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 20,
                          offset: const Offset(0, 10))
                  ],
                ),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Hero(
                          tag: 'profile_avatar',
                          child: CircleAvatar(
                            radius: 56,
                            backgroundColor:
                                const Color(0xFF6366F1).withOpacity(0.1),
                            backgroundImage: user.photoURL != null
                                ? NetworkImage(user.photoURL!)
                                : null,
                            child: user.photoURL == null
                                ? const Icon(Icons.person,
                                    size: 50, color: Color(0xFF6366F1))
                                : null,
                          ),
                        ),
                        if (isVerified)
                          const CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.white,
                              child: Icon(Icons.verified,
                                  color: Colors.blue, size: 24))
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(user.displayName ?? "Hotel Partner",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color)),
                    const SizedBox(height: 4),
                    Text(user.email ?? "",
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.grey[500], fontSize: 15)),
                    const SizedBox(height: 20),

                    // PRO BADGE
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isPro
                            ? Colors.orange.withOpacity(0.1)
                            : Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: isPro
                                ? Colors.orange.withOpacity(0.3)
                                : Colors.grey.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                              isPro
                                  ? Icons.workspace_premium
                                  : Icons.stars_rounded,
                              size: 20,
                              color: isPro ? Colors.orange : Colors.grey[600]),
                          const SizedBox(width: 8),
                          Text(
                              isPro
                                  ? "${planTier.toString().toUpperCase()} PLAN"
                                  : "FREE PLAN",
                              style: GoogleFonts.plusJakartaSans(
                                  color:
                                      isPro ? Colors.orange : Colors.grey[600],
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    if (isPro && planExpiryDate != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        "Active until ${DateFormat('MMMM dd, yyyy').format(planExpiryDate)}",
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.green,
                            fontSize: 13,
                            fontWeight: FontWeight.bold),
                      ),
                    ]
                  ],
                ),
              ),

              const SizedBox(height: 32),
              Text("Management",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[500])),
              const SizedBox(height: 16),

              // --- 2. EDIT HOTEL ACTION ---
              _buildSettingsTile(
                theme: theme,
                isDark: isDark,
                icon: Icons.edit_note_rounded,
                iconColor: const Color(0xFF6366F1),
                title: "Edit Property Profile",
                subtitle: "Update hotel name, images, and details",
                onTap: () {
                  if (hotelId.isNotEmpty && fullHotelData != null) {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => HotelAdminProfileScreen(
                                hotelId: hotelId, hotelData: fullHotelData!)));
                  }
                },
              ),
              const SizedBox(height: 12),

              _buildSettingsTile(
                theme: theme,
                isDark: isDark,
                icon: Icons.badge_rounded,
                iconColor: Colors.blue,
                title: "Account Role",
                trailingText: role.toString().toUpperCase(),
              ),

              const SizedBox(height: 32),
              Text("Account",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[500])),
              const SizedBox(height: 16),

              // --- 3. ACTIONS ---
              if (!isPro) ...[
                _buildSettingsTile(
                  theme: theme,
                  isDark: isDark,
                  icon: Icons.rocket_launch_rounded,
                  iconColor: Colors.orange,
                  title: "Upgrade to Premium",
                  subtitle: "Unlock chats and advanced analytics",
                  onTap: () {},
                ),
                const SizedBox(height: 12),
              ],

              _buildSettingsTile(
                theme: theme,
                isDark: isDark,
                icon: Icons.logout_rounded,
                iconColor: Colors.red,
                title: "Log Out",
                onTap: () async {
                  Navigator.pop(context);
                  await FirebaseAuth.instance.signOut();
                },
              ),
              const SizedBox(height: 60), // Padding for scrolling
            ],
          ),
        );
      },
    );
  }

  Widget _buildSettingsTile({
    required ThemeData theme,
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    String? trailingText,
    VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: iconColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: iconColor, size: 26),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: title == "Log Out"
                                  ? Colors.red
                                  : theme.textTheme.bodyLarge?.color)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(subtitle,
                            style: GoogleFonts.plusJakartaSans(
                                color: Colors.grey[500], fontSize: 13)),
                      ]
                    ],
                  ),
                ),
                if (trailingText != null)
                  Text(trailingText,
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold, color: Colors.grey[500]))
                else if (onTap != null)
                  const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

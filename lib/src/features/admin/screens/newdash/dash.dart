import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/hotels/bookingman.dart';
import 'package:intl/intl.dart';

// --- PROJECT IMPORTS ---
import 'package:guriup/src/core/language_provider.dart';
//import 'package:guriup/src/features/admin/screens/newdash/bookingman.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
//import 'package:guriup/src/features/subscription/subscription_screen.dart';

class OverviewTab extends StatefulWidget {
  final String hotelId;
  final String planTier;

  const OverviewTab({
    super.key,
    required this.hotelId,
    this.planTier = 'free',
  });

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  bool _isLoading = true;

  // --- REAL DATA STATES ---
  int _totalBookings = 0;
  int _activeRooms = 0;
  double _todaysRevenue = 0.0;
  int _newLeadsToday = 0;

  List<Map<String, dynamic>> _recentBookings = [];
  List<Map<String, dynamic>> _recentLeads = [];
  List<Map<String, dynamic>> _recentChats = [];

  @override
  void initState() {
    super.initState();
    _fetchOverviewData();
  }

  Future<void> _fetchOverviewData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);

      // 1. FETCH BOOKINGS & REVENUE
      final bookingsSnap = await FirebaseFirestore.instance
          .collection('bookings')
          .where('hotelId', isEqualTo: widget.hotelId)
          .orderBy('createdAt', descending: true)
          .get();

      int tBookings = 0;
      double tRevToday = 0.0;
      List<Map<String, dynamic>> recBookings = [];

      for (var doc in bookingsSnap.docs) {
        final data = doc.data();
        data['id'] = doc.id;
        tBookings++;

        if (recBookings.length < 5) {
          recBookings.add(data);
        }

        String status = (data['paymentStatus'] ?? data['status'] ?? 'pending')
            .toString()
            .toLowerCase();
        Timestamp? createdAt = data['createdAt'];

        if (createdAt != null &&
            ['confirmed', 'paid', 'checked-in', 'completed'].contains(status)) {
          if (createdAt.toDate().isAfter(startOfDay)) {
            tRevToday += (data['totalAmount'] ?? 0.0) as num;
          }
        }
      }

      // 2. FETCH ACTIVE ROOMS
      final roomsSnap = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('rooms')
          .where('status',
              isEqualTo: 'published') // Updated to match actual db status
          .get();

      // 3. FETCH LEADS
      final analyticsSnap = await FirebaseFirestore.instance
          .collection('analytics_views')
          .where('hotelId', isEqualTo: widget.hotelId)
          .orderBy('timestamp', descending: true)
          .get();

      int leadsToday = 0;
      List<Map<String, dynamic>> recLeads = [];

      for (var doc in analyticsSnap.docs) {
        final data = doc.data();
        final type = data['type'];

        if (type == 'click_whatsapp' || type == 'click_call') {
          Timestamp? ts = data['timestamp'];
          if (ts != null) {
            if (ts.toDate().isAfter(startOfDay)) leadsToday++;
            if (recLeads.length < 5) recLeads.add(data);
          }
        }
      }

      // 4. FETCH LATEST CHATS
      final chatsSnap = await FirebaseFirestore.instance
          .collection('chats')
          .where('hotelId', isEqualTo: widget.hotelId)
          .orderBy('lastMessageTime', descending: true)
          .limit(3)
          .get();

      if (mounted) {
        setState(() {
          _totalBookings = tBookings;
          _todaysRevenue = tRevToday;
          _recentBookings = recBookings;
          _activeRooms = roomsSnap.docs.length;
          _newLeadsToday = leadsToday;
          _recentLeads = recLeads;
          _recentChats = chatsSnap.docs.map((d) => d.data()).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Overview Fetch Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- SMART EXTRACTORS ---
  String _getName(Map<String, dynamic> data) {
    return data['customerName'] ??
        data['guestName'] ??
        data['userName'] ??
        'Unknown Guest';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color;

    // SECURE PLAN CHECK
    final bool isPro =
        PlanConfig.getLimits(PlanConfig.parseTier(widget.planTier))
            .canAccessAnalytics;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const Center(
            child: CircularProgressIndicator(
                color: Color(0xFF2563EB), strokeWidth: 3)),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF8FAFC),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat('EEEE, MMM d').format(DateTime.now()),
                style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2)),
            Text(context.tr('dashboard_overview') ?? "Dashboard Overview",
                style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF1E293B),
                    fontWeight: FontWeight.w900,
                    fontSize: 24)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchOverviewData,
        color: const Color(0xFF2563EB),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- 1. SUPER MODERN COLORED DATA CARDS ---
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.1,
                children: [
                  _SuperCard(
                    title: "Total Bookings",
                    value: _totalBookings.toString(),
                    icon: Icons.calendar_month_rounded,
                    gradient: const [Color(0xFF3B82F6), Color(0xFF2563EB)],
                    isLocked: false,
                  ),
                  _SuperCard(
                    title: "Active Rooms",
                    value: _activeRooms.toString(),
                    icon: Icons.meeting_room_rounded,
                    gradient: const [Color(0xFFA855F7), Color(0xFF7E22CE)],
                    isLocked: false,
                  ),
                  _SuperCard(
                    title: "Today's Revenue",
                    value: NumberFormat.currency(symbol: '\$')
                        .format(_todaysRevenue),
                    icon: Icons.account_balance_wallet_rounded,
                    gradient: const [Color(0xFF10B981), Color(0xFF059669)],
                    isLocked: !isPro,
                  ),
                  _SuperCard(
                    title: "New Leads",
                    value: _newLeadsToday.toString(),
                    icon: Icons.auto_graph_rounded,
                    gradient: const [Color(0xFFF59E0B), Color(0xFFD97706)],
                    isLocked: !isPro,
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // --- 2. RECENT BOOKINGS ---
              _buildSectionHeader("Recent Bookings", onAction: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            BookingsDashboardScreen(hotelId: widget.hotelId)));
              }),
              const SizedBox(height: 16),
              if (_recentBookings.isEmpty)
                _buildEmptyState(
                    "No recent bookings yet.", Icons.event_busy_rounded)
              else
                Container(
                  decoration: _modernBoxDecoration(),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _recentBookings.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                      final booking = _recentBookings[index];
                      final status = booking['status'] ?? 'pending';
                      final guestName = _getName(booking);
                      final amount = booking['totalAmount'] ?? 0;
                      final initials = guestName.length > 1
                          ? guestName.substring(0, 2).toUpperCase()
                          : '?';

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        onTap: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => BookingsDashboardScreen(
                                      hotelId: widget.hotelId)));
                        },
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(0xFFDBEAFE),
                          child: Text(initials,
                              style: GoogleFonts.plusJakartaSans(
                                  color: const Color(0xFF2563EB),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13)),
                        ),
                        title: Text(guestName,
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: const Color(0xFF1E293B))),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                              "Status: ${status.toString().toUpperCase()}",
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _getStatusColor(status))),
                        ),
                        trailing: Text("\$$amount",
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: const Color(0xFF0F172A))),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 32),

              // --- 3. LATEST LEADS ---
              _buildSectionHeader("Latest Leads"),
              const SizedBox(height: 16),
              Stack(
                children: [
                  if (_recentLeads.isEmpty && isPro)
                    _buildEmptyState(
                        "No leads generated yet.", Icons.query_stats_rounded)
                  else
                    Container(
                      decoration: _modernBoxDecoration(),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount:
                            _recentLeads.isEmpty ? 2 : _recentLeads.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        itemBuilder: (context, index) {
                          final isWa = isPro
                              ? _recentLeads[index]['type'] == 'click_whatsapp'
                              : (index % 2 == 0);
                          final leadColor = isWa
                              ? const Color(0xFF10B981)
                              : const Color(0xFF2563EB);

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 8),
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: leadColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Icon(
                                  isWa
                                      ? Icons.mark_chat_unread_rounded
                                      : Icons.phone_in_talk_rounded,
                                  color: leadColor,
                                  size: 20),
                            ),
                            title: Text(
                                isWa ? "WhatsApp Inquiry" : "Direct Phone Call",
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: const Color(0xFF1E293B))),
                            subtitle: Text("From Hotel Listing Profile",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w600)),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 14,
                                color: Color(0xFFCBD5E1)),
                          );
                        },
                      ),
                    ),
                  if (!isPro)
                    _buildModernLockOverlay("Upgrade to view lead sources"),
                ],
              ),
              const SizedBox(height: 32),

              // --- 4. RECENT MESSAGES ---
              _buildSectionHeader("Recent Messages"),
              const SizedBox(height: 16),
              Stack(
                children: [
                  if (_recentChats.isEmpty && isPro)
                    _buildEmptyState("No recent messages.",
                        Icons.chat_bubble_outline_rounded)
                  else
                    Container(
                      decoration: _modernBoxDecoration(),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount:
                            _recentChats.isEmpty ? 2 : _recentChats.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        itemBuilder: (context, index) {
                          final chat = isPro
                              ? _recentChats[index]
                              : {
                                  'guestName': 'Locked Guest',
                                  'lastMessage': 'Locked message content...'
                                };
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 8),
                            leading: const CircleAvatar(
                                backgroundColor: Color(0xFFF1F5F9),
                                child: Icon(Icons.person_rounded,
                                    color: Color(0xFF94A3B8))),
                            title: Text(chat['guestName'] ?? 'Guest',
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: const Color(0xFF1E293B))),
                            subtitle: Text(chat['lastMessage'] ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500)),
                            trailing: const Icon(Icons.chevron_right_rounded,
                                color: Color(0xFFCBD5E1)),
                          );
                        },
                      ),
                    ),
                  if (!isPro)
                    _buildModernLockOverlay("Upgrade to view direct chats"),
                ],
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }

  // --- UI HELPERS ---

  Widget _buildSectionHeader(String title, {VoidCallback? onAction}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 10),
            Text(title,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF0F172A))),
          ],
        ),
        if (onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Text("View All",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2563EB))),
          )
      ],
    );
  }

  BoxDecoration _modernBoxDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
      boxShadow: [
        BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10))
      ],
    );
  }

  Widget _buildEmptyState(String msg, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: const Color(0xFFE2E8F0), style: BorderStyle.solid)),
      child: Column(
        children: [
          Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9), shape: BoxShape.circle),
              child: Icon(icon, size: 32, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 16),
          Text(msg,
              style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF64748B), fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildModernLockOverlay(String message) {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            color: Colors.white.withOpacity(0.4),
            child: Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 32),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 20,
                          offset: const Offset(0, 10))
                    ]),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(16)),
                        child: const Icon(Icons.lock_rounded,
                            size: 28, color: Color(0xFFD97706))),
                    const SizedBox(height: 16),
                    Text("Pro Feature",
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            color: const Color(0xFF0F172A))),
                    const SizedBox(height: 8),
                    Text(message,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const SubscriptionScreen(
                                    initialIsHotel: true))),
                        child: Text("UNLOCK NOW",
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0)),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'paid':
        return const Color(0xFF10B981);
      case 'pending':
        return const Color(0xFFF59E0B);
      case 'cancelled':
      case 'rejected':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF2563EB);
    }
  }
}

// --- SUPER MODERN COLORED DATA CARD ---
class _SuperCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final List<Color> gradient;
  final bool isLocked;

  const _SuperCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.gradient,
    required this.isLocked,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
              color: gradient[0].withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              if (isLocked)
                const Icon(Icons.lock_rounded, color: Colors.white54, size: 16),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              isLocked
                  ? Text("####",
                      style: GoogleFonts.plusJakartaSans(
                          color: Colors.white54,
                          fontSize: 24,
                          fontWeight: FontWeight.w900))
                  : Text(value,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.5)),
              const SizedBox(height: 4),
              Text(title,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withOpacity(0.8))),
            ],
          )
        ],
      ),
    );
  }
}

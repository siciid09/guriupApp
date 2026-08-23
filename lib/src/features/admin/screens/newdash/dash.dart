import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

// --- PROJECT IMPORTS ---
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/bookingman.dart';
import 'package:guriup/src/features/admin/screens/newdash/roomsman.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';

class OverviewTab extends StatefulWidget {
  final String hotelId;
  final String planTier;
  final Function(int)? onNavigateTab; // Added to control bottom nav

  const OverviewTab({
    super.key,
    required this.hotelId,
    this.planTier = 'free',
    this.onNavigateTab,
  });

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  bool _isLoading = true;

  // --- REAL COMPUTED METRICS (MATCHING WEB) ---
  int _todayArrivals = 0;
  int _todayDepartures = 0;
  int _occupancyRate = 0;
  int _occupiedRoomsCount = 0; // Added for context string
  int _cleaningRoomsCount = 0; // Dynamic cleaning count
  double _monthlyRevenue = 0.0;
  int _totalRoomsCount = 0;

  // --- LIST DATA ---
  List<Map<String, dynamic>> _pendingBookings = [];
  List<Map<String, dynamic>> _recentBookings = [];
  List<Map<String, dynamic>> _recentLeads = [];
  List<Map<String, dynamic>> _recentChats = [];

  @override
  void initState() {
    super.initState();
    _fetchOverviewData();
  }

  DateTime? _parseDate(dynamic dateVal) {
    if (dateVal == null) return null;
    if (dateVal is Timestamp) return dateVal.toDate();
    if (dateVal is DateTime) return dateVal;
    return DateTime.tryParse('$dateVal');
  }

  Future<void> _fetchOverviewData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final api = HotelApiService();

      // 1. FETCH PHYSICAL ROOMS (TRUE SOURCE OF TOTAL INVENTORY & CLEANING)
      int totalPhysicalUnits = 0;
      int cleaningCount = 0;
      int maintenanceCount = 0;

      final physicalRoomsRes = await api.getPhysicalRooms(hotelId: widget.hotelId);
      if (physicalRoomsRes.isSuccess && physicalRoomsRes.data != null) {
        final physicalList = physicalRoomsRes.data!;
        totalPhysicalUnits = physicalList.length;
        
        for (var pr in physicalList) {
          final hk = '${pr['housekeepingStatus'] ?? ''}'.toLowerCase();
          final op = '${pr['operationalStatus'] ?? ''}'.toLowerCase();
          
          if (hk == 'dirty' || hk == 'cleaning') {
            cleaningCount++;
          }
          if (op != 'active') {
            maintenanceCount++;
          }
        }
      }

      // Fallback: If no physical rooms are created yet, count from room types
      if (totalPhysicalUnits == 0) {
        final roomsRes = await api.getRooms(widget.hotelId);
        final roomsList = roomsRes.data ?? [];
        totalPhysicalUnits = roomsList.fold<int>(0, (sum, r) => sum + (int.tryParse('${r['numberOfRooms'] ?? r['roomCount'] ?? 1}') ?? 1));
      }

      // 2. FETCH BOOKINGS VIA API
      final bookingsRes = await api.getBookings(hotelId: widget.hotelId);
      final bookingsList = bookingsRes.data ?? [];

      int arrivals = 0;
      int departures = 0;
      int occupiedRooms = 0;
      double mtdRev = 0.0;

      List<Map<String, dynamic>> pending = [];
      List<Map<String, dynamic>> recBookings = [];

      for (var raw in bookingsList) {
        if (raw == null) continue;
        final data = Map<String, dynamic>.from(raw);
        final status = '${data['status'] ?? 'pending'}'.toLowerCase();
        
        final checkIn = _parseDate(data['checkIn'] ?? data['checkInDate']);
        final checkOut = _parseDate(data['checkOut'] ?? data['checkOutDate']);
        final createdAt = _parseDate(data['createdAt']);

        // Revenue (Current Month)
        if (['confirmed', 'checked-in', 'completed', 'paid'].contains(status)) {
          if (createdAt != null && createdAt.month == now.month && createdAt.year == now.year) {
            final amt = data['totalAmount'] ?? data['totalPrice'] ?? 0.0;
            mtdRev += double.tryParse('$amt') ?? 0.0;
          }
        }

        // Arrivals Today
        if (checkIn != null) {
          final checkInOnly = DateTime(checkIn.year, checkIn.month, checkIn.day);
          if (checkInOnly.isAtSameMomentAs(today) && ['pending', 'confirmed'].contains(status)) {
            arrivals++;
          }
        }

        // Departures Today
        if (checkOut != null) {
          final checkOutOnly = DateTime(checkOut.year, checkOut.month, checkOut.day);
          if (checkOutOnly.isAtSameMomentAs(today) && ['checked-in', 'confirmed'].contains(status)) {
            departures++;
          }
        }

        // In-House / Occupied Today (Checked-in or active confirmed date range)
        if (['checked-in', 'confirmed'].contains(status)) {
          if (checkIn != null && checkOut != null) {
            final inNorm = DateTime(checkIn.year, checkIn.month, checkIn.day);
            final outNorm = DateTime(checkOut.year, checkOut.month, checkOut.day);
            if ((today.isAtSameMomentAs(inNorm) || today.isAfter(inNorm)) && today.isBefore(outNorm)) {
              occupiedRooms++;
            }
          } else if (status == 'checked-in') {
            occupiedRooms++;
          }
        }

        // Collect Pending Bookings
        if (status == 'pending') {
          pending.add(data);
        }

        if (recBookings.length < 6) {
          recBookings.add(data);
        }
      }

      occupiedRooms = occupiedRooms.clamp(0, totalPhysicalUnits);
      final occRate = totalPhysicalUnits > 0 ? ((occupiedRooms / totalPhysicalUnits) * 100).clamp(0, 100).round() : 0;

      // 3. FETCH LEADS VIA API
      final analyticsData = await api.getHotelAnalytics(hotelId: widget.hotelId);
      List<Map<String, dynamic>> recLeads = [];

      if (analyticsData.isSuccess && analyticsData.data != null) {
        final recentEvents = analyticsData.data!['recentEvents'] as List? ?? [];
        for (var event in recentEvents) {
          final type = event['type'];
          if (type == 'click_whatsapp' || type == 'click_call') {
            if (recLeads.length < 5) recLeads.add(Map<String, dynamic>.from(event));
          }
        }
      }

      // 4. FETCH CHATS VIA FIRESTORE
      final chatsSnap = await FirebaseFirestore.instance
          .collection('chats')
          .where('hotelId', isEqualTo: widget.hotelId)
          .orderBy('lastMessageTime', descending: true)
          .limit(3)
          .get();

      if (mounted) {
        setState(() {
          _totalRoomsCount = totalPhysicalUnits;
          _todayArrivals = arrivals;
          _todayDepartures = departures;
          _occupancyRate = occRate;
          _occupiedRoomsCount = occupiedRooms;
          _cleaningRoomsCount = cleaningCount;
          _monthlyRevenue = mtdRev;
          _pendingBookings = pending;
          _recentBookings = recBookings;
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

  // --- QUICK ACTION STATUS UPDATE ---
  Future<void> _updateBookingStatus(String bookingId, String newStatus) async {
    try {
      final api = HotelApiService();
      await api.updateBookingStatus(bookingId: bookingId, status: newStatus);

      // Optimistic UI state update
      setState(() {
        _pendingBookings.removeWhere((b) => (b['id'] ?? b['_id']) == bookingId);
        for (var b in _recentBookings) {
          if ((b['id'] ?? b['_id']) == bookingId) {
            b['status'] = newStatus;
          }
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Booking marked as ${newStatus.toUpperCase()}"),
          backgroundColor: const Color(0xFF0F172A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to update status. Please try again.")),
      );
    }
  }

  String _getName(Map<String, dynamic> data) {
    final name = data['guestName'] ?? data['customerName'] ?? data['userName'];
    if (name == null || '$name'.trim().isEmpty) return 'Guest';
    return '$name';
  }
@override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? Colors.white10 : const Color(0xFFF1F5F9);

    final isPro = PlanConfig.getLimits(PlanConfig.parseTier(widget.planTier)).canAccessAnalytics;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: bgColor,
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF2563EB), strokeWidth: 3),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('EEEE, MMM d').format(DateTime.now()).toUpperCase(),
              style: GoogleFonts.plusJakartaSans(
                color: subTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${context.tr('dashboard_overview') ?? "Today's Overview"}',
              style: GoogleFonts.plusJakartaSans(
                color: textColor,
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchOverviewData,
        color: const Color(0xFF2563EB),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ================= 0. QUICK ACTIONS =================
              _buildSectionHeader("Quick Actions", textColor),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _QuickActionButton(
                      icon: Icons.meeting_room_outlined, 
                      label: "Manage Rooms", 
                      onTap: () {
                        if (widget.onNavigateTab != null) {
                          widget.onNavigateTab!(3);
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    _QuickActionButton(
                      icon: Icons.book_online_rounded, 
                      label: "View Bookings", 
                      onTap: () {
                        if (widget.onNavigateTab != null) {
                          widget.onNavigateTab!(2);
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    _QuickActionButton(
                      icon: Icons.calendar_month_outlined, 
                      label: "View Calendar", 
                      onTap: () {
                        if (widget.onNavigateTab != null) {
                          widget.onNavigateTab!(2);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // ================= 1. TODAY'S OVERVIEW =================
              _buildSectionHeader("Today's Overview", textColor),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.15,
                children: [
                  _StatCard(
                    title: "Arrivals Today",
                    value: "$_todayArrivals",
                    icon: Icons.flight_land_rounded,
                    iconColor: const Color(0xFF2563EB),
                    iconBg: isDark ? const Color(0xFF2563EB).withOpacity(0.2) : const Color(0xFFEFF6FF),
                  ),
                  _StatCard(
                    title: "Departures Today",
                    value: "$_todayDepartures",
                    icon: Icons.flight_takeoff_rounded,
                    iconColor: const Color(0xFFEA580C),
                    iconBg: isDark ? const Color(0xFFEA580C).withOpacity(0.2) : const Color(0xFFFFF7ED),
                  ),
                  _StatCard(
                    title: "Occupancy Rate",
                    value: "$_occupancyRate%",
                    subValue: "$_occupiedRoomsCount of $_totalRoomsCount rooms occupied",
                    icon: Icons.bed_rounded,
                    iconColor: const Color(0xFF10B981),
                    iconBg: isDark ? const Color(0xFF10B981).withOpacity(0.2) : const Color(0xFFECFDF5),
                  ),
                  _StatCard(
                    title: "MTD Revenue",
                    value: NumberFormat.currency(symbol: '\$', decimalDigits: 0).format(_monthlyRevenue),
                    icon: Icons.attach_money_rounded,
                    iconColor: const Color(0xFF8B5CF6),
                    iconBg: isDark ? const Color(0xFF8B5CF6).withOpacity(0.2) : const Color(0xFFFAF5FF),
                    isLocked: !isPro,
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // ================= 2. NEEDS ACTION (ACTIONABLE LIST) =================
              if (_pendingBookings.isNotEmpty) ...[
                _buildSectionHeader("Needs Action", textColor, count: _pendingBookings.length),
                const SizedBox(height: 12),
                Container(
                  decoration: _cardBoxDecoration(isDark, cardColor, borderColor),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _pendingBookings.take(4).length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (context, index) {
                      final b = _pendingBookings[index];
                      final rawId = b['id'] ?? b['_id'];
                      final bId = rawId != null ? '$rawId' : 'unknown';
                      final guestName = _getName(b);
                      final roomName = '${b['roomName'] ?? 'Standard Room'}';
                      final price = b['totalPrice'] ?? b['totalAmount'] ?? 0;
                      
                      final checkIn = _parseDate(b['checkIn'] ?? b['checkInDate']);
                      final checkOut = _parseDate(b['checkOut'] ?? b['checkOutDate']);
                      final inStr = checkIn != null ? DateFormat('MMM d').format(checkIn) : 'TBD';
                      final outStr = checkOut != null ? DateFormat('MMM d').format(checkOut) : 'TBD';
                      final shortId = bId.length > 6 ? bId.substring(bId.length - 6) : bId;

                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  guestName,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  "#$shortId",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: subTextColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "$inStr → $outStr  •  $roomName",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: subTextColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      "\$$price",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const _StatusBadge(status: "pending"),
                                  ],
                                ),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => _updateBookingStatus(bId, 'cancelled'),
                                      child: Text(
                                        "Decline",
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: const Color(0xFFEF4444),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    GestureDetector(
                                      onTap: () => _updateBookingStatus(bId, 'confirmed'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          "Confirm",
                                          style: GoogleFonts.plusJakartaSans(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              ],
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 28),
              ],

              // ================= 3. TODAY'S ACTIVITY =================
              _buildSectionHeader("Today's Activity", textColor),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: _cardBoxDecoration(isDark, cardColor, borderColor),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ActivityPill("$_todayArrivals Arrivals", Icons.login_rounded, const Color(0xFF2563EB)),
                    _ActivityPill("$_todayDepartures Departures", Icons.logout_rounded, const Color(0xFFEA580C)),
                    _ActivityPill("$_occupiedRoomsCount In-House", Icons.home_rounded, const Color(0xFF10B981)),
                    _ActivityPill("${_totalRoomsCount > _occupiedRoomsCount ? _totalRoomsCount - _occupiedRoomsCount : 0} Available", Icons.check_circle_outline_rounded, const Color(0xFF8B5CF6)),
                    _ActivityPill("$_cleaningRoomsCount Cleaning", Icons.cleaning_services_rounded, const Color(0xFFF59E0B)),
                  ],
                ),
              ),
              const SizedBox(height: 48),

              // ================= 5. RECENT MESSAGES =================
              _buildSectionHeader("Recent Messages", textColor),
              const SizedBox(height: 12),
              if (_recentChats.isEmpty)
                _buildEmptyState("No messages yet.", Icons.chat_bubble_outline_rounded, isDark, cardColor, borderColor, subTextColor)
              else
                Container(
                  decoration: _cardBoxDecoration(isDark, cardColor, borderColor),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _recentChats.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (context, index) {
                      final chat = _recentChats[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: isDark ? const Color(0xFF2563EB).withOpacity(0.2) : const Color(0xFFEFF6FF),
                          child: const Icon(Icons.person_rounded, color: Color(0xFF2563EB), size: 20),
                        ),
                        title: Text(
                          _getName(chat), 
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: textColor,
                          ),
                        ),
                        subtitle: Text(
                          '${chat['lastMessage'] ?? 'Sent a message'}', 
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: subTextColor,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFCBD5E1)),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }

  // --- HELPERS & DECORATIONS ---

  Widget _buildSectionHeader(String title, Color textColor, {int? count, VoidCallback? onAction}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
                letterSpacing: -0.3,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "$count",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ]
          ],
        ),
        if (onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              "View All",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF2563EB),
              ),
            ),
          ),
      ],
    );
  }

  BoxDecoration _cardBoxDecoration(bool isDark, Color cardColor, Color borderColor) {
    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: borderColor, width: 1.2),
      boxShadow: [
        if (!isDark)
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
      ],
    );
  }

  Widget _buildEmptyState(String msg, IconData icon, bool isDark, Color cardColor, Color borderColor, Color subTextColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: const Color(0xFFCBD5E1)),
          const SizedBox(height: 10),
          Text(
            msg,
            style: GoogleFonts.plusJakartaSans(
              color: subTextColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernLockOverlay(String message) {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            color: Theme.of(context).brightness == Brightness.dark 
                ? const Color(0xFF0F172A).withOpacity(0.7) 
                : Colors.white.withOpacity(0.7),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_rounded, size: 28, color: Color(0xFFD97706)),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SubscriptionScreen(initialIsHotel: true)),
                  ),
                  child: Text(
                    "UNLOCK PRO",
                    style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================= STAT CARD =================
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subValue;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final bool isLocked;

  const _StatCard({
    required this.title,
    required this.value,
    this.subValue,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.isLocked = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? Colors.white10 : const Color(0xFFF1F5F9);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 16,
              offset: const Offset(0, 6),
            )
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              if (isLocked)
                const Icon(Icons.lock_rounded, color: Color(0xFFCBD5E1), size: 14),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isLocked ? "••••" : value,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  letterSpacing: -0.5,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              if (subValue != null) ...[
                Text(
                  subValue!,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: subTextColor,
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                title.toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF94A3B8),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ================= QUICK ACTION BUTTON =================
class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF334155);
    final borderColor = isDark ? Colors.white10 : const Color(0xFFE2E8F0);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: textColor),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ================= ACTIVITY PILL =================
class _ActivityPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _ActivityPill(this.label, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(isDark ? 0.4 : 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          )
        ],
      ),
    );
  }
}

// ================= QUICK ACTION BUTTON =================
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 16, color: iconColor),
      ),
    );
  }
}

// ================= WEB-STYLE STATUS BADGE =================
class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    Color bg;
    Color text;

    switch (status.toLowerCase()) {
      case 'confirmed':
        bg = isDark ? const Color(0xFF059669).withOpacity(0.2) : const Color(0xFFECFDF5);
        text = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
        break;
      case 'checked-in':
        bg = isDark ? const Color(0xFF2563EB).withOpacity(0.2) : const Color(0xFFEFF6FF);
        text = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
        break;
      case 'checked-out':
        bg = isDark ? Colors.white10 : const Color(0xFFF1F5F9);
        text = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
        break;
      case 'cancelled':
        bg = isDark ? const Color(0xFFDC2626).withOpacity(0.2) : const Color(0xFFFEF2F2);
        text = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
        break;
      default: // pending
        bg = isDark ? const Color(0xFFD97706).withOpacity(0.2) : const Color(0xFFFFFBEB);
        text = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: text,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
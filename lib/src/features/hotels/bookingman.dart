import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:async'; // <-- ADDED FOR DEBOUNCE TIMER
import 'package:guriup/src/features/hotels/models/booking_service.dart'; // <-- ADDED FOR CANCELLATION & ASSIGNMENT

class BookingsDashboardScreen extends StatefulWidget {
  final String hotelId;

  const BookingsDashboardScreen({super.key, required this.hotelId});

  @override
  State<BookingsDashboardScreen> createState() =>
      _BookingsDashboardScreenState();
}

class _BookingsDashboardScreenState extends State<BookingsDashboardScreen> {
  String _searchQuery = "";
  String _selectedFilter = "All";
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  StreamSubscription? _alertSubscription;

  late Stream<QuerySnapshot> _defaultStream;
  late Stream<QuerySnapshot> _foodStream;

  @override
  void initState() {
    super.initState();
    _defaultStream = FirebaseFirestore.instance
        .collection('bookings')
        .where('hotelId', isEqualTo: widget.hotelId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    _foodStream = FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotelId)
        .collection('food_orders')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    _listenForNewBookings();
  }

  // --- FIX: REAL-TIME IN-APP NOTIFICATION FOR NEW BOOKINGS ---
  void _listenForNewBookings() {
    _alertSubscription = FirebaseFirestore.instance
        .collection('bookings')
        .where('hotelId', isEqualTo: widget.hotelId)
        .snapshots()
        .listen((snapshot) {
      for (var change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data != null && data['createdAt'] != null) {
            final createdAt = (data['createdAt'] as Timestamp).toDate();
            // Only alert if the booking was made in the last 2 minutes (ignores old data on load)
            if (DateTime.now().difference(createdAt).inMinutes < 2) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content:
                        Text("🛎️ New Room Booking Alert: ${_getName(data)}!"),
                    backgroundColor: const Color(0xFFF59E0B),
                    duration: const Duration(seconds: 6),
                    behavior: SnackBarBehavior.floating));
              }
            }
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _alertSubscription?.cancel(); // <-- FIX: Clean up listener
    _searchController.dispose();
    super.dispose();
  }

  final List<String> _filters = [
    "All",
    "Pending",
    "Today",
    "Upcoming",
    "Past",
    "Cancelled",
    "Food Orders" // <-- FIX: Added Admin UI tab for Food Orders
  ];

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFF59E0B); // Amber
      case 'confirmed':
        return const Color(0xFF10B981); // Emerald Green
      case 'checked-in':
        return const Color(0xFF3B82F6); // Blue
      case 'completed':
        return const Color(0xFF64748B); // Slate Gray
      case 'cancelled':
        return const Color(0xFFEF4444); // Red
      default:
        return Colors.grey;
    }
  }

  // --- DATABASE UPDATE LOGIC ---
  // ✅ TRUST THE ENGINE: Handles atomic cancellation refunds and sets physical rooms dirty on checkout
  Future<void> _updateBookingStatus(String bookingId, String newStatus, {String? physicalRoomId}) async {
    try {
      if (newStatus.toLowerCase() == 'cancelled') {
        // Securely cancel and refund inventory mathematically
        final result = await BookingService.cancelBooking(bookingId: bookingId);
        if (!result.isSuccess) throw Exception(result.message);
      } else {
        await FirebaseFirestore.instance.collection('bookings').doc(bookingId).update({
          'status': newStatus.toLowerCase(),
          if (newStatus.toLowerCase() == 'confirmed') 'paymentStatus': 'confirmed',
          'updatedAt': FieldValue.serverTimestamp()
        });

        // ✅ CRITICAL FIX: Mark physical room dirty on checkout from the main dashboard
        if (newStatus.toLowerCase() == 'completed' && physicalRoomId != null) {
          await FirebaseFirestore.instance
              .collection('hotels')
              .doc(widget.hotelId)
              .collection('physicalRooms')
              .doc(physicalRoomId)
              .update({'housekeepingStatus': 'dirty'});
        }
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Booking updated to ${newStatus.toUpperCase()}"),
          backgroundColor: const Color(0xFF10B981)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Error: ${e.toString().replaceAll('Exception: ', '')}"),
          backgroundColor: const Color(0xFFEF4444)));
    }
  }

  Future<void> _markAsPaid(String bookingId) async {
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({'paymentStatus': 'paid'});

      if (!mounted) return; // <-- Prevents crash
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Payment marked as PAID"),
          backgroundColor: Color(0xFF10B981)));
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  // --- SMART KEY EXTRACTORS (Fixes the N/A issue) ---
  String _getName(Map<String, dynamic> data) =>
      data['guestName'] ??
      data['userName'] ??
      data['customerName'] ??
      data['name'] ??
      data['fullName'] ??
      'Unknown Guest';
  String _getPhone(Map<String, dynamic> data) =>
      data['guestPhone'] ??
      data['phoneNumber'] ??
      data['phone'] ??
      data['customerPhone'] ??
      'No Phone';
  String _getRoom(Map<String, dynamic> data) =>
      data['roomTypeName'] ??
      data['roomName'] ??
      data['roomType'] ??
      data['title'] ??
      'Standard Room';
  String _getAmount(Map<String, dynamic> data) => (data['totalAmount'] ??
          data['totalPrice'] ??
          data['price'] ??
          data['amount'] ??
          '0.00')
      .toString();
  String _getGuests(Map<String, dynamic> data) =>
      (data['guests'] ?? data['numberOfGuests'] ?? data['adults'] ?? 1)
          .toString();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false, // REMOVES THE BACK BUTTON
        title: Text("Bookings",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 24,
                color: theme.textTheme.bodyLarge?.color)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. MODERN SEARCH BAR
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 15,
                        offset: const Offset(0, 5))
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  if (_debounce?.isActive ?? false) _debounce!.cancel();
                  _debounce = Timer(const Duration(milliseconds: 500), () {
                    if (mounted) {
                      // <-- Prevents fatal crash if screen is closed
                      setState(() => _searchQuery = val.toLowerCase());
                    }
                  });
                },
                style: GoogleFonts.poppins(
                    color: theme.textTheme.bodyLarge?.color),
                decoration: InputDecoration(
                  hintText: "Search guest name or ID...",
                  hintStyle:
                      GoogleFonts.poppins(color: Colors.grey, fontSize: 14),
                  prefixIcon:
                      const Icon(Icons.search, color: Colors.blueAccent),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ),

          // 2. SLEEK FILTER PILLS
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filters.length,
              itemBuilder: (context, index) {
                final filter = _filters[index];
                final isSelected = _selectedFilter == filter;
                return GestureDetector(
                  onTap: () => setState(() => _selectedFilter = filter),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.blueAccent
                          : (isDark ? Colors.grey[800] : Colors.grey[200]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(
                      child: Text(filter,
                          style: GoogleFonts.poppins(
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[700]),
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontSize: 13)),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // 3. MAIN LIST
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: () {
                // --- FIX: ROUTE TO FOOD ORDERS COLLECTION IF SELECTED ---
                if (_selectedFilter == 'Food Orders') {
                  return FirebaseFirestore.instance
                      .collection('hotels')
                      .doc(widget.hotelId)
                      .collection('food_orders')
                      .orderBy('createdAt', descending: true)
                      .limit(50)
                      .snapshots();
                }

                Query query = FirebaseFirestore.instance
                    .collection('bookings')
                    .where('hotelId', isEqualTo: widget.hotelId);

                if (_selectedFilter == 'Pending') {
                  query = query.where('status', isEqualTo: 'pending');
                } else if (_selectedFilter == 'Cancelled') {
                  query = query.where('status', isEqualTo: 'cancelled');
                }

                return query
                    .orderBy('createdAt', descending: true)
                    .limit(50)
                    .snapshots();
              }(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                      child: Text("Database Sync Required.",
                          style: GoogleFonts.poppins(color: Colors.grey)));
                }

                final allDocs = snapshot.data?.docs ?? [];
                final now = DateTime.now();
                final todayStart = DateTime(now.year, now.month, now.day);

                final isFoodTab = _selectedFilter == 'Food Orders';

                final filteredDocs = allDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final status =
                      (data['status'] ?? 'pending').toString().toLowerCase();

                  // Food Orders bypass complex date filtering
                  if (isFoodTab) {
                    final searchTarget =
                        (data['itemName'] ?? '').toString().toLowerCase();
                    if (_searchQuery.isNotEmpty &&
                        !searchTarget.contains(_searchQuery)) return false;
                    return true;
                  }

                  final guestName = _getName(data).toLowerCase();
                  final id = doc.id.toLowerCase();

                  if (_searchQuery.isNotEmpty &&
                      !guestName.contains(_searchQuery) &&
                      !id.contains(_searchQuery)) return false;

                  if (_selectedFilter == 'Cancelled' && status != 'cancelled')
                    return false;
                  if (_selectedFilter == 'Pending' && status != 'pending')
                    return false;
                  if (_selectedFilter == 'All' && status == 'cancelled')
                    return false;

                  if (data['checkInDate'] != null) {
                    final checkIn = (data['checkInDate'] as Timestamp).toDate();
                    if (_selectedFilter == 'Today' &&
                        !checkIn.isAtSameMomentAs(todayStart)) return false;
                    if (_selectedFilter == 'Upcoming' &&
                        checkIn.isBefore(todayStart)) return false;
                    if (_selectedFilter == 'Past' &&
                        checkIn.isAfter(todayStart)) return false;
                  }
                  return true;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return Center(
                      child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(isFoodTab ? Icons.restaurant_menu : Icons.event_busy,
                          size: 60, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      Text(
                          isFoodTab
                              ? "No food orders found"
                              : "No bookings found",
                          style: GoogleFonts.poppins(
                              color: Colors.grey, fontSize: 16)),
                    ],
                  ));
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final doc = filteredDocs[index];
                    final data = doc.data() as Map<String, dynamic>;

                    // --- FIX: RENDER FOOD ORDERS UI ---
                    if (isFoodTab) {
                      return _buildFoodOrderCard(doc.id, data, theme, isDark);
                    }
                    return _buildBookingCard(doc.id, data, theme, isDark);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- MODERN BOOKING CARD ---
  Widget _buildBookingCard(
      String id, Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final status = data['status'] ?? 'pending';
    final paymentStatus = data['paymentStatus'] ?? 'unpaid';
    final color = _getStatusColor(status);

    final name = _getName(data);
    final initials = name.isNotEmpty
        ? name.substring(0, name.length > 1 ? 2 : 1).toUpperCase()
        : '?';

    return GestureDetector(
      onTap: () =>
          _showBookingDetailModal(id, data, theme, isDark, color, name),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: isDark ? Colors.white10 : Colors.transparent),
            boxShadow: [
              if (!isDark)
                BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 8))
            ]),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                CircleAvatar(
                  radius: 24,
                  backgroundColor: color.withOpacity(0.15),
                  child: Text(initials,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: color,
                          fontSize: 16)),
                ),
                const SizedBox(width: 16),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.bodyLarge?.color)),
                      const SizedBox(height: 4),
                      Text("${_getRoom(data)} • ${_getGuests(data)} Guests",
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 12, color: Colors.grey[500]),
                          const SizedBox(width: 4),
                          Text(
                              data['checkInDate'] != null
                                  ? DateFormat('MMM dd').format(
                                      (data['checkInDate'] as Timestamp)
                                          .toDate())
                                  : '-',
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 8),
                          Icon(Icons.arrow_forward,
                              size: 12, color: Colors.grey[400]),
                          const SizedBox(width: 8),
                          Text(
                              data['checkOutDate'] != null
                                  ? DateFormat('MMM dd').format(
                                      (data['checkOutDate'] as Timestamp)
                                          .toDate())
                                  : '-',
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w600)),
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Status Pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: color),
                      const SizedBox(width: 6),
                      Text(status.toUpperCase(),
                          style: GoogleFonts.poppins(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                // Price & Payment
                Row(
                  children: [
                    Icon(
                        paymentStatus == 'paid'
                            ? Icons.verified
                            : Icons.warning_amber,
                        size: 16,
                        color: paymentStatus == 'paid'
                            ? Colors.green
                            : Colors.red),
                    const SizedBox(width: 8),
                    Text("\$${_getAmount(data)}",
                        style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color)),
                  ],
                )
              ],
            )
          ],
        ),
      ),
    );
  }

  // --- PREMIUM FULL SCREEN MODAL ---
  void _showBookingDetailModal(String id, Map<String, dynamic> data,
      ThemeData theme, bool isDark, Color statusColor, String name) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.92,
        decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(30))),
        child: Column(
          children: [
            // Drag Handle
            const SizedBox(height: 12),
            Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Booking #${id.substring(0, 6).toUpperCase()}",
                            style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey,
                                fontWeight: FontWeight.bold)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(12)),
                          child: Text(
                              (data['status'] ?? 'pending').toUpperCase(),
                              style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Guest Info Card
                    _buildModalSection(
                        theme, isDark, "Guest Details", Icons.person_outline, [
                      _detailRow("Full Name", name, theme),
                      _detailRow("Phone", _getPhone(data), theme),
                      _detailRow("Guests", _getGuests(data), theme),
                    ]),

                    // Room Info Card
                    _buildModalSection(
                        theme, isDark, "Reservation", Icons.king_bed_outlined, [
                      _detailRow("Room Type", _getRoom(data), theme),
                      _detailRow(
                          "Check-in",
                          data['checkInDate'] != null
                              ? DateFormat('EEEE, MMM dd, yyyy').format(
                                  (data['checkInDate'] as Timestamp).toDate())
                              : 'N/A',
                          theme),
                      _detailRow(
                          "Check-out",
                          data['checkOutDate'] != null
                              ? DateFormat('EEEE, MMM dd, yyyy').format(
                                  (data['checkOutDate'] as Timestamp).toDate())
                              : 'N/A',
                          theme),
                      if (data['specialRequests'] != null &&
                          data['specialRequests'].toString().isNotEmpty)
                        _detailRow("Notes", data['specialRequests'], theme,
                            isNote: true),
                    ]),

                    // Payment Info Card
                    _buildModalSection(theme, isDark, "Financials",
                        Icons.receipt_long_outlined, [
                      _detailRow("Total Price", "\$${_getAmount(data)}", theme,
                          highlightValue: true),
                      _detailRow(
                          "Payment Status",
                          (data['paymentStatus'] ?? 'unpaid').toUpperCase(),
                          theme,
                          valueColor: data['paymentStatus'] == 'paid'
                              ? Colors.green
                              : Colors.red),
                    ]),

                    const SizedBox(height: 24),

                    // --- NEW: PHYSICAL ROOM ASSIGNMENT ---
                    if ((data['status'] == 'confirmed' || data['status'] == 'checked-in') && data['roomId'] != null)
                      Container(
                        padding: const EdgeInsets.all(24),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1565C0).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFF1565C0).withOpacity(0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Room Assignment", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: theme.textTheme.bodyLarge?.color)),
                            const SizedBox(height: 12),
                            StreamBuilder<QuerySnapshot>(
                              stream: FirebaseFirestore.instance
                                  .collection('hotels')
                                  .doc(widget.hotelId)
                                  .collection('physicalRooms')
                                  .where('roomTypeId', isEqualTo: data['roomId']) 
                                  .snapshots(),
                              builder: (context, prSnap) {
                                if (prSnap.connectionState == ConnectionState.waiting) return const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()));
                                final rooms = prSnap.data?.docs ?? [];
                                
                                return DropdownButtonFormField<String>(
                                  value: data['physicalRoomId'],
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: theme.cardColor,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  hint: Text("Assign a physical room", style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey)),
                                  items: rooms.map((r) {
                                    final rData = r.data() as Map<String, dynamic>;
                                    return DropdownMenuItem<String>(
                                      value: r.id,
                                      child: Text("Room ${rData['roomNumber']} - ${rData['housekeepingStatus']}", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      FirebaseFirestore.instance.collection('bookings').doc(id).update({'physicalRoomId': val});
                                    }
                                  },
                                );
                              }
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),

            // --- FIXED BOTTOM ACTION BAR ---
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(30)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 20,
                        offset: const Offset(0, -5))
                  ]),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (data['paymentStatus'] != 'paid')
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: const BorderSide(color: Colors.green),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16))),
                          onPressed: () => _markAsPaid(id),
                          icon: const Icon(Icons.check_circle_outline,
                              color: Colors.green),
                          label: Text("MARK AS PAID",
                              style: GoogleFonts.poppins(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1)),
                        ),
                      ),
                    if (data['paymentStatus'] != 'paid')
                      const SizedBox(height: 12),
                    Row(
                        children: _buildDynamicActionButtons(
                            id, data['status'] ?? 'pending', data['physicalRoomId'])),
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildModalSection(ThemeData theme, bool isDark, String title,
      IconData icon, List<Widget> rows) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: isDark ? Colors.grey[900] : Colors.grey[50],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isDark ? Colors.white10 : Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.blueAccent, size: 20),
              const SizedBox(width: 10),
              Text(title,
                  style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.bodyLarge?.color)),
            ],
          ),
          const SizedBox(height: 16),
          ...rows
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, ThemeData theme,
      {Color? valueColor, bool highlightValue = false, bool isNote = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 110,
              child: Text(label,
                  style: GoogleFonts.poppins(
                      color: Colors.grey,
                      fontSize: 13,
                      fontWeight: FontWeight.w500))),
          Expanded(
              child: Text(value,
                  style: GoogleFonts.poppins(
                      color: valueColor ??
                          (highlightValue
                              ? Colors.blueAccent
                              : theme.textTheme.bodyLarge?.color),
                      fontWeight: highlightValue
                          ? FontWeight.bold
                          : (isNote ? FontWeight.normal : FontWeight.w600),
                      fontSize: highlightValue ? 18 : 14,
                      fontStyle:
                          isNote ? FontStyle.italic : FontStyle.normal))),
        ],
      ),
    );
  } 

  List<Widget> _buildDynamicActionButtons(String id, String status, String? physicalRoomId) {
    if (status == 'pending') {
      return [
        Expanded(
            child: _actionBtn("DECLINE", const Color(0xFFEF4444),
                () => _updateBookingStatus(id, 'cancelled'))),
        const SizedBox(width: 12),
        Expanded(
            child: _actionBtn("ACCEPT", const Color(0xFF10B981),
                () => _updateBookingStatus(id, 'confirmed'))),
      ];
    } else if (status == 'confirmed') {
      return [
        Expanded(
            child: _actionBtn("CHECK-IN GUEST", const Color(0xFF3B82F6),
                () => _updateBookingStatus(id, 'checked-in'))),
      ];
    } else if (status == 'checked-in') {
      return [
        Expanded(
            child: _actionBtn("CHECK-OUT (COMPLETE)", const Color(0xFF64748B),
                () => _updateBookingStatus(id, 'completed', physicalRoomId: physicalRoomId))),
      ];
    }
    // Completed or Cancelled -> No status actions
    return [
      Expanded(
          child: Text("No further actions available for this status.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.grey)))
    ];
  }

  Widget _actionBtn(String label, Color color, VoidCallback onTap) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      onPressed: onTap,
      child: Text(label,
          style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1)),
    );
  }

  // --- FIX: MISSING ADMIN UI FOR FOOD ORDERS ---
  Widget _buildFoodOrderCard(
      String id, Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final status = data['status'] ?? 'pending';
    final itemName = data['itemName'] ?? 'Unknown Item';
    final qty = data['quantity'] ?? 1;
    final price = data['totalPrice'] ?? data['price'] ?? 0.0;
    final room = data['roomNumber'] ?? data['roomName'] ?? 'Unknown Room';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: isDark ? Colors.white10 : Colors.transparent),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 15,
                  offset: const Offset(0, 8))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Room $room",
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold, color: Colors.blueAccent)),
              Text("\$${price.toString()}",
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 8),
          Text("${qty}x $itemName", style: GoogleFonts.poppins(fontSize: 16)),
          if (data['notes'] != null && data['notes'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text("Notes: ${data['notes']}",
                  style: GoogleFonts.poppins(
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                      fontSize: 12)),
            ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: status == 'completed'
                        ? null
                        : () {
                            FirebaseFirestore.instance
                                .collection('hotels')
                                .doc(widget.hotelId)
                                .collection('food_orders')
                                .doc(id)
                                .update({'status': 'completed'});
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text("Order Marked Completed!"),
                                    backgroundColor: Colors.green));
                          },
                    child: Text(status == 'completed'
                        ? "DELIVERED"
                        : "MARK DELIVERED")))
          ])
        ],
      ),
    );
  }
}

// ============================================================================
// 5. EXISTING BOOKING MANAGER MODAL
// ============================================================================
class ExistingBookingManager extends StatelessWidget {
  final QueryDocumentSnapshot bookingDoc;
  final String roomTypeId;
  final String hotelId;

  const ExistingBookingManager(
      {super.key,
      required this.bookingDoc,
      required this.roomTypeId,
      required this.hotelId});

  Future<void> _updateStatus(BuildContext context, String newStatus, {bool markDirty = false}) async {
    try {
      if (newStatus == 'cancelled') {
        // Run atomic cancellation to refund inventory via the Booking Service
        final result = await BookingService.cancelBooking(bookingId: bookingDoc.id);
        if (result.isSuccess && context.mounted) {
           ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message), backgroundColor: Colors.green));
           Navigator.pop(context);
        }
        return;
      }

      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingDoc.id)
          .update({'status': newStatus});

      // Update physical room status to dirty if physical room is assigned
      final data = bookingDoc.data() as Map<String, dynamic>;
      final physicalRoomId = data['physicalRoomId'];

      if (markDirty && physicalRoomId != null) {
        await FirebaseFirestore.instance
            .collection('hotels')
            .doc(hotelId)
            .collection('physicalRooms')
            .doc(physicalRoomId)
            .update({'housekeepingStatus': 'dirty'});
      }

      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = bookingDoc.data() as Map<String, dynamic>;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final checkIn = data['checkInDate'] != null
        ? DateFormat('MMM dd, yyyy').format((data['checkInDate'] as Timestamp).toDate())
        : 'N/A';
    final checkOut = data['checkOutDate'] != null
        ? DateFormat('MMM dd, yyyy').format((data['checkOutDate'] as Timestamp).toDate())
        : 'N/A';
    final status = data['status'] ?? 'pending';

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 60, height: 6, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            ),
            const SizedBox(height: 32),
            Text("Manage Guest Booking", style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 24),
            
            // Profile Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))]
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFF1565C0).withOpacity(0.15), shape: BoxShape.circle),
                    child: const Icon(Icons.person_rounded, color: Color(0xFF1565C0), size: 32)
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['guestName'] ?? 'Guest', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                        const SizedBox(height: 4),
                        Text(data['guestPhone'] ?? 'No Phone', style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  Text("\$${data['totalAmount'] ?? '0'}", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: Colors.green, fontSize: 26)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Info Section
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
              ),
              child: Column(
                children: [
                  _infoRow("Check-In", checkIn, Icons.login_rounded, Colors.green, theme),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: isDark ? Colors.white10 : Colors.grey[200]),
                  ),
                  _infoRow("Check-Out", checkOut, Icons.logout_rounded, Colors.red, theme),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: isDark ? Colors.white10 : Colors.grey[200]),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: Colors.grey[400], size: 24),
                          const SizedBox(width: 12),
                          Text("Status", style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600, fontSize: 16)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: (status == 'confirmed' || status == 'checked-in' ? Colors.blue : Colors.amber).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12)
                        ),
                        child: Text(status.toUpperCase(),
                            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: status == 'confirmed' || status == 'checked-in' ? Colors.blue : Colors.amber)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // --- NEW: PHYSICAL ROOM ASSIGNMENT ---
            if (status == 'confirmed' || status == 'checked-in')
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1565C0).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF1565C0).withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Room Assignment", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: theme.textTheme.bodyLarge?.color)),
                    const SizedBox(height: 12),
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('hotels')
                          .doc(hotelId)
                          .collection('physicalRooms')
                          .where('roomTypeId', isEqualTo: roomTypeId) 
                          .snapshots(),
                      builder: (context, prSnap) {
                        if (prSnap.connectionState == ConnectionState.waiting) return const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()));
                        final rooms = prSnap.data?.docs ?? [];
                        
                        return DropdownButtonFormField<String>(
                          value: data['physicalRoomId'],
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: theme.cardColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          hint: Text("Assign a physical room", style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey)),
                          items: rooms.map((r) {
                            final rData = r.data() as Map<String, dynamic>;
                            return DropdownMenuItem<String>(
                              value: r.id,
                              child: Text("Room ${rData['roomNumber']} - ${rData['housekeepingStatus']}", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              FirebaseFirestore.instance.collection('bookings').doc(bookingDoc.id).update({'physicalRoomId': val});
                            }
                          },
                        );
                      }
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 32),

            // Actions
            if (status == 'pending' || status == 'confirmed')
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                  onPressed: () => _updateStatus(context, 'checked-in'),
                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white),
                  label: Text("MARK AS CHECKED-IN", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            if (status == 'checked-in')
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                  onPressed: () => _updateStatus(context, 'completed', markDirty: true),
                  icon: const Icon(Icons.done_all_rounded, color: Colors.white),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text("CHECK-OUT GUEST & MARK ROOM DIRTY", style: GoogleFonts.poppins(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold))
                  ),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red.withOpacity(0.5), width: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                onPressed: () => _updateStatus(context, 'cancelled'),
                icon: const Icon(Icons.cancel_outlined),
                label: Text("CANCEL BOOKING", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, IconData icon, Color iconColor, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(width: 12),
            Text(label, style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600, fontSize: 16)),
          ],
        ),
        Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color, fontSize: 18)),
      ],
    );
  }
}
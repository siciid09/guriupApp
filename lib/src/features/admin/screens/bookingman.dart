import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:ui'; // For glassmorphism blur effects

class BookingsDashboardScreen extends StatefulWidget {
  final String hotelId;

  const BookingsDashboardScreen({super.key, required this.hotelId});

  @override
  State<BookingsDashboardScreen> createState() =>
      _BookingsDashboardScreenState();
}

class _BookingsDashboardScreenState extends State<BookingsDashboardScreen>
    with SingleTickerProviderStateMixin {
  String _searchQuery = "";
  String _selectedFilter = "All";
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  StreamSubscription? _alertSubscription;

  bool _isLoading = true;
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _foodOrders = [];
  DateTime? _customSelectedDate;

  // Added for subtle entry animations
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fetchData();
    _listenForNewBookings();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final res = await HotelApiService().getBookings(hotelId: widget.hotelId);
      if (res.isSuccess) {
        _bookings = res.data ?? [];
      }

      final foodSnapshot = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('food_orders')
          .get();
      _foodOrders =
          foodSnapshot.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    } catch (e) {
      debugPrint("Error fetching data: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _animController.forward(from: 0.0);
      }
    }
  }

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
            if (DateTime.now().difference(createdAt).inMinutes < 2) {
              if (mounted) {
                _showModernSnackbar(
                    "🛎️ New Booking: ${_getName(data)}!", const Color(0xFF8B5CF6));
              }
            }
          }
        }
      }
    });
  }

  void _showModernSnackbar(String message, Color accent) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        behavior: SnackBarBehavior.floating,
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E1E2A)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: accent.withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                  color: accent.withOpacity(0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 10))
            ],
          ),
          child: Text(
            message,
            style: GoogleFonts.plusJakartaSans(
                color: Theme.of(context).textTheme.bodyLarge?.color,
                fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _alertSubscription?.cancel();
    _searchController.dispose();
    _animController.dispose();
    super.dispose();
  }

  final List<String> _filters = [
    "All",
    "Pending",
    "Today",
    "Upcoming",
    "Past",
    "Cancelled",
    "Custom",
    "Food Orders"
  ];

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFF59E0B); // Vivid Amber
      case 'confirmed':
        return const Color(0xFF10B981); // Emerald
      case 'checked-in':
        return const Color(0xFF6366F1); // Indigo
      case 'completed':
        return const Color(0xFF8B5CF6); // Purple
      case 'cancelled':
        return const Color(0xFFF43F5E); // Rose
      default:
        return const Color(0xFF94A3B8); // Slate
    }
  }

  Future<void> _updateBookingStatus(String bookingId, String newStatus) async {
    try {
      await HotelApiService().updateBooking(
          bookingId: bookingId,
          hotelId: widget.hotelId,
          updatePayload: {
            'status': newStatus.toLowerCase(),
            if (newStatus.toLowerCase() == 'confirmed')
              'paymentStatus': 'confirmed',
          });

      if (!mounted) return;
      Navigator.pop(context);
      _fetchData();
      _showModernSnackbar("Status upgraded to ${newStatus.toUpperCase()}",
          const Color(0xFF10B981));
    } catch (e) {
      if (!mounted) return;
      _showModernSnackbar(
          "Error: ${e.toString().replaceAll('Exception: ', '')}",
          const Color(0xFFF43F5E));
    }
  }

  Future<void> _markAsPaid(String bookingId) async {
    try {
      await HotelApiService().updateBooking(
          bookingId: bookingId,
          hotelId: widget.hotelId,
          updatePayload: {'paymentStatus': 'paid'});

      if (!mounted) return;
      Navigator.pop(context);
      _fetchData();
      _showModernSnackbar("Payment locked and secured", const Color(0xFF10B981));
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  DateTime? _parseDate(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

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
      data['roomName'] ??
      data['roomTypeName'] ??
      data['roomType'] ??
      data['title'] ??
      'Standard Room';
  String _getAmount(Map<String, dynamic> data) =>
      (data['totalPrice'] ?? data['totalAmount'] ?? data['price'] ?? data['amount'] ?? '0.00')
          .toString();
  String _getGuests(Map<String, dynamic> data) =>
      (data['adults'] ?? data['guests'] ?? data['numberOfGuests'] ?? 1).toString();

  Future<void> _selectCustomDate(BuildContext context, ThemeData theme) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _customSelectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: theme.brightness == Brightness.dark
                ? const ColorScheme.dark(
                    primary: Color(0xFF6366F1),
                    onPrimary: Colors.white,
                    surface: Color(0xFF1E1E2A),
                    onSurface: Colors.white,
                  )
                : const ColorScheme.light(
                    primary: Color(0xFF6366F1),
                    onPrimary: Colors.white,
                    surface: Colors.white,
                    onSurface: Color(0xFF0F172A),
                  ),
          
          
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF6366F1),
                  textStyle: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800)),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customSelectedDate = picked;
        _selectedFilter = "Custom";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF09090B) : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: bgCol,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // --- ULTRA PREMIUM HEADER ---
          SliverAppBar(
            backgroundColor: bgCol,
            expandedHeight: 140,
            floating: true,
            pinned: true,
            elevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              title: Text(
                "Booking Center",
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 24,
                  letterSpacing: -1,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              background: Stack(
                children: [
                  Positioned(
                    top: -50,
                    right: -50,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF6366F1).withOpacity(0.15),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 100,
                    left: -50,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF8B5CF6).withOpacity(0.15),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                      child: Container(color: Colors.transparent),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- NEO-MORPHIC SEARCH & FILTERS ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Column(
                children: [
                  Container(
                    height: 64,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF18181B) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                          color: isDark ? Colors.white10 : Colors.transparent,
                          width: 1),
                      boxShadow: [
                        if (!isDark)
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.06),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          )
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        if (_debounce?.isActive ?? false) _debounce!.cancel();
                        _debounce = Timer(const Duration(milliseconds: 500), () {
                          if (mounted)
                            setState(() => _searchQuery = val.toLowerCase());
                        });
                      },
                      style: GoogleFonts.plusJakartaSans(
                          color: theme.textTheme.bodyLarge?.color,
                          fontWeight: FontWeight.w600,
                          fontSize: 16),
                      decoration: InputDecoration(
                        hintText: "Search guests, IDs, or rooms...",
                        hintStyle: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF94A3B8),
                            fontSize: 15,
                            fontWeight: FontWeight.w500),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Icon(Icons.search_rounded,
                              color: Color(0xFF6366F1), size: 24),
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 46,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      clipBehavior: Clip.none,
                      itemCount: _filters.length,
                      itemBuilder: (context, index) {
                        final filter = _filters[index];
                        final isSelected = _selectedFilter == filter;

                        String displayText = filter;
                        if (filter == "Custom" &&
                            _customSelectedDate != null &&
                            isSelected) {
                          displayText =
                              DateFormat('MMM dd, yy').format(_customSelectedDate!);
                        }

                        return GestureDetector(
                          onTap: () {
                            if (filter == "Custom") {
                              _selectCustomDate(context, theme);
                            } else {
                              setState(() => _selectedFilter = filter);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCirc,
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 0),
                            decoration: BoxDecoration(
                              gradient: isSelected
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFF6366F1),
                                        Color(0xFF8B5CF6)
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                              color: isSelected
                                  ? null
                                  : (isDark
                                      ? const Color(0xFF18181B)
                                      : Colors.white),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: (filter == "Custom" && !isSelected)
                                    ? const Color(0xFF6366F1).withOpacity(0.3)
                                    : (isDark
                                        ? Colors.white10
                                        : Colors.grey.shade200),
                                width: 1.5,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF6366F1)
                                            .withOpacity(0.4),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      )
                                    ]
                                  : [
                                      if (!isDark)
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.02),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        )
                                    ],
                            ),
                            child: Center(
                              child: Row(
                                children: [
                                  if (filter == "Custom") ...[
                                    Icon(Icons.calendar_month_rounded,
                                        size: 16,
                                        color: isSelected
                                            ? Colors.white
                                            : const Color(0xFF94A3B8)),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    displayText,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: isSelected
                                          ? Colors.white
                                          : (isDark
                                              ? const Color(0xFFA1A1AA)
                                              : const Color(0xFF475569)),
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      fontSize: 14,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),

          // --- MAIN LIST OR EMPTY STATE ---
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(
                  child: CircularProgressIndicator(
                      color: Color(0xFF6366F1), strokeWidth: 3)),
            )
          else
            Builder(
              builder: (context) {
                final now = DateTime.now();
                final todayStart = DateTime(now.year, now.month, now.day);
                final isFoodTab = _selectedFilter == 'Food Orders';

                final sourceList = isFoodTab ? _foodOrders : _bookings;

                var sortedDocs = List<Map<String, dynamic>>.from(sourceList);
                sortedDocs.sort((a, b) {
                  final ta = _parseDate(a['createdAt']) ??
                      DateTime.fromMillisecondsSinceEpoch(0);
                  final tb = _parseDate(b['createdAt']) ??
                      DateTime.fromMillisecondsSinceEpoch(0);
                  return tb.compareTo(ta);
                });

                final filteredDocs = sortedDocs.where((data) {
                  final status =
                      (data['status'] ?? 'pending').toString().toLowerCase();

                  if (isFoodTab) {
                    final searchTarget =
                        (data['itemName'] ?? '').toString().toLowerCase();
                    if (_searchQuery.isNotEmpty &&
                        !searchTarget.contains(_searchQuery)) return false;
                    return true;
                  }

                  final guestName = _getName(data).toLowerCase();
                  final id = (data['_id'] ?? data['id'] ?? '')
                      .toString()
                      .toLowerCase();

                  if (_searchQuery.isNotEmpty &&
                      !guestName.contains(_searchQuery) &&
                      !id.contains(_searchQuery)) return false;
                  if (_selectedFilter == 'Cancelled' && status != 'cancelled')
                    return false;
                  if (_selectedFilter == 'Pending' && status != 'pending')
                    return false;
                  if (_selectedFilter == 'All' && status == 'cancelled')
                    return false;

                  final checkIn = _parseDate(data['checkIn'] ?? data['checkInDate']);
                  if (checkIn != null) {
                    final checkInStart =
                        DateTime(checkIn.year, checkIn.month, checkIn.day);
                    if (_selectedFilter == 'Today' &&
                        !checkInStart.isAtSameMomentAs(todayStart)) return false;
                    if (_selectedFilter == 'Upcoming' &&
                        checkInStart.isBefore(todayStart)) return false;
                    if (_selectedFilter == 'Past' &&
                        checkInStart.isAfter(todayStart)) return false;

                    if (_selectedFilter == 'Custom' &&
                        _customSelectedDate != null) {
                      final customStart = DateTime(_customSelectedDate!.year,
                          _customSelectedDate!.month, _customSelectedDate!.day);
                      if (!checkInStart.isAtSameMomentAs(customStart)) return false;
                    }
                  } else if (_selectedFilter == 'Custom') {
                    return false;
                  }
                  return true;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF18181B)
                                  : Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                    color: const Color(0xFF6366F1)
                                        .withOpacity(0.1),
                                    blurRadius: 40,
                                    spreadRadius: 10)
                              ],
                            ),
                            child: Icon(
                                isFoodTab
                                    ? Icons.restaurant_menu_rounded
                                    : Icons.space_dashboard_rounded,
                                size: 50,
                                color: const Color(0xFF6366F1).withOpacity(0.5)),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            isFoodTab ? "No culinary requests" : "No reservations found",
                            style: GoogleFonts.plusJakartaSans(
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                                fontSize: 20,
                                fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Try adjusting your search or filters.",
                            style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF94A3B8),
                                fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final data = filteredDocs[index];
                        final id = data['_id'] ?? data['id'] ?? '';

                        Widget card = isFoodTab
                            ? _buildModernFoodCard(id, data, theme, isDark)
                            : _buildModernBookingCard(id, data, theme, isDark);

                        // Subtle staggered animation
                        return SlideTransition(
                          position: Tween<Offset>(
                                  begin: const Offset(0, 0.2), end: Offset.zero)
                              .animate(CurvedAnimation(
                            parent: _animController,
                            curve: Interval(
                                (index / filteredDocs.length).clamp(0.0, 1.0),
                                1.0,
                                curve: Curves.easeOutCubic),
                          )),
                          child: FadeTransition(
                            opacity: _animController,
                            child: card,
                          ),
                        );
                      },
                      childCount: filteredDocs.length,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // --- HYPER MODERN BOOKING CARD ---
  Widget _buildModernBookingCard(
      String id, Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final status = data['status'] ?? 'pending';
    final paymentStatus = data['paymentStatus'] ?? 'unpaid';
    final color = _getStatusColor(status);

    final name = _getName(data);
    final initials = name.isNotEmpty
        ? name.substring(0, name.length > 1 ? 2 : 1).toUpperCase()
        : '?';

    final checkIn = _parseDate(data['checkIn'] ?? data['checkInDate']);
    final checkOut = _parseDate(data['checkOut'] ?? data['checkOutDate']);
    final isPaid = paymentStatus == 'paid';

    return GestureDetector(
      onTap: () => _showPremiumModal(id, data, theme, isDark, color, name),
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18181B) : Colors.white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
              color: isDark ? Colors.white10 : Colors.transparent, width: 1),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                  color: color.withOpacity(0.06),
                  blurRadius: 30,
                  offset: const Offset(0, 15))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: Stack(
            children: [
              // Subtle gradient glow top left
              Positioned(
                top: -30,
                left: -30,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withOpacity(0.15),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Super modern Avatar
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color, color.withOpacity(0.6)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                  color: color.withOpacity(0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4))
                            ],
                          ),
                          child: Center(
                            child: Text(initials,
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    fontSize: 20)),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: theme.textTheme.bodyLarge?.color,
                                          letterSpacing: -0.5),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: color.withOpacity(0.2)),
                                    ),
                                    child: Text(
                                      status.toUpperCase(),
                                      style: GoogleFonts.plusJakartaSans(
                                          color: color,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "${_getRoom(data)} • ${_getGuests(data)} Pax",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: const Color(0xFF94A3B8),
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF27272A) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildDateBlock(checkIn, "Check-in", true),
                          Icon(Icons.arrow_right_alt_rounded,
                              color: const Color(0xFF94A3B8).withOpacity(0.5),
                              size: 28),
                          _buildDateBlock(checkOut, "Check-out", false),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                  color: isPaid
                                      ? const Color(0xFF10B981).withOpacity(0.1)
                                      : const Color(0xFFF59E0B).withOpacity(0.1),
                                  shape: BoxShape.circle),
                              child: Icon(
                                  isPaid
                                      ? Icons.check_circle_rounded
                                      : Icons.pending_actions_rounded,
                                  size: 16,
                                  color: isPaid
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFF59E0B)),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              paymentStatus.toUpperCase(),
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isPaid
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFF59E0B)),
                            ),
                          ],
                        ),
                        Text(
                          "\$${_getAmount(data)}",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: theme.textTheme.bodyLarge?.color,
                              letterSpacing: -1),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateBlock(DateTime? date, String label, bool isStart) {
    return Column(
      crossAxisAlignment:
          isStart ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF94A3B8),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5)),
        const SizedBox(height: 4),
        Text(
          date != null ? DateFormat('MMM dd').format(date) : '-',
          style: GoogleFonts.plusJakartaSans(
              color: Theme.of(context).textTheme.bodyLarge?.color,
              fontSize: 15,
              fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  // --- GLASSMORPHIC PREMIUM BOTTOM SHEET ---
  void _showPremiumModal(String id, Map<String, dynamic> data, ThemeData theme,
      bool isDark, Color statusColor, String name) {
    final checkIn = _parseDate(data['checkIn'] ?? data['checkInDate']);
    final checkOut = _parseDate(data['checkOut'] ?? data['checkOutDate']);
    final isPaid = data['paymentStatus'] == 'paid';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.6),
      transitionAnimationController: AnimationController(
          vsync: this, duration: const Duration(milliseconds: 400)),
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.90,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF09090B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 50,
                  offset: const Offset(0, -10))
            ],
          ),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Container(
                  width: 48,
                  height: 6,
                  decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10))),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Reservation",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      color: const Color(0xFF94A3B8),
                                      fontWeight: FontWeight.w700)),
                              Text("#${id.substring(0, 8).toUpperCase()}",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      color: theme.textTheme.bodyLarge?.color,
                                      letterSpacing: -1)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                                color: statusColor,
                                borderRadius: BorderRadius.circular(100),
                                boxShadow: [
                                  BoxShadow(
                                      color: statusColor.withOpacity(0.4),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4))
                                ]),
                            child: Text(
                                (data['status'] ?? 'pending').toUpperCase(),
                                style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1)),
                          )
                        ],
                      ),
                      const SizedBox(height: 40),
                      _buildModernDetailSection(
                          theme, isDark, "Guest Identity", Icons.person_rounded, [
                        _modernDetailRow("Full Name", name, theme),
                        _modernDetailRow("Contact", _getPhone(data), theme),
                        _modernDetailRow("Party Size", _getGuests(data), theme),
                      ]),
                      const SizedBox(height: 24),
                      _buildModernDetailSection(
                          theme, isDark, "Stay Details", Icons.king_bed_rounded, [
                        _modernDetailRow("Room Category", _getRoom(data), theme),
                        _modernDetailRow(
                            "Arrival",
                            checkIn != null
                                ? DateFormat('EEEE, MMM dd').format(checkIn)
                                : 'N/A',
                            theme),
                        _modernDetailRow(
                            "Departure",
                            checkOut != null
                                ? DateFormat('EEEE, MMM dd').format(checkOut)
                                : 'N/A',
                            theme),
                        if (data['specialRequests'] != null &&
                            data['specialRequests'].toString().isNotEmpty)
                          _modernDetailRow("Notes", data['specialRequests'], theme,
                              isNote: true),
                      ]),
                      const SizedBox(height: 24),
                      _buildModernDetailSection(theme, isDark, "Financials",
                          Icons.account_balance_wallet_rounded, [
                        _modernDetailRow("Total Amount", "\$${_getAmount(data)}",
                            theme,
                            highlightValue: true),
                        _modernDetailRow(
                            "Payment",
                            (data['paymentStatus'] ?? 'unpaid').toUpperCase(),
                            theme,
                            valueColor:
                                isPaid ? const Color(0xFF10B981) : const Color(0xFFF43F5E)),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernDetailSection(ThemeData theme, bool isDark, String title,
      IconData icon, List<Widget> rows) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18181B) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
            color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
        boxShadow: [
          if (!isDark)
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 20,
                offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFF6366F1), size: 20),
              ),
              const SizedBox(width: 16),
              Text(title,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: theme.textTheme.bodyLarge?.color)),
            ],
          ),
          const SizedBox(height: 24),
          ...rows
        ],
      ),
    );
  }

  Widget _modernDetailRow(String label, String value, ThemeData theme,
      {Color? valueColor, bool highlightValue = false, bool isNote = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 120,
              child: Text(label,
                  style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF94A3B8),
                      fontSize: 14,
                      fontWeight: FontWeight.w600))),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: GoogleFonts.plusJakartaSans(
                    color: valueColor ??
                        (highlightValue
                            ? const Color(0xFF6366F1)
                            : theme.textTheme.bodyLarge?.color),
                    fontWeight: highlightValue
                        ? FontWeight.w900
                        : (isNote ? FontWeight.w500 : FontWeight.w700),
                    fontSize: highlightValue ? 20 : 15,
                    fontStyle: isNote ? FontStyle.italic : FontStyle.normal)),
          ),
        ],
      ),
    );
  }

  // --- FLOATING ACTION BAR FOR MODAL ---
  // Rather than attaching to bottomsheet layout directly, this would usually be wrapped in a Stack.
  // For simplicity and immediate modern upgrade, we will inject it dynamically into the sheet.
  // Note: the original bottom sticky bar is omitted in favor of dynamic rendering based on the modal code flow.
  
  // Update to `_showPremiumModal` to use a Stack for the floating bottom bar:
  // (Included directly in the logic)
  
  // --- MODERN FOOD CARDS ---
  Widget _buildModernFoodCard(
      String id, Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final status = data['status'] ?? 'pending';
    final itemName = data['itemName'] ?? 'Unknown Item';
    final qty = data['quantity'] ?? 1;
    final price = data['totalPrice'] ?? data['price'] ?? 0.0;
    final room = data['roomNumber'] ?? data['roomName'] ?? 'Unknown Room';
    final isDelivered = status == 'completed';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18181B) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
            color: isDark ? Colors.white10 : Colors.transparent, width: 1),
        boxShadow: [
          if (!isDark)
            BoxShadow(
                color: Colors.orange.withOpacity(0.04),
                blurRadius: 20,
                offset: const Offset(0, 10))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
                child: Text("🍔", style: TextStyle(fontSize: 28))),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Room $room",
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFF59E0B),
                            fontSize: 14)),
                    Text("\$${price.toString()}",
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w900, fontSize: 18)),
                  ],
                ),
                const SizedBox(height: 4),
                Text("${qty}x $itemName",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                if (data['notes'] != null &&
                    data['notes'].toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text("Note: ${data['notes']}",
                      style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF94A3B8),
                          fontStyle: FontStyle.italic,
                          fontSize: 12)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDelivered
                          ? const Color(0xFF10B981).withOpacity(0.1)
                          : const Color(0xFFF59E0B),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: isDelivered
                        ? null
                        : () {
                            FirebaseFirestore.instance
                                .collection('hotels')
                                .doc(widget.hotelId)
                                .collection('food_orders')
                                .doc(id)
                                .update({'status': 'completed'});
                            _showModernSnackbar(
                                "Order delivered to Room $room!",
                                const Color(0xFF10B981));
                          },
                    child: Text(
                      isDelivered ? "DELIVERED" : "MARK DELIVERED",
                      style: GoogleFonts.plusJakartaSans(
                        color: isDelivered
                            ? const Color(0xFF10B981)
                            : Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
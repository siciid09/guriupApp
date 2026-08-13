// lib/src/features/admin/screens/newdash/roomsman.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Update this import to match your project path ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';

// ============================================================================
// 1. MAIN ROOMS LIST SCREEN
// ============================================================================
class RoomManagementScreen extends StatefulWidget {
  final String hotelId;
  const RoomManagementScreen({super.key, required this.hotelId});

  @override
  State<RoomManagementScreen> createState() => _RoomManagementScreenState();
}

class _RoomManagementScreenState extends State<RoomManagementScreen> {
  String _searchQuery = "";
  String _selectedFilter = "All";
  final TextEditingController _searchController = TextEditingController();

  final List<String> _filters = [
    "All",
    "Available",
    "Booked",
    "Maintenance",
    "Dirty"
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text("Rooms Inventory",
            style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color)),
        iconTheme: IconThemeData(color: theme.textTheme.bodyLarge?.color),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: Colors.blue.withOpacity(0.1),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_circle_rounded, color: Colors.blue, size: 22),
              label: Text("Add Room", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.blue)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddEditRoomPage(hotelId: widget.hotelId),
                  ),
                );
              },
            ),
          )
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // --- SEARCH BAR ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                  style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color),
                  decoration: InputDecoration(
                    hintText: "Search room name or type...",
                    hintStyle: GoogleFonts.poppins(color: Colors.grey),
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.blue),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                  ),
                ),
              ),
            ),
            
            // --- MODERN FILTER CHIPS ---
            SizedBox(
              height: 55,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filters.length,
                itemBuilder: (context, index) {
                  final filter = _filters[index];
                  final isSelected = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6.0),
                    child: ChoiceChip(
                      elevation: isSelected ? 4 : 0,
                      shadowColor: Colors.blue.withOpacity(0.3),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                        child: Text(filter,
                            style: GoogleFonts.poppins(
                                color: isSelected
                                    ? Colors.white
                                    : (isDark ? Colors.grey[400] : Colors.grey[700]),
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500)),
                      ),
                      selected: isSelected,
                      selectedColor: Colors.blue,
                      backgroundColor: isDark ? Colors.grey[900] : Colors.grey[100],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: isSelected ? Colors.blue : Colors.transparent),
                      ),
                      onSelected: (bool selected) {
                        setState(() => _selectedFilter = filter);
                      },
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 10),

            // --- ROOMS LIST ---
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('hotels')
                    .doc(widget.hotelId)
                    .collection('rooms')
                    .limit(20) // PAGINATION
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: Colors.blue));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.king_bed_rounded, size: 60, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text("No rooms found.\nAdd a room to get started.",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(color: Colors.grey, fontSize: 16)),
                        ],
                      )
                    );
                  }

                  final allDocs = snapshot.data!.docs;
                  final filteredDocs = allDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final name = (data['roomTypeName'] ?? '').toString().toLowerCase();
                    final status = (data['status'] ?? 'available').toString().toLowerCase();
                    final housekeeping = (data['housekeepingStatus'] ?? 'clean').toString().toLowerCase();

                    if (_searchQuery.isNotEmpty && !name.contains(_searchQuery)) {
                      return false;
                    }
                    if (_selectedFilter != 'All') {
                      if (_selectedFilter == 'Dirty' && housekeeping != 'dirty') return false;
                      if (_selectedFilter != 'Dirty' && status != _selectedFilter.toLowerCase()) return false;
                    }
                    return true;
                  }).toList();

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 100), // Smart padding for bottom navs
                    physics: const BouncingScrollPhysics(),
                    itemCount: filteredDocs.length,
                    itemBuilder: (context, index) {
                      final doc = filteredDocs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      return _buildRoomCard(doc.id, data, theme, isDark);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomCard(
      String roomId, Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final images = List<String>.from(data['images'] ?? []);
    final status = data['status'] ?? 'available';
    final isAvailable = status.toString().toLowerCase() == 'available';
    final hkStatus = data['housekeepingStatus'] ?? 'clean';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                SingleRoomDashboard(hotelId: widget.hotelId, roomId: roomId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
          boxShadow: [
            if (!isDark)
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8))
          ],
        ),
        child: Row(
          children: [
            // Image Section
            Container(
              padding: const EdgeInsets.all(8.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: images.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: images.first,
                        width: 110,
                        height: 110,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 110,
                        height: 110,
                        color: Colors.grey[200],
                        child: const Icon(Icons.king_bed_rounded, color: Colors.grey, size: 40),
                      ),
              ),
            ),
            // Data Section
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(data['roomTypeName'] ?? 'Room',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                  color: theme.textTheme.bodyLarge?.color),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                              color: isAvailable ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            isAvailable ? "FREE" : "BOOKED",
                            style: GoogleFonts.poppins(
                                color: isAvailable ? Colors.green : Colors.red,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                        )
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.group_rounded, size: 14, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Text("${data['maxOccupancy'] ?? '2'} Guests", 
                            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                        const SizedBox(width: 12),
                        Icon(hkStatus == 'dirty' ? Icons.warning_rounded : Icons.cleaning_services_rounded, 
                            size: 14, color: hkStatus == 'dirty' ? Colors.orange : Colors.blue),
                        const SizedBox(width: 4),
                        Text(hkStatus.toString().toUpperCase(),
                            style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: hkStatus == 'dirty' ? Colors.orange : Colors.blue)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(text: "\$${data['pricePerNight'] ?? '0'}", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue)),
                              TextSpan(text: " /night", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey[400])
                        )
                      ],
                    )
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2. SINGLE ROOM DASHBOARD (Detailed View V3)
// ============================================================================
class SingleRoomDashboard extends StatefulWidget {
  final String hotelId;
  final String roomId;

  const SingleRoomDashboard(
      {super.key, required this.hotelId, required this.roomId});

  @override
  State<SingleRoomDashboard> createState() => _SingleRoomDashboardState();
}

class _SingleRoomDashboardState extends State<SingleRoomDashboard> {
  Future<void> _updateSetting(String field, dynamic value) async {
    await FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotelId)
        .collection('rooms')
        .doc(widget.roomId)
        .update({field: value});
  }

  // ✅ THE SCALPEL: Pick specific dates to block instead of hiding the room
  Future<void> _blockMaintenanceDates() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Colors.blue),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      List<Timestamp> datesToBlock = [];
      for (int i = 0; i <= picked.end.difference(picked.start).inDays; i++) {
        datesToBlock.add(Timestamp.fromDate(picked.start.add(Duration(days: i))));
      }

      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('rooms')
          .doc(widget.roomId)
          .update({'maintenanceDates': FieldValue.arrayUnion(datesToBlock)});

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Dates successfully blocked for maintenance."),
          backgroundColor: Colors.orange, behavior: SnackBarBehavior.floating));
    }
  }

  // ✅ THE SCALPEL: Clear the maintenance calendar
  Future<void> _clearMaintenanceDates() async {
    await FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotelId)
        .collection('rooms')
        .doc(widget.roomId)
        .update({'maintenanceDates': []});

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Maintenance dates cleared."),
        backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
  }

  void _openCalendarPopup(Map<String, dynamic> roomData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RoomAvailabilityDialog(
        hotelId: widget.hotelId,
        roomId: widget.roomId,
        roomData: roomData,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('hotels')
            .doc(widget.hotelId)
            .collection('rooms')
            .doc(widget.roomId)
            .snapshots(),
        builder: (context, roomSnapshot) {
          if (!roomSnapshot.hasData) return const Center(child: CircularProgressIndicator());

          final roomData = roomSnapshot.data!.data() as Map<String, dynamic>? ?? {};
          final images = List<String>.from(roomData['images'] ?? []);
          final status = roomData['status'] ?? 'Available';
          final hkStatus = roomData['housekeepingStatus'] ?? 'clean';

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                backgroundColor: theme.scaffoldBackgroundColor,
                iconTheme: const IconThemeData(color: Colors.white),
                actions: [
                  Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.edit_rounded, color: Colors.white),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AddEditRoomPage(
                                hotelId: widget.hotelId, roomId: widget.roomId),
                          ),
                        );
                      },
                    ),
                  )
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      images.isNotEmpty
                          ? PageView.builder(
                              itemCount: images.length,
                              itemBuilder: (context, i) => CachedNetworkImage(
                                imageUrl: images[i],
                                fit: BoxFit.cover,
                              ),
                            )
                          : Container(color: Colors.grey[800], child: const Icon(Icons.king_bed_rounded, size: 60, color: Colors.white54)),
                      // Elegant Modern Gradient Overlay
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.6),
                              Colors.transparent,
                              Colors.black.withOpacity(0.9)
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 24,
                        left: 24,
                        right: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                      color: status.toString().toLowerCase() == 'available' ? Colors.green : Colors.red,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [BoxShadow(color: (status.toString().toLowerCase() == 'available' ? Colors.green : Colors.red).withOpacity(0.4), blurRadius: 10)]
                                  ),
                                  child: Text(status.toUpperCase(), style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                      color: hkStatus == 'clean' ? Colors.blue : Colors.orange,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [BoxShadow(color: (hkStatus == 'clean' ? Colors.blue : Colors.orange).withOpacity(0.4), blurRadius: 10)]
                                  ),
                                  child: Text(hkStatus.toUpperCase(), style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(roomData['roomTypeName'] ?? 'Room Details',
                                style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, height: 1.2)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
              
              // CONTENT
              SliverToBoxAdapter(
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- QUICK ACTIONS ---
                        Text("Housekeeping & Maintenance", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: hkStatus == 'dirty' ? Colors.blue.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                                  foregroundColor: hkStatus == 'dirty' ? Colors.blue : Colors.orange,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: () => _updateSetting('housekeepingStatus', hkStatus == 'dirty' ? 'clean' : 'dirty'),
                                icon: Icon(hkStatus == 'dirty' ? Icons.cleaning_services_rounded : Icons.warning_rounded, size: 20),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(hkStatus == 'dirty' ? "Mark Clean" : "Mark Dirty", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // ✅ FIX: Replaced Sledgehammer Status Change with Date Picker
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.withOpacity(0.1),
                                  foregroundColor: Colors.red,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: _blockMaintenanceDates,
                                icon: const Icon(Icons.build_rounded, size: 20),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text("Block Dates", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // ✅ FIX: Added a way to clear the blocked dates
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.green,
                              side: BorderSide(color: Colors.green.withOpacity(0.5), width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: _clearMaintenanceDates,
                            icon: const Icon(Icons.check_circle_outline_rounded),
                            label: Text("Clear Blocked Maintenance Dates", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // --- STATS ---
                        Text("Performance Overview", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                        const SizedBox(height: 16),
                        FutureBuilder<QuerySnapshot>(
                          future: FirebaseFirestore.instance
                              .collection('bookings')
                              .where('roomId', isEqualTo: widget.roomId)
                              .limit(100)
                              .get(),
                          builder: (context, bookingSnap) {
                            int totalBookings = 0;
                            double revenue = 0.0;

                            if (bookingSnap.hasData) {
                              totalBookings = bookingSnap.data!.docs.length;
                              for (var doc in bookingSnap.data!.docs) {
                                final data = doc.data() as Map<String, dynamic>;
                                if (data['paymentStatus'] == 'paid' || data['status'] == 'completed') {
                                  revenue += (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
                                }
                              }
                            }

                            return Row(
                              children: [
                                Expanded(child: _statCard("Total Bookings", "$totalBookings", Icons.library_books_rounded, Colors.blue, theme, isDark)),
                                const SizedBox(width: 16),
                                Expanded(child: _statCard("Total Revenue", "\$${NumberFormat.compact().format(revenue)}", Icons.attach_money_rounded, Colors.green, theme, isDark)),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                                child: _statCard(
                              "Current Status",
                              status.toUpperCase(),
                              status.toLowerCase() == 'available' ? Icons.check_circle_rounded : Icons.do_not_disturb_rounded,
                              status.toLowerCase() == 'available' ? Colors.green : Colors.red,
                              theme,
                              isDark
                            )),
                            const SizedBox(width: 16),
                            Expanded(
                                child: _statCard(
                              "Housekeeping",
                              hkStatus.toUpperCase(),
                              hkStatus == 'clean' ? Icons.cleaning_services_rounded : Icons.warning_rounded,
                              hkStatus == 'clean' ? Colors.blue : Colors.orange,
                              theme,
                              isDark
                            )),
                          ],
                        ),
                        const SizedBox(height: 40),

                        // --- THE CALENDAR BUTTON ---
                        Container(
                          decoration: BoxDecoration(
                            boxShadow: [BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]
                          ),
                          width: double.infinity,
                          height: 65,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                            onPressed: () => _openCalendarPopup(roomData),
                            icon: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 24),
                            label: Text("Open Availability & Bookings",
                                style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 40),

                        // --- PRICING & RULES ---
                        Text("Pricing & Rules",
                            style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                              boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, 5))]
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                                title: Text("Base Price", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                                trailing: Text("\$${roomData['pricePerNight'] ?? 0} / night",
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue)),
                              ),
                              Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                                title: Text("Min Nights", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                  child: Text("${roomData['minNights'] ?? 1}",
                                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue)),
                                ),
                              ),
                              Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                              SwitchListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                                title: Text("Instant Booking", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                                subtitle: Text("Guests can book without approval", style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey)),
                                value: roomData['isInstantBook'] ?? true,
                                activeColor: Colors.blue,
                                onChanged: (val) => _updateSetting('isInstantBook', val),
                              ),
                              Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                              SwitchListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                                title: Text("Weekend Pricing", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                                subtitle: Text("Auto-increase prices on Fri/Sat", style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey)),
                                value: roomData['weekendPricingEnabled'] ?? false,
                                activeColor: Colors.purple,
                                onChanged: (val) => _updateSetting('weekendPricingEnabled', val),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
          boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, 5))]
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
          ),
          const SizedBox(height: 4),
          Text(title, style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. SMART CALENDAR POPUP MODAL (Interactive)
// ============================================================================
class RoomAvailabilityDialog extends StatefulWidget {
  final String hotelId;
  final String roomId;
  final Map<String, dynamic> roomData;

  const RoomAvailabilityDialog(
      {super.key,
      required this.hotelId,
      required this.roomId,
      required this.roomData});

  @override
  State<RoomAvailabilityDialog> createState() => _RoomAvailabilityDialogState();
}

class _RoomAvailabilityDialogState extends State<RoomAvailabilityDialog> {
  DateTime? _selectedDate;

  QueryDocumentSnapshot? _getBookingForDate(
      DateTime date, List<QueryDocumentSnapshot> bookings) {
    final checkDate = DateTime(date.year, date.month, date.day);

    for (var doc in bookings) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['checkInDate'] == null || data['checkOutDate'] == null) continue;

      final checkIn = (data['checkInDate'] as Timestamp).toDate();
      final checkOut = (data['checkOutDate'] as Timestamp).toDate();

      final start = DateTime(checkIn.year, checkIn.month, checkIn.day);
      final end = DateTime(checkOut.year, checkOut.month, checkOut.day);

      if (checkDate.isAtSameMomentAs(start) ||
          (checkDate.isAfter(start) && checkDate.isBefore(end))) {
        return doc;
      }
    }
    return null;
  }

  void _handleDateTap(DateTime date, QueryDocumentSnapshot? existingBooking) {
    if (existingBooking != null) {
      // It's booked. Open existing booking management.
      _openExistingBookingModal(existingBooking);
    } else {
      // It's free. Select it for manual booking.
      setState(() => _selectedDate = date);
    }
  }

  void _openExistingBookingModal(QueryDocumentSnapshot bookingDoc) {
    Navigator.pop(context); // Close calendar
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ExistingBookingManager(
            bookingDoc: bookingDoc,
            roomId: widget.roomId,
            hotelId: widget.hotelId),
      ),
    );
  }

  void _openManualBookingForm() {
    Navigator.pop(context); // Close calendar
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ManualBookingForm(
          hotelId: widget.hotelId,
          roomId: widget.roomId,
          roomData: widget.roomData,
          checkInDate: _selectedDate!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 24),
          Text("Availability Calendar",
              style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
          
          // Legends
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withOpacity(0.1))
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _legendItem(Colors.green, "Available"),
                  _legendItem(Colors.amber, "Partial"),
                  _legendItem(Colors.red, "Full"),
                  _legendItem(Colors.grey, "Maint."),
                ],
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('bookings')
                  .where('roomId', isEqualTo: widget.roomId)
                  .where('status', whereIn: ['pending', 'confirmed', 'checked-in']).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Colors.blue));
                }

                final bookings = snapshot.data?.docs ?? [];
                final today = DateTime.now();

                // CALENDAR OPTIMIZATION
                final Map<DateTime, QueryDocumentSnapshot> precomputedBookings = {};
                for (var doc in bookings) {
                  final data = doc.data() as Map<String, dynamic>;
                  if (data['checkInDate'] != null && data['checkOutDate'] != null) {
                    final checkIn = (data['checkInDate'] as Timestamp).toDate();
                    final checkOut = (data['checkOutDate'] as Timestamp).toDate();
                    final start = DateTime(checkIn.year, checkIn.month, checkIn.day);
                    final end = DateTime(checkOut.year, checkOut.month, checkOut.day);

                    for (var d = start; d.isBefore(end) || d.isAtSameMomentAs(end); d = d.add(const Duration(days: 1))) {
                      precomputedBookings[DateTime(d.year, d.month, d.day)] = doc;
                    }
                  }
                }

                return GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.85
                  ),
                  itemCount: 35,
                  itemBuilder: (context, index) {
                    final date = today.add(Duration(days: index));
                    final normalizedDate = DateTime(date.year, date.month, date.day);

                    // ✅ CAPACITY & MAINTENANCE LOGIC
                    final int capacity = widget.roomData['numberOfRooms'] ?? 1;
                    final Map<String, int> dailyBookings = Map<String, int>.from(widget.roomData['dailyBookings'] ?? {});
                    final List<dynamic> rawMaintenance = widget.roomData['maintenanceDates'] ?? [];
                    final List<DateTime> maintenanceDates = rawMaintenance.map((ts) => (ts as Timestamp).toDate()).toList();

                    final dateKey = "${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}";
                    final int bookedCount = dailyBookings[dateKey] ?? 0;

                    bool isUnderMaintenance = maintenanceDates.any((d) => DateTime(d.year, d.month, d.day).isAtSameMomentAs(normalizedDate));

                    Color color = Colors.green; // Default
                    if (isUnderMaintenance) {
                      color = Colors.grey; 
                    } else if (bookedCount >= capacity) {
                      color = Colors.red; 
                    } else if (bookedCount > 0) {
                      color = Colors.amber; 
                    }

                    final existingBooking = precomputedBookings[normalizedDate];
                    final isSelected = _selectedDate != null && _selectedDate!.day == date.day && _selectedDate!.month == date.month;

                    return GestureDetector(
                      onTap: () => _handleDateTap(date, existingBooking),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: isSelected ? color : color.withOpacity(0.15),
                          border: Border.all(color: color, width: isSelected ? 2 : 1),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [if(isSelected) BoxShadow(color: color.withOpacity(0.4), blurRadius: 10)]
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(DateFormat('MMM').format(date),
                                style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: isSelected ? Colors.white : color)),
                            Text(DateFormat('dd').format(date),
                                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : color)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          
          // Bottom Book Action
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: theme.cardColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(32)), boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5))
            ]),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedDate == null ? Colors.grey[400] : Colors.blue,
                      elevation: _selectedDate == null ? 0 : 5,
                      shadowColor: Colors.blue.withOpacity(0.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                  onPressed: _selectedDate == null ? null : _openManualBookingForm,
                  child: Text(
                      _selectedDate == null ? "Select a Green Date to Book" : "BOOK FOR ${DateFormat('MMM dd').format(_selectedDate!).toUpperCase()}",
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String text) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle),
          child: Icon(Icons.circle, color: color, size: 10),
        ),
        const SizedBox(width: 8),
        Text(text, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey[600])),
      ],
    );
  }
}

// ============================================================================
// 4. MANUAL BOOKING FORM WITH TRANSACTIONAL OVERLAP CHECK
// ============================================================================
class ManualBookingForm extends StatefulWidget {
  final String hotelId;
  final String roomId;
  final Map<String, dynamic> roomData;
  final DateTime checkInDate;

  const ManualBookingForm({
    super.key,
    required this.hotelId,
    required this.roomId,
    required this.roomData,
    required this.checkInDate,
  });

  @override
  State<ManualBookingForm> createState() => _ManualBookingFormState();
}

class _ManualBookingFormState extends State<ManualBookingForm> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  late TextEditingController _nightsCtrl;
  bool _isPaid = false;

  @override
  void initState() {
    super.initState();
    final minNights = widget.roomData['minNights'] ?? 1;
    _nightsCtrl = TextEditingController(text: minNights.toString());
  }

  Future<void> _submitBookingWithSafety() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final nights = int.parse(_nightsCtrl.text);
      final proposedCheckIn = DateTime(widget.checkInDate.year, widget.checkInDate.month, widget.checkInDate.day);
      final proposedCheckOut = proposedCheckIn.add(Duration(days: nights));

      final pricePerNight = (widget.roomData['pricePerNight'] as num?)?.toDouble() ?? 0.0;
      final totalAmount = pricePerNight * nights;

      final db = FirebaseFirestore.instance;
      final roomRef = db.collection('hotels').doc(widget.hotelId).collection('rooms').doc(widget.roomId);
      final bookingsRef = db.collection('bookings');

      // BACKEND TRANSACTION: Atomically locks the room and prevents double bookings using CAPACITY logic.
      await db.runTransaction((transaction) async {
        final roomSnapshot = await transaction.get(roomRef);
        if (!roomSnapshot.exists) throw Exception("Room does not exist.");

        final data = roomSnapshot.data() as Map<String, dynamic>;
        final int capacity = data['numberOfRooms'] ?? 1;
        final Map<String, int> dailyBookings = Map<String, int>.from(data['dailyBookings'] ?? {});

        Map<String, dynamic> roomUpdates = {'lastBookedAt': FieldValue.serverTimestamp()};

        for (int i = 0; i < nights; i++) {
          final d = proposedCheckIn.add(Duration(days: i));
          final dateKey = "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

          final currentBooked = dailyBookings[dateKey] ?? 0;
          if (currentBooked >= capacity) {
            throw Exception("Room is fully booked on ${DateFormat('MMM dd').format(d)}.");
          }

          roomUpdates['dailyBookings.$dateKey'] = FieldValue.increment(1);
        }

        final newBookingRef = bookingsRef.doc();
        transaction.set(newBookingRef, {
          'hotelId': widget.hotelId,
          'roomId': widget.roomId,
          'roomTypeName': widget.roomData['roomTypeName'] ?? 'Room',
          'guestName': _nameCtrl.text.trim(),
          'guestPhone': _phoneCtrl.text.trim(),
          'checkInDate': Timestamp.fromDate(proposedCheckIn),
          'checkOutDate': Timestamp.fromDate(proposedCheckOut),
          'totalAmount': totalAmount,
          'status': 'confirmed',
          'paymentStatus': _isPaid ? 'paid' : 'unpaid',
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': 'admin_manual',
        });

        transaction.update(roomRef, roomUpdates);
      });

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Manual Booking Confirmed & Secured!"), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${e.toString().replaceAll('Exception: ', '')}"), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Text("Manual Booking Form",
                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
            
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          border: Border.all(color: Colors.blue.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.event_available_rounded, color: Colors.white)
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Selected Check-In", style: GoogleFonts.poppins(color: Colors.blue[800], fontSize: 13, fontWeight: FontWeight.bold)),
                                Text(DateFormat('EEEE, MMM dd, yyyy').format(widget.checkInDate),
                                    style: GoogleFonts.poppins(color: Colors.blue[900], fontSize: 16, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    _buildModernTextField(
                      controller: _nameCtrl,
                      label: "Guest Full Name *",
                      icon: Icons.person_rounded,
                      theme: theme,
                      isDark: isDark,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 20),
                    _buildModernTextField(
                      controller: _phoneCtrl,
                      label: "Guest Phone Number *",
                      icon: Icons.phone_rounded,
                      theme: theme,
                      isDark: isDark,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 20),
                    _buildModernTextField(
                      controller: _nightsCtrl,
                      label: "Number of Nights *",
                      icon: Icons.nightlight_round,
                      theme: theme,
                      isDark: isDark,
                      keyboardType: TextInputType.number,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 32),
                    
                    Container(
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))
                      ),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        title: Text("Payment Received", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                        subtitle: Text("Toggle ON if guest paid by Cash/Bank.", style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey)),
                        value: _isPaid,
                        activeColor: Colors.green,
                        onChanged: (val) => setState(() => _isPaid = val),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Bottom Action
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5))]
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        elevation: 5,
                        shadowColor: Colors.blue.withOpacity(0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                    onPressed: _isLoading ? null : _submitBookingWithSafety,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text("CONFIRM BOOKING", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildModernTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required ThemeData theme,
    required bool isDark,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.poppins(color: Colors.grey[500]),
          prefixIcon: Icon(icon, color: Colors.blue),
          filled: true,
          fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.transparent)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.blue, width: 2)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.red)),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.red, width: 2)),
          contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20)),
      validator: validator,
    );
  }
}

// ============================================================================
// 5. EXISTING BOOKING MANAGER MODAL
// ============================================================================
class ExistingBookingManager extends StatelessWidget {
  final QueryDocumentSnapshot bookingDoc;
  final String roomId;
  final String hotelId;

  const ExistingBookingManager(
      {super.key,
      required this.bookingDoc,
      required this.roomId,
      required this.hotelId});

  Future<void> _updateStatus(BuildContext context, String newStatus,
      {bool markDirty = false}) async {
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingDoc.id)
          .update({'status': newStatus});

      if (markDirty) {
        await FirebaseFirestore.instance
            .collection('hotels')
            .doc(hotelId)
            .collection('rooms')
            .doc(roomId)
            .update({'housekeepingStatus': 'dirty'});
      }

      Navigator.pop(context);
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            ),
            const SizedBox(height: 24),
            Text("Manage Guest Booking", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 24),
            
            // Profile Card
            Container(
              padding: const EdgeInsets.all(20),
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
                    decoration: BoxDecoration(color: Colors.blue.withOpacity(0.15), shape: BoxShape.circle),
                    child: const Icon(Icons.person_rounded, color: Colors.blue, size: 30)
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['guestName'] ?? 'Guest', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                        const SizedBox(height: 4),
                        Text(data['guestPhone'] ?? 'No Phone', style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  Text("\$${data['totalAmount'] ?? '0'}", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 22)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Info Section
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
              ),
              child: Column(
                children: [
                  _infoRow("Check-In", checkIn, Icons.login_rounded, Colors.green, theme),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: isDark ? Colors.white10 : Colors.grey[200]),
                  ),
                  _infoRow("Check-Out", checkOut, Icons.logout_rounded, Colors.red, theme),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: isDark ? Colors.white10 : Colors.grey[200]),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: Colors.grey[400], size: 20),
                          const SizedBox(width: 12),
                          Text("Status", style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: (status == 'confirmed' || status == 'checked-in' ? Colors.blue : Colors.amber).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10)
                        ),
                        child: Text(status.toUpperCase(),
                            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12, color: status == 'confirmed' || status == 'checked-in' ? Colors.blue : Colors.amber)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Actions
            if (status == 'pending' || status == 'confirmed')
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                  onPressed: () => _updateStatus(context, 'checked-in'),
                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white),
                  label: Text("MARK AS CHECKED-IN", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            if (status == 'checked-in')
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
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
              height: 60,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red.withOpacity(0.5), width: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                onPressed: () => _updateStatus(context, 'cancelled'),
                icon: const Icon(Icons.cancel_outlined),
                label: Text("CANCEL BOOKING", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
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
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Text(label, style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600)),
          ],
        ),
        Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color, fontSize: 15)),
      ],
    );
  }
}
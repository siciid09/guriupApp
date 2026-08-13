// lib/src/features/admin/screens/newdash/roomsman.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/hotels/add_edit_physical_room.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Update this import to match your project path ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
///import 'package:guriup/src/features/hotels/screens/add_edit_physical_room.dart';
import 'package:guriup/src/features/hotels/model/room_model.dart'; 
import 'package:guriup/src/features/hotels/models/booking_models.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';
import 'dart:ui'; // Required for BackdropFilter (Glassmorphism)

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
  final TextEditingController _searchController = TextEditingController();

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

                    if (_searchQuery.isNotEmpty && !name.contains(_searchQuery)) {
                      return false;
                    }
                    return true;
                  }).toList();

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 100), 
                    physics: const BouncingScrollPhysics(),
                    itemCount: filteredDocs.length,
                    itemBuilder: (context, index) {
                      final doc = filteredDocs[index];
                      final roomType = Room.fromFirestore(doc);
                      return _buildRoomTypeCard(roomType, theme, isDark);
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

  Widget _buildRoomTypeCard(Room room, ThemeData theme, bool isDark) {
    final hasImage = room.images.isNotEmpty;
    final displayImage = hasImage ? room.images.first : '';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RoomTypeDashboard(
                hotelId: widget.hotelId, roomTypeId: room.id),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04)),
          boxShadow: [
            if (!isDark)
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 24, offset: const Offset(0, 10))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HERO IMAGE
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  child: SizedBox(
                    height: 160,
                    width: double.infinity,
                    child: hasImage
                        ? CachedNetworkImage(imageUrl: displayImage, fit: BoxFit.cover)
                        : Container(color: isDark ? Colors.grey[800] : Colors.grey[200], child: const Icon(Icons.hotel_rounded, size: 50, color: Colors.grey)),
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), borderRadius: BorderRadius.circular(16)),
                        child: Text("\$${room.activePrice.toInt()} / night", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                  ),
                )
              ],
            ),
            // DETAILS
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.roomTypeName, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: theme.textTheme.bodyLarge?.color)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.group_rounded, size: 16, color: Colors.grey[500]),
                      const SizedBox(width: 6),
                      Text(room.maxOccupancy, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[600])),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // LIVE PHYSICAL INVENTORY COUNTER
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').where('roomTypeId', isEqualTo: room.id).snapshots(),
                    builder: (context, snap) {
                      int totalUnits = snap.hasData ? snap.data!.docs.length : 0;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.blue[50], borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Total Physical Rooms", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                            Text("$totalUnits Units", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF1565C0))),
                          ],
                        ),
                      );
                    }
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
// ============================================================================
// 2. ROOM TYPE DASHBOARD (PMS Engine & Physical Rooms List)
// ============================================================================
class RoomTypeDashboard extends StatefulWidget {
  final String hotelId;
  final String roomTypeId;

  const RoomTypeDashboard({super.key, required this.hotelId, required this.roomTypeId});

  @override
  State<RoomTypeDashboard> createState() => _RoomTypeDashboardState();
}

class _RoomTypeDashboardState extends State<RoomTypeDashboard> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('rooms').doc(widget.roomTypeId).snapshots(),
        builder: (context, roomSnapshot) {
          if (!roomSnapshot.hasData) return const Center(child: CircularProgressIndicator());
          final roomData = roomSnapshot.data!.data() as Map<String, dynamic>? ?? {};
          final room = Room.fromFirestore(roomSnapshot.data!);

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // --- HERO HEADER ---
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                backgroundColor: theme.scaffoldBackgroundColor,
                iconTheme: const IconThemeData(color: Colors.white),
                actions: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white.withOpacity(0.2))
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.edit_rounded, color: Colors.white),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddEditRoomPage(
                                      hotelId: widget.hotelId, roomId: widget.roomTypeId),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  )
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      room.images.isNotEmpty
                          ? PageView.builder(
                              itemCount: room.images.length,
                              itemBuilder: (context, i) => CachedNetworkImage(
                                imageUrl: room.images[i],
                                fit: BoxFit.cover,
                              ),
                            )
                          : Container(color: Colors.grey[800], child: const Icon(Icons.hotel, size: 80, color: Colors.white30)),
                      
                      // Modern Deep Gradient
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.6),
                              Colors.transparent,
                              Colors.black.withOpacity(0.95)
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                  color: const Color(0xFF1565C0),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [BoxShadow(color: const Color(0xFF1565C0).withOpacity(0.4), blurRadius: 10)]
                              ),
                              child: Text("ROOM TYPE INVENTORY", style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                            ),
                            const SizedBox(height: 12),
                            Text(room.roomTypeName,
                                style: GoogleFonts.poppins(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
              
              // --- DASHBOARD CONTENT ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // CALENDAR CTA
                      Container(
                        width: double.infinity,
                        height: 75,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(color: const Color(0xFF1565C0).withOpacity(0.3), blurRadius: 24, offset: const Offset(0, 10))
                          ]
                        ),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1565C0),
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (context) => RoomAvailabilityDialog(
                                hotelId: widget.hotelId,
                                roomTypeId: widget.roomTypeId,
                                roomData: roomData,
                              ),
                            );
                          },
                          icon: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 28),
                          label: Text("Open Master Calendar",
                              style: GoogleFonts.poppins(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(height: 48),

                      // --- PHYSICAL ROOMS SECTION ---
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Physical Rooms", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color)),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF1565C0).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16)
                            ),
                            child: TextButton.icon(
                              onPressed: () {
                                 Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AddEditPhysicalRoomScreen(
                                        hotelId: widget.hotelId,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_rounded, color: Color(0xFF1565C0)),
                              label: Text("Add Unit", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: const Color(0xFF1565C0))),
                            ),
                          )
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Physical Rooms Stream
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('hotels')
                            .doc(widget.hotelId)
                            .collection('physicalRooms')
                            .where('roomTypeId', isEqualTo: widget.roomTypeId)
                            .orderBy('roomNumber')
                            .snapshots(),
                        builder: (context, prSnap) {
                          if (prSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                          if (!prSnap.hasData || prSnap.data!.docs.isEmpty) {
                            return Container(
                              padding: const EdgeInsets.all(40),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.grey[900] : Colors.grey[50],
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200)
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), shape: BoxShape.circle),
                                    child: Icon(Icons.meeting_room_outlined, size: 48, color: Colors.grey[400])
                                  ),
                                  const SizedBox(height: 24),
                                  Text("No physical rooms mapped.", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: theme.textTheme.bodyLarge?.color)),
                                  const SizedBox(height: 8),
                                  Text("Add actual room numbers (e.g. 101, 102) to manage housekeeping and maintenance.", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 13)),
                                ],
                              ),
                            );
                          }

                          final physicalRooms = prSnap.data!.docs.map((d) => PhysicalRoom.fromFirestore(d)).toList();

                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: physicalRooms.length,
                            itemBuilder: (context, index) {
                              return _buildPhysicalRoomCard(physicalRooms[index], theme, isDark);
                            }
                          );
                        }
                      ),

                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPhysicalRoomCard(PhysicalRoom room, ThemeData theme, bool isDark) {
    Color opColor = Colors.green;
    if (room.operationalStatus == 'out_of_order') opColor = Colors.orange;
    if (room.operationalStatus == 'out_of_service') opColor = Colors.red;
    if (room.operationalStatus == 'maintenance') opColor = Colors.redAccent;

    Color hkColor = Colors.teal;
    if (room.housekeepingStatus == 'dirty') hkColor = Colors.brown;
    if (room.housekeepingStatus == 'inspected') hkColor = Colors.blue;

    return GestureDetector(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => PhysicalRoomDashboard(hotelId: widget.hotelId, room: room)));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04)),
          boxShadow: [
            if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 8))
          ]
        ),
        child: Row(
          children: [
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.grey[100], 
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: isDark ? Colors.white10 : Colors.transparent)
              ),
              child: Center(child: Text(room.roomNumber, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color))),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _statusPill(room.operationalStatus, opColor),
                      const SizedBox(width: 8),
                      _statusPill(room.housekeepingStatus, hkColor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("Floor ${room.floor} • ${room.building}", style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[500], fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.grey[50], shape: BoxShape.circle),
              child: const Icon(Icons.chevron_right_rounded, color: Colors.grey)
            )
          ],
        ),
      ),
    );
  }

  Widget _statusPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
      child: Text(text.replaceAll('_', ' ').toUpperCase(), style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: color)),
    );
  }
}

// ============================================================================
// 2.5 THE NEW PHYSICAL ROOM DASHBOARD (The "ROOM 104" View)
// ============================================================================
class PhysicalRoomDashboard extends StatefulWidget {
  final String hotelId;
  final PhysicalRoom room;

  const PhysicalRoomDashboard({super.key, required this.hotelId, required this.room});

  @override
  State<PhysicalRoomDashboard> createState() => _PhysicalRoomDashboardState();
}

class _PhysicalRoomDashboardState extends State<PhysicalRoomDashboard> {
  Future<void> _updateOpStatus(String status) async {
    await FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').doc(widget.room.id).update({'operationalStatus': status});
  }

  Future<void> _updateHousekeeping(String status) async {
    await FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').doc(widget.room.id).update({'housekeepingStatus': status});
  }

  Future<void> _blockMaintenanceDates() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: const Color(0xFF1565C0)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      await FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').doc(widget.room.id).update({
        'operationalStatus': 'maintenance',
        'maintenanceStart': Timestamp.fromDate(picked.start),
        'maintenanceEnd': Timestamp.fromDate(picked.end),
      });
    }
  }

  Future<void> _clearMaintenance() async {
    await FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').doc(widget.room.id).update({
      'operationalStatus': 'active',
      'maintenanceStart': FieldValue.delete(),
      'maintenanceEnd': FieldValue.delete(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.grey[100], shape: BoxShape.circle),
                child: const Icon(Icons.edit_rounded, color: Colors.grey, size: 20)
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditPhysicalRoomScreen(hotelId: widget.hotelId, existingRoom: widget.room))),
            ),
          )
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId).collection('physicalRooms').doc(widget.room.id).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data() as Map<String, dynamic>;
          final opStatus = data['operationalStatus'] ?? 'active';
          final hkStatus = data['housekeepingStatus'] ?? 'clean';

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("ROOM ${data['roomNumber']}", style: GoogleFonts.poppins(fontSize: 40, fontWeight: FontWeight.w900, color: textColor, height: 1.1)),
                const SizedBox(height: 8),
                Text(data['roomTypeName'] ?? 'Room Type', style: GoogleFonts.poppins(fontSize: 18, color: Colors.grey[500], fontWeight: FontWeight.bold)),
                const SizedBox(height: 40),

                // STATUS PANELS
                Row(
                  children: [
                    Expanded(
                      child: _statusPanel("OPERATIONAL", opStatus.toUpperCase(), opStatus == 'active' ? Colors.green : Colors.red, isDark, theme),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _statusPanel("HOUSEKEEPING", hkStatus.toUpperCase(), hkStatus == 'clean' ? Colors.teal : Colors.brown, isDark, theme),
                    ),
                  ],
                ),
                const SizedBox(height: 40),

                // CURRENT RESERVATION
                Text("CURRENT RESERVATION", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey[400], letterSpacing: 1.5)),
                const SizedBox(height: 16),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('bookings').where('physicalRoomId', isEqualTo: widget.room.id).where('status', whereIn: ['confirmed', 'checked-in']).snapshots(),
                  builder: (context, bkSnap) {
                    if (!bkSnap.hasData || bkSnap.data!.docs.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(color: theme.cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
                        child: Row(
                          children: [
                            Icon(Icons.event_available_rounded, color: Colors.grey[400], size: 28),
                            const SizedBox(width: 16),
                            Text("No Active Guest", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.grey[500])),
                          ],
                        ),
                      );
                    }
                    final bkData = bkSnap.data!.docs.first.data() as Map<String, dynamic>;
                    return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1565C0).withOpacity(0.08), 
                          borderRadius: BorderRadius.circular(24), 
                          border: Border.all(color: const Color(0xFF1565C0).withOpacity(0.2))
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(color: Color(0xFF1565C0), shape: BoxShape.circle),
                              child: const Icon(Icons.person_rounded, color: Colors.white, size: 28),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(bkData['guestName'] ?? 'Guest', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 18, color: textColor)),
                                  const SizedBox(height: 4),
                                  Text("${DateFormat('MMM dd').format((bkData['checkInDate'] as Timestamp).toDate())} → ${DateFormat('MMM dd').format((bkData['checkOutDate'] as Timestamp).toDate())}", style: GoogleFonts.poppins(color: const Color(0xFF1565C0), fontWeight: FontWeight.bold, fontSize: 14)),
                                ],
                              ),
                            ),
                          ],
                        ),
                    );
                  }
                ),
                const SizedBox(height: 40),

                // MAINTENANCE CONTROLS
                Text("MAINTENANCE CONTROLS", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey[400], letterSpacing: 1.5)),
                const SizedBox(height: 16),
                if (opStatus == 'maintenance' && data['maintenanceStart'] != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16.0),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_rounded, color: Colors.red),
                        const SizedBox(width: 12),
                        Expanded(child: Text("Blocked: ${DateFormat('MMM dd').format((data['maintenanceStart'] as Timestamp).toDate())} → ${DateFormat('MMM dd').format((data['maintenanceEnd'] as Timestamp).toDate())}", style: GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.bold))),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red, width: 2), padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                        onPressed: _blockMaintenanceDates,
                        icon: const Icon(Icons.build_rounded),
                        label: Text("Block Dates", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.green, side: const BorderSide(color: Colors.green, width: 2), padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                        onPressed: _clearMaintenance,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text("Clear Maint.", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),

                // HOUSEKEEPING CONTROLS
                Text("HOUSEKEEPING CONTROLS", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey[400], letterSpacing: 1.5)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                        onPressed: () => _updateHousekeeping('clean'),
                        icon: const Icon(Icons.cleaning_services_rounded),
                        label: Text("Mark Clean", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.brown, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                        onPressed: () => _updateHousekeeping('dirty'),
                        icon: const Icon(Icons.delete_sweep_rounded),
                        label: Text("Mark Dirty", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 60),
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _statusPanel(String label, String value, Color color, bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04)),
        boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))]
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 0.5)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 10, color: color),
                const SizedBox(width: 8),
                Text(value.replaceAll('_', ' '), style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
              ],
            ),
          )
        ],
      ),
    );
  }
}

// ============================================================================
// 3. SMART CALENDAR POPUP MODAL (Interactive PMS Engine)
// ============================================================================
class RoomAvailabilityDialog extends StatefulWidget {
  final String hotelId;
  final String roomTypeId;
  final Map<String, dynamic> roomData;

  const RoomAvailabilityDialog(
      {super.key,
      required this.hotelId,
      required this.roomTypeId,
      required this.roomData});

  @override
  State<RoomAvailabilityDialog> createState() => _RoomAvailabilityDialogState();
}

class _RoomAvailabilityDialogState extends State<RoomAvailabilityDialog> {
  DateTime? _selectedDate;

  void _handleDateTap(DateTime date, QueryDocumentSnapshot? existingBooking) {
    if (existingBooking != null) {
      _openExistingBookingModal(existingBooking);
    } else {
      setState(() => _selectedDate = date);
    }
  }

  void _openExistingBookingModal(QueryDocumentSnapshot bookingDoc) {
    Navigator.pop(context); 
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ExistingBookingManager(
            bookingDoc: bookingDoc,
            roomTypeId: widget.roomTypeId,
            hotelId: widget.hotelId),
      ),
    );
  }

  void _openManualBookingForm() {
    Navigator.pop(context); 
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ManualBookingForm(
          hotelId: widget.hotelId,
          roomTypeId: widget.roomTypeId,
          roomData: widget.roomData,
          checkInDate: _selectedDate!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
              width: 60,
              height: 6,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 24),
          Text("Inventory Master Calendar",
              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color)),
          
          // LEGEND
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                boxShadow: [
                  if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))
                ]
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _legendItem(Colors.green, "Empty"),
                  _legendItem(Colors.amber, "Partial"),
                  _legendItem(Colors.red, "Sold Out"),
                  _legendItem(Colors.grey, "Maint."),
                ],
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('hotels')
                  .doc(widget.hotelId)
                  .collection('physicalRooms')
                  .where('roomTypeId', isEqualTo: widget.roomTypeId)
                  .snapshots(),
              builder: (context, physicalRoomsSnap) {
                if (physicalRoomsSnap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFF1565C0)));
                }

                final physicalRooms = physicalRoomsSnap.data?.docs ?? [];
                // Base capacity is the total number of physical rooms mapped (fallback to static number if 0)
                final int baseCapacity = physicalRooms.isNotEmpty ? physicalRooms.length : (widget.roomData['numberOfRooms'] ?? 1);

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('roomId', isEqualTo: widget.roomTypeId) 
                      .where('status', whereIn: ['pending', 'confirmed', 'checked-in']).snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Color(0xFF1565C0)));
                    }

                    final bookings = snapshot.data?.docs ?? [];
                    final today = DateTime.now();

                    // PRE-COMPUTE BOOKINGS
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
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        childAspectRatio: 0.8
                      ),
                      itemCount: 42, // 6 Weeks
                      itemBuilder: (context, index) {
                        final date = today.add(Duration(days: index));
                        final normalizedDate = DateTime(date.year, date.month, date.day);

                        // DYNAMIC CAPACITY MATH
                        int roomsInMaintenanceToday = 0;
                        for (var pr in physicalRooms) {
                          final prData = pr.data() as Map<String, dynamic>;
                          if (prData['operationalStatus'] == 'maintenance' && prData['maintenanceStart'] != null && prData['maintenanceEnd'] != null) {
                            final start = (prData['maintenanceStart'] as Timestamp).toDate();
                            final end = (prData['maintenanceEnd'] as Timestamp).toDate();
                            final mStart = DateTime(start.year, start.month, start.day);
                            final mEnd = DateTime(end.year, end.month, end.day);
                            
                            // Check if this specific day falls inside the maintenance window
                            if ((normalizedDate.isAtSameMomentAs(mStart) || normalizedDate.isAfter(mStart)) &&
                                (normalizedDate.isAtSameMomentAs(mEnd) || normalizedDate.isBefore(mEnd))) {
                              roomsInMaintenanceToday++;
                            }
                          }
                        }

                        // Subtract broken rooms from the sellable inventory
                        final int trueCapacity = baseCapacity - roomsInMaintenanceToday;
                        
                        final Map<String, int> dailyBookings = Map<String, int>.from(widget.roomData['dailyBookings'] ?? {});
                        final dateKey = "${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}";
                        final int bookedCount = dailyBookings[dateKey] ?? 0;

                        Color color = Colors.green; 
                        if (trueCapacity <= 0) {
                          color = Colors.grey; // All rooms are physically broken/blocked today
                        } else if (bookedCount >= trueCapacity) {
                          color = Colors.red; // Reached true maximum capacity
                        } else if (bookedCount > 0) {
                          color = Colors.amber; // Partially booked
                        }

                        final existingBooking = precomputedBookings[normalizedDate];
                        final isSelected = _selectedDate != null && _selectedDate!.day == date.day && _selectedDate!.month == date.month;

                        return GestureDetector(
                          onTap: () {
                             if (trueCapacity <= 0 && existingBooking == null) return; // Stop user from clicking grey dates if no booking exists
                             _handleDateTap(date, existingBooking);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              color: isSelected ? color : color.withOpacity(0.15),
                              border: Border.all(color: color, width: isSelected ? 3 : 1),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [if(isSelected) BoxShadow(color: color.withOpacity(0.5), blurRadius: 12, offset: const Offset(0, 4))]
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(DateFormat('MMM').format(date),
                                    style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: isSelected ? Colors.white : color)),
                                Text(DateFormat('dd').format(date),
                                    style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: isSelected ? Colors.white : color)),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          
          // BOTTOM ACTION CTA
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: theme.cardColor, 
              borderRadius: const BorderRadius.vertical(top: Radius.circular(36)), 
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 24, offset: const Offset(0, -8))]
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedDate == null ? (isDark ? Colors.grey[800] : Colors.grey[200]) : const Color(0xFF1565C0),
                      foregroundColor: _selectedDate == null ? Colors.grey : Colors.white,
                      elevation: _selectedDate == null ? 0 : 8,
                      shadowColor: const Color(0xFF1565C0).withOpacity(0.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                  onPressed: _selectedDate == null ? null : _openManualBookingForm,
                  child: Text(
                      _selectedDate == null ? "Select a Green Date to Reserve" : "RESERVE FOR ${DateFormat('MMM dd').format(_selectedDate!).toUpperCase()}",
                      style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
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
          child: Icon(Icons.circle, color: color, size: 12),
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
  final String roomTypeId;
  final Map<String, dynamic> roomData;
  final DateTime checkInDate;

  const ManualBookingForm({
    super.key,
    required this.hotelId,
    required this.roomTypeId,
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
  final _adultsCtrl = TextEditingController(text: '1');
  final _childrenCtrl = TextEditingController(text: '0');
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

      // Construct a new Booking using the shared models
      final newBooking = Booking(
        id: '', // Service handles generation
        hotelId: widget.hotelId,
        hotelName: widget.roomData['hotelName'] ?? 'Hotel',
        roomId: widget.roomTypeId,
        roomName: widget.roomData['roomTypeName'] ?? 'Room',
        userName: _nameCtrl.text.trim(),
        userPhone: _phoneCtrl.text.trim(),
        checkInDate: proposedCheckIn,
        checkOutDate: proposedCheckOut,
        adults: int.tryParse(_adultsCtrl.text) ?? 1,
        children: int.tryParse(_childrenCtrl.text) ?? 0,
        roomsBooked: 1,
        totalAmount: totalAmount,
        status: 'confirmed',
        paymentStatus: _isPaid ? 'paid' : 'unpaid',
        createdAt: DateTime.now(),
        userId: 'admin_manual', 
      );

      // Trigger the secure transaction via the exact method requested
      final result = await BookingService.processBooking(
        hotelId: widget.hotelId,
        roomId: widget.roomTypeId,
        newBooking: newBooking,
        roomsRequested: 1,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(result.isSuccess ? "Manual Booking Confirmed & Secured!" : result.message), 
              backgroundColor: result.isSuccess ? Colors.green : Colors.red, 
              behavior: SnackBarBehavior.floating),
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(width: 60, height: 6, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Text("Create Manual Reservation",
                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color)),
            
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          color: const Color(0xFF1565C0).withOpacity(0.08),
                          border: Border.all(color: const Color(0xFF1565C0).withOpacity(0.2)),
                          borderRadius: BorderRadius.circular(24)),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: const BoxDecoration(color: Color(0xFF1565C0), shape: BoxShape.circle),
                            child: const Icon(Icons.event_available_rounded, color: Colors.white, size: 28)
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Selected Check-In", style: GoogleFonts.poppins(color: Colors.blue[800], fontSize: 13, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(DateFormat('EEEE, MMM dd, yyyy').format(widget.checkInDate),
                                    style: GoogleFonts.poppins(color: const Color(0xFF1565C0), fontSize: 18, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    _buildModernTextField(
                      controller: _nameCtrl,
                      label: "Guest Full Name *",
                      icon: Icons.person_rounded,
                      theme: theme,
                      isDark: isDark,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 24),
                    _buildModernTextField(
                      controller: _phoneCtrl,
                      label: "Guest Phone Number *",
                      icon: Icons.phone_rounded,
                      theme: theme,
                      isDark: isDark,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _buildModernTextField(
                            controller: _adultsCtrl,
                            label: "Adults *",
                            icon: Icons.person,
                            theme: theme,
                            isDark: isDark,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildModernTextField(
                            controller: _childrenCtrl,
                            label: "Children",
                            icon: Icons.child_care,
                            theme: theme,
                            isDark: isDark,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildModernTextField(
                      controller: _nightsCtrl,
                      label: "Number of Nights *",
                      icon: Icons.nightlight_round,
                      theme: theme,
                      isDark: isDark,
                      keyboardType: TextInputType.number,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 40),
                    
                    Container(
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                        boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
                      ),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        title: Text("Payment Received", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: theme.textTheme.bodyLarge?.color)),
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
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 24, offset: const Offset(0, -8))]
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 64,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        elevation: 8,
                        shadowColor: const Color(0xFF1565C0).withOpacity(0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                    onPressed: _isLoading ? null : _submitBookingWithSafety,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text("CONFIRM & SECURE INVENTORY", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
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
          prefixIcon: Icon(icon, color: const Color(0xFF1565C0)),
          filled: true,
          fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Colors.transparent)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFF1565C0), width: 2)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Colors.red)),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Colors.red, width: 2)),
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
                          .where('operationalStatus', isEqualTo: 'active') // Filters out maintenance/out of order
                          .snapshots(),
                      builder: (context, prSnap) {
                        if (prSnap.connectionState == ConnectionState.waiting) return const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()));
                        final rooms = prSnap.data?.docs ?? [];
                        
                        // CRASH FIX: Ensure empty strings become null
                        final currentRoomId = data['physicalRoomId'];
                        final safeRoomId = (currentRoomId != null && currentRoomId.toString().isNotEmpty) ? currentRoomId : null;

                        return DropdownButtonFormField<String>(
                          value: safeRoomId,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: theme.cardColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          hint: Text("Assign a physical room", style: GoogleFonts.poppins(fontSize: 14)),
                          items: rooms.map((r) {
                            final rData = r.data() as Map<String, dynamic>;
                            return DropdownMenuItem<String>(
                              value: r.id,
                              child: Text("Room ${rData['roomNumber']} - ${rData['housekeepingStatus']}", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold)),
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

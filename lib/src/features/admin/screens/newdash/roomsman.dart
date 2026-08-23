// lib/src/features/admin/screens/newdash/roomsman.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/hotels/add_edit_physical_room.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Update this import to match your project path ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
///import 'package:guriup/src/features/hotels/screens/add_edit_physical_room.dart';
import 'package:guriup/src/features/hotels/model/room_model.dart'; 
import 'package:guriup/src/features/hotels/models/booking_models.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';
import 'dart:ui'; // Required for BackdropFilter (Glassmorphism)

class FakeDocumentSnapshot implements DocumentSnapshot {
  final Map<String, dynamic> _data;
  FakeDocumentSnapshot(this._data);
  @override
  String get id => _data['_id'] ?? _data['id'] ?? '';
  @override
  Map<String, dynamic> data() => _data;
  @override
  bool get exists => true;
  @override
  dynamic get(Object field) => _data[field.toString()];
  @override
  dynamic operator [](Object field) => _data[field.toString()];
  @override
  SnapshotMetadata get metadata => throw UnimplementedError();
  @override
  DocumentReference get reference => throw UnimplementedError();
}

// ============================================================================
// 1. MAIN ROOMS LIST SCREEN (Super Modern Command Center)
// ============================================================================
class RoomManagementScreen extends StatefulWidget {
  final String hotelId;
  const RoomManagementScreen({super.key, required this.hotelId});

  @override
  State<RoomManagementScreen> createState() => _RoomManagementScreenState();
}

class _RoomManagementScreenState extends State<RoomManagementScreen> {
  String _mainTab = 'rooms'; // 'rooms', 'physical-rooms', 'availability'
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  List<Room> _roomTypes = [];
  List<PhysicalRoom> _physicalRooms = [];
  List<Map<String, dynamic>> _bookings = [];
  bool _isLoading = true;
  DateTime _calendarStartDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchInventoryData();
  }

  Future<void> _fetchInventoryData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch Room Types
      final roomRes = await HotelApiService().getRooms(widget.hotelId);
      if (roomRes.isSuccess && roomRes.data != null) {
        _roomTypes = roomRes.data!.map((data) => Room.fromFirestore(FakeDocumentSnapshot(data))).toList();
      }

      // 2. ✅ Fetch Physical Rooms via API
      final prRes = await HotelApiService().getPhysicalRooms(hotelId: widget.hotelId);
      if (prRes.isSuccess && prRes.data != null) {
        _physicalRooms = prRes.data!.map((data) {
          final map = Map<String, dynamic>.from(data);
          // Safely mock Timestamps so the UI models don't crash
          if (map['createdAt'] != null) map['createdAt'] = Timestamp.fromDate(DateTime.parse(map['createdAt'].toString()));
          if (map['updatedAt'] != null) map['updatedAt'] = Timestamp.fromDate(DateTime.parse(map['updatedAt'].toString()));
          return PhysicalRoom.fromFirestore(FakeDocumentSnapshot(map));
        }).toList();
      }

      // 3. ✅ Fetch Bookings via API
      final bkRes = await HotelApiService().getBookings(hotelId: widget.hotelId);
      if (bkRes.isSuccess && bkRes.data != null) {
        _bookings = bkRes.data!.map((b) {
          final map = Map<String, dynamic>.from(b);
          // Handle both 'checkIn' and 'checkInDate' mappings and mock Timestamps
          final cIn = map['checkIn'] ?? map['checkInDate'];
          final cOut = map['checkOut'] ?? map['checkOutDate'];
          if (cIn != null) map['checkInDate'] = Timestamp.fromDate(DateTime.parse(cIn.toString()));
          if (cOut != null) map['checkOutDate'] = Timestamp.fromDate(DateTime.parse(cOut.toString()));
          return map;
        }).toList();
      }

    } catch (e) {
      debugPrint("Error fetching inventory: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- KPI CALCULATIONS ---
  int get _totalTypes => _roomTypes.length;
  int get _totalPhysical => _physicalRooms.length;
  int get _dirtyUnits => _physicalRooms.where((r) => r.housekeepingStatus == 'dirty').length;
  int get _inMaintenance => _physicalRooms.where((r) => r.operationalStatus != 'active').length;

  int get _occupiedToday {
    int count = 0;
    final today = DateTime.now();
    for (var b in _bookings) {
      if (['checked-in', 'confirmed'].contains(b['status'])) {
        final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
        final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
        if (cIn != null && cOut != null && today.isAfter(cIn) && today.isBefore(cOut)) {
          count++;
        }
      }
    }
    return count.clamp(0, _totalPhysical);
  }

  int get _availableToday => (_totalPhysical - _occupiedToday - _inMaintenance).clamp(0, _totalPhysical);

  Map<String, dynamic> _getRoomTypeStats(String roomTypeId) {
    final linkedRooms = _physicalRooms.where((p) => p.roomTypeId == roomTypeId).toList();
    final total = linkedRooms.length;
    final dirty = linkedRooms.where((p) => p.housekeepingStatus == 'dirty').length;
    final maint = linkedRooms.where((p) => p.operationalStatus != 'active').length;
    
    int occupied = 0;
    final today = DateTime.now();
    for (var pr in linkedRooms) {
      bool isOcc = _bookings.any((b) {
        if (!['checked-in', 'confirmed'].contains(b['status'])) return false;
        final isThisRoom = b['physicalRoomId'] == pr.id || b['assignedRoomNumber'] == pr.roomNumber;
        if (!isThisRoom) return false;
        final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
        final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
        return (cIn != null && cOut != null && today.isAfter(cIn) && today.isBefore(cOut));
      });
      if (isOcc) occupied++;
    }
    final available = (total - occupied - maint).clamp(0, total);
    return {'total': total, 'available': available, 'occupied': occupied, 'dirty': dirty, 'maintenance': maint};
  }

  Future<void> _deleteRoomType(String roomId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFE4E6), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.warning_rounded, color: Color(0xFFE11D48)),
            ),
            const SizedBox(width: 12),
            Text("Delete Room", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 20)),
          ],
        ),
        content: Text("Are you sure you want to permanently delete this room type? This cannot be undone.", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w600, fontSize: 14)),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text("Cancel", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text("Delete Room", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await HotelApiService().deleteRoom(roomId, widget.hotelId);
        _fetchInventoryData(); // Refresh the UI
      } catch (e) {
        debugPrint("Delete error: $e");
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: bgColor,
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
        : RefreshIndicator(
            onRefresh: _fetchInventoryData,
            color: const Color(0xFF2563EB),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                // --- MODERN HEADER ---
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                        boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF), // blue-50
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.layers_rounded, color: Color(0xFF2563EB), size: 28),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Room Inventory", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                                    Text("Command center to manage room types, units & availability.", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2563EB),
                                    foregroundColor: Colors.white,
                                    elevation: 8,
                                    shadowColor: const Color(0xFF2563EB).withOpacity(0.4),
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                                  ),
                                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditRoomPage(hotelId: widget.hotelId))).then((_) => _fetchInventoryData()),
                                  icon: const Icon(Icons.add_rounded, size: 20),
                                  label: Text("Add Room Type", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 13)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0F172A),
                                    side: const BorderSide(color: Color(0xFFE2E8F0), width: 2),
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                                  ),
                                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditPhysicalRoomScreen(hotelId: widget.hotelId))).then((_) => _fetchInventoryData()),
                                  icon: const Icon(Icons.door_front_door_rounded, color: Color(0xFF2563EB), size: 20),
                                  label: Text("Add Physical", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 13, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ),

                // --- 2. KPI SUMMARY CARDS ---
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 130,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _buildKpiCard("Room Types", _totalTypes.toString(), Icons.bed_rounded, const Color(0xFF2563EB), const Color(0xFFEFF6FF), isDark, cardColor, textColor),
                        _buildKpiCard("Physical Rooms", _totalPhysical.toString(), Icons.meeting_room_rounded, const Color(0xFF4F46E5), const Color(0xFFEEF2FF), isDark, cardColor, textColor),
                        _buildKpiCard("Available Today", _availableToday.toString(), Icons.check_circle_rounded, const Color(0xFF10B981), const Color(0xFFECFDF5), isDark, cardColor, textColor),
                        _buildKpiCard("Occupied Today", _occupiedToday.toString(), Icons.person_rounded, const Color(0xFFF59E0B), const Color(0xFFFFFBEB), isDark, cardColor, textColor),
                        _buildKpiCard("Dirty Units", _dirtyUnits.toString(), Icons.auto_awesome_rounded, const Color(0xFFF97316), const Color(0xFFFFF7ED), isDark, cardColor, textColor),
                        _buildKpiCard("In Maintenance", _inMaintenance.toString(), Icons.gpp_maybe_rounded, const Color(0xFFE11D48), const Color(0xFFFFF1F2), isDark, cardColor, textColor),
                      ],
                    ),
                  ),
                ),

                // --- 3. NAVIGATION TABS ---
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9), // slate-100
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            _buildTabButton('rooms', 'Room Types ($_totalTypes)', Icons.bed_rounded),
                            _buildTabButton('physical-rooms', 'Physical Rooms ($_totalPhysical)', Icons.door_front_door_rounded),
                            _buildTabButton('availability', 'Availability Matrix', Icons.calendar_month_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // --- 4. TAB CONTENT ---
                if (_mainTab == 'rooms') _buildRoomTypesTab(cardColor, textColor, isDark),
                if (_mainTab == 'physical-rooms') _buildPhysicalRoomsTab(cardColor, textColor, isDark),
                if (_mainTab == 'availability') _buildAvailabilityTab(cardColor, textColor, isDark),

                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
    );
  }

  // ==========================================================================
  // TAB BUTTONS
  // ==========================================================================
  Widget _buildTabButton(String tabKey, String label, IconData icon) {
    final isActive = _mainTab == tabKey;
    return GestureDetector(
      onTap: () => setState(() => _mainTab = tabKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [if (isActive) BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: isActive ? const Color(0xFF2563EB) : const Color(0xFF64748B)),
            const SizedBox(width: 8),
            Text(label, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: isActive ? const Color(0xFF2563EB) : const Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // KPI CARD
  // ==========================================================================
  Widget _buildKpiCard(String title, String value, IconData icon, Color iconColor, Color iconBg, bool isDark, Color cardColor, Color textColor) {
    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0).withOpacity(0.8)),
        boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: isDark ? iconColor.withOpacity(0.2) : iconBg, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: textColor, height: 1.1)),
              const SizedBox(height: 2),
              Text(title, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w800, color: const Color(0xFF94A3B8), letterSpacing: 0.5)), // slate-400
            ],
          )
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: ROOM TYPES VIEW
  // ==========================================================================
  Widget _buildRoomTypesTab(Color cardColor, Color textColor, bool isDark) {
    if (_roomTypes.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 40),
              Icon(Icons.bed_rounded, size: 80, color: Colors.grey[300]),
              const SizedBox(height: 24),
              Text("No Room Types Configured", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w900, color: textColor)),
              const SizedBox(height: 8),
              Text("Create categories (e.g., Deluxe King) to start selling.", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: const Color(0xFF64748B))),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = _roomTypes[index];
            final stats = _getRoomTypeStats(room.id);
            final hasImage = room.images.isNotEmpty;
            final isPublished = true; // Use room status if available in your model

            return Container(
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 24, offset: const Offset(0, 12))],
              ),
              child: Column(
                children: [
                  // MEDIA HEADER
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
                        child: SizedBox(
                          height: 180, width: double.infinity,
                          child: hasImage
                              ? CachedNetworkImage(imageUrl: room.images.first, fit: BoxFit.cover)
                              : Container(color: const Color(0xFFF1F5F9), child: const Icon(Icons.bed_rounded, size: 60, color: Color(0xFFCBD5E1))),
                        ),
                      ),
                      Positioned(
                        top: 20, left: 20,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: isPublished ? const Color(0xFF10B981) : const Color(0xFF0F172A), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)]),
                          child: Text(isPublished ? 'PUBLISHED' : 'DRAFT', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.0)),
                        ),
                      ),
                      Positioned(
                        bottom: 20, right: 20,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(16)),
                              child: Text("\$${room.activePrice.toInt()} / night", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
                            ),
                          ),
                        ),
                      )
                    ],
                  ),
                  
                  // DETAILS
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(room.roomTypeName, style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                        const SizedBox(height: 6),
                        Text("${room.maxOccupancy} Guests • ${stats['total']} Units", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF64748B))),
                        const SizedBox(height: 20),

                        // Mini Stat Breakdown
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(20), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("TODAY's INVENTORY", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.0)),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _miniStat("Avail", stats['available'].toString(), const Color(0xFF10B981), const Color(0xFFD1FAE5)),
                                  _miniStat("Occ", stats['occupied'].toString(), const Color(0xFFF59E0B), const Color(0xFFFEF3C7)),
                                  _miniStat("Dirty", stats['dirty'].toString(), const Color(0xFFF97316), const Color(0xFFFFEDD5)),
                                  _miniStat("Maint", stats['maintenance'].toString(), const Color(0xFFE11D48), const Color(0xFFFFE4E6)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Super Modern Actions Row
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEFF6FF), // Soft blue bg
                                  foregroundColor: const Color(0xFF2563EB), // Deep blue text
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                                ),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomTypeDashboard(hotelId: widget.hotelId, roomTypeId: room.id))).then((_) => _fetchInventoryData()),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text("Manage Details", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 13)),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.arrow_forward_rounded, size: 16),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Modern Edit Button
                            Container(
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : const Color(0xFFF8FAFC), 
                                border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)), 
                                borderRadius: BorderRadius.circular(16)
                              ),
                              child: IconButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditRoomPage(hotelId: widget.hotelId, roomId: room.id))).then((_) => _fetchInventoryData()),
                                icon: const Icon(Icons.edit_rounded, color: Color(0xFF64748B), size: 20),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Modern Delete Button
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1F2), // rose-50
                                border: Border.all(color: const Color(0xFFFFE4E6)), // rose-100
                                borderRadius: BorderRadius.circular(16)
                              ),
                              child: IconButton(
                                onPressed: () => _deleteRoomType(room.id),
                                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE11D48), size: 20), // rose-600
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  )
                ],
              ),
            );
          },
          childCount: _roomTypes.length,
        ),
      ),
    );
  }

  Widget _miniStat(String label, String val, Color color, Color bg) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Text(val, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
        ),
        const SizedBox(height: 4),
        Text(label, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: const Color(0xFF64748B))),
      ],
    );
  }

  // ==========================================================================
  // TAB 2: PHYSICAL ROOMS VIEW
  // ==========================================================================
  Widget _buildPhysicalRoomsTab(Color cardColor, Color textColor, bool isDark) {
    final filteredRooms = _physicalRooms.where((r) {
      if (_searchQuery.isEmpty) return true;
      return r.roomNumber.toLowerCase().contains(_searchQuery) || r.roomTypeName.toLowerCase().contains(_searchQuery);
    }).toList();

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            // Search Bar
            Container(
              decoration: BoxDecoration(
                color: cardColor, borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
                style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: "Search room number or type...",
                  hintStyle: GoogleFonts.poppins(color: const Color(0xFF94A3B8)),
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF2563EB)),
                  border: InputBorder.none, contentPadding: const EdgeInsets.all(20),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // List
            if (filteredRooms.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(child: Text("No physical rooms match your search.", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w600))),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: cardColor, borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                  boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))]
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredRooms.length,
                  separatorBuilder: (context, i) => Divider(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9), height: 1),
                  itemBuilder: (context, i) {
                    final pr = filteredRooms[i];
                    final isActive = pr.operationalStatus == 'active';
                    final isClean = pr.housekeepingStatus == 'clean' || pr.housekeepingStatus == 'inspected';
                    
                    return InkWell(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PhysicalRoomDashboard(hotelId: widget.hotelId, room: pr))).then((_) => _fetchInventoryData()),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Row(
                          children: [
                            Container(
                              width: 56, height: 56,
                              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                              child: Center(child: Text("#${pr.roomNumber}", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)))),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(pr.roomTypeName, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF2563EB))),
                                  const SizedBox(height: 4),
                                  Text("Floor ${pr.floor.isEmpty ? '—' : pr.floor} • Wing ${pr.building.isEmpty ? '—' : pr.building}", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: isActive ? const Color(0xFFD1FAE5) : const Color(0xFFFFE4E6), borderRadius: BorderRadius.circular(8)),
                                  child: Text(pr.operationalStatus.replaceAll('_', ' ').toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: isActive ? const Color(0xFF065F46) : const Color(0xFF9F1239))),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: isClean ? const Color(0xFFCCFBF1) : const Color(0xFFFFEDD5), borderRadius: BorderRadius.circular(8)),
                                  child: Text(pr.housekeepingStatus.toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: isClean ? const Color(0xFF115E59) : const Color(0xFF9A3412))),
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 3: AVAILABILITY MATRIX (7-DAY CALENDAR)
  // ==========================================================================
  Widget _buildAvailabilityTab(Color cardColor, Color textColor, bool isDark) {
    if (_roomTypes.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Center(child: Text("Add Room Types to view availability.", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w600))),
        ),
      );
    }

    final dates = List.generate(7, (i) => _calendarStartDate.add(Duration(days: i)));

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          decoration: BoxDecoration(
            color: cardColor, borderRadius: BorderRadius.circular(32),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
            boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 24, offset: const Offset(0, 10))]
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("7-Day Forecast", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
                    Row(
                      children: [
                        _legendDot("Avail", const Color(0xFF10B981)), const SizedBox(width: 12),
                        _legendDot("Limit", const Color(0xFFF59E0B)), const SizedBox(width: 12),
                        _legendDot("Sold", const Color(0xFFE11D48)),
                      ],
                    )
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: DataTable(
                  horizontalMargin: 24,
                  columnSpacing: 24,
                  headingRowHeight: 70,
                  dataRowMaxHeight: 80,
                  dataRowMinHeight: 80,
                  dividerThickness: 1,
                  columns: [
                    DataColumn(label: Text("Room Category", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.0))),
                    ...dates.map((d) => DataColumn(
                      label: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(DateFormat('EEE').format(d).toUpperCase(), style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                          Text(DateFormat('MMM dd').format(d), style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                        ],
                      )
                    )).toList()
                  ],
                  rows: _roomTypes.map((rt) {
                    final linkedRooms = _physicalRooms.where((p) => p.roomTypeId == rt.id).toList();
                    final total = linkedRooms.length;
                    final maint = linkedRooms.where((p) => p.operationalStatus != 'active').length;

                    return DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(rt.roomTypeName, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w900, color: textColor)),
                              Text("Total: $total units", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8))),
                            ],
                          )
                        ),
                        ...dates.map((d) {
                          // Calc occupied for this specific day
                          int occCount = 0;
                          final dateCompare = DateTime(d.year, d.month, d.day);
                          
                          for (var b in _bookings) {
                            if (!['checked-in', 'confirmed'].contains(b['status'])) continue;
                            
                            bool isThisRoom = b['roomId'] == rt.id || linkedRooms.any((pr) => b['physicalRoomId'] == pr.id || b['assignedRoomNumber'] == pr.roomNumber);
                            if (isThisRoom) {
                              final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
                              final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
                              if (cIn != null && cOut != null) {
                                final inNorm = DateTime(cIn.year, cIn.month, cIn.day);
                                final outNorm = DateTime(cOut.year, cOut.month, cOut.day);
                                if ((dateCompare.isAtSameMomentAs(inNorm) || dateCompare.isAfter(inNorm)) && dateCompare.isBefore(outNorm)) {
                                  occCount++;
                                }
                              }
                            }
                          }
                          final avail = (total - maint - occCount).clamp(0, total);
                          final isSoldOut = avail == 0;
                          final isLimit = avail > 0 && avail <= 2;
                          
                          Color cellColor = const Color(0xFF10B981); // Green
                          Color cellBg = const Color(0xFFD1FAE5);
                          if (isSoldOut) { cellColor = const Color(0xFFE11D48); cellBg = const Color(0xFFFFE4E6); }
                          else if (isLimit) { cellColor = const Color(0xFFF59E0B); cellBg = const Color(0xFFFEF3C7); }

                          return DataCell(
                            Center(
                              child: Container(
                                width: 44, height: 44,
                                decoration: BoxDecoration(color: cellBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: cellColor.withOpacity(0.3))),
                                child: Center(child: Text(avail.toString(), style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: cellColor))),
                              ),
                            )
                          );
                        }).toList()
                      ]
                    );
                  }).toList(),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendDot(String text, Color color) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(text, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w800, color: const Color(0xFF64748B))),
      ],
    );
  }
}
// ============================================================================
// 2. ROOM TYPE DASHBOARD (Modern Detail View)
// ============================================================================
class RoomTypeDashboard extends StatefulWidget {
  final String hotelId;
  final String roomTypeId;

  const RoomTypeDashboard({super.key, required this.hotelId, required this.roomTypeId});

  @override
  State<RoomTypeDashboard> createState() => _RoomTypeDashboardState();
}

class _RoomTypeDashboardState extends State<RoomTypeDashboard> {
  bool _isLoading = true;
  Map<String, dynamic>? _roomData;
  Room? _room;
  List<PhysicalRoom> _linkedRooms = [];
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final api = HotelApiService();
      
      // 1. Fetch Room Type Details
      final roomRes = await api.getRoomById(widget.roomTypeId);
      if (roomRes.isSuccess && roomRes.data != null) {
        _roomData = roomRes.data!;
        _room = Room.fromFirestore(FakeDocumentSnapshot(_roomData!));
      }

      // 2. Fetch Physical Rooms
      final prRes = await api.getPhysicalRooms(hotelId: widget.hotelId);
      if (prRes.isSuccess && prRes.data != null) {
        _linkedRooms = prRes.data!.map((d) {
          final map = Map<String, dynamic>.from(d);
          if (map['createdAt'] != null) map['createdAt'] = Timestamp.fromDate(DateTime.parse(map['createdAt'].toString()));
          if (map['updatedAt'] != null) map['updatedAt'] = Timestamp.fromDate(DateTime.parse(map['updatedAt'].toString()));
          return PhysicalRoom.fromFirestore(FakeDocumentSnapshot(map));
        }).where((pr) => pr.roomTypeId == widget.roomTypeId).toList();
      }

      // 3. Fetch Bookings
      final bkRes = await api.getBookings(hotelId: widget.hotelId);
      if (bkRes.isSuccess && bkRes.data != null) {
        _bookings = bkRes.data!.map((b) {
          final map = Map<String, dynamic>.from(b);
          final cInStr = map['checkIn'] ?? map['checkInDate']?.toString();
          final cOutStr = map['checkOut'] ?? map['checkOutDate']?.toString();
          if (cInStr != null) map['checkInDate'] = Timestamp.fromDate(DateTime.parse(cInStr));
          if (cOutStr != null) map['checkOutDate'] = Timestamp.fromDate(DateTime.parse(cOutStr));
          return map;
        }).toList();
      }
    } catch (e) {
      debugPrint("Dashboard error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openManualBooking(DateTime date) {
    if (_roomData == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ManualBookingForm(
          hotelId: widget.hotelId,
          roomTypeId: widget.roomTypeId,
          roomData: _roomData!,
          checkInDate: date,
        ),
      ),
    ).then((_) => _fetchData());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: bgColor,
        body: const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB))),
      );
    }

    if (_room == null || _roomData == null) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, iconTheme: IconThemeData(color: textColor)),
        body: Center(child: Text("Error loading room data.", style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600))),
      );
    }

    // STATS CALCULATION (Web Parity)
    final total = _linkedRooms.length;
    final dirty = _linkedRooms.where((p) => p.housekeepingStatus == 'dirty').length;
    final maintenance = _linkedRooms.where((p) => p.operationalStatus != 'active').length;
    
    int occupiedCount = 0;
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);

    for (var pr in _linkedRooms) {
      bool isOccupied = _bookings.any((b) {
        if (!['confirmed', 'checked-in'].contains(b['status'])) return false;
        bool matchesRoom = b['physicalRoomId'] == pr.id || b['assignedRoomNumber'] == pr.roomNumber;
        if (!matchesRoom) return false;
        final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
        final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
        if (cIn == null || cOut == null) return false;
        final normIn = DateTime(cIn.year, cIn.month, cIn.day);
        final normOut = DateTime(cOut.year, cOut.month, cOut.day);
        return (todayNorm.isAtSameMomentAs(normIn) || todayNorm.isAfter(normIn)) && todayNorm.isBefore(normOut);
      });
      if (isOccupied) occupiedCount++;
    }
    final availableCount = (total - occupiedCount - maintenance).clamp(0, total);

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // --- HERO HEADER ---
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: bgColor,
            iconTheme: IconThemeData(color: isDark ? Colors.white : const Color(0xFF0F172A)),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Container(
                  decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
                  child: IconButton(
                    icon: const Icon(Icons.edit_rounded, color: Color(0xFF475569)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditRoomPage(hotelId: widget.hotelId, roomId: widget.roomTypeId))).then((_) => _fetchData()),
                  ),
                ),
              )
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  _room!.images.isNotEmpty
                      ? CachedNetworkImage(imageUrl: _room!.images.first, fit: BoxFit.cover)
                      : Container(color: const Color(0xFFE2E8F0), child: const Icon(Icons.bed_rounded, size: 80, color: Color(0xFFCBD5E1))),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        colors: [Colors.black.withOpacity(0.1), Colors.black.withOpacity(0.8)],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 24, left: 24, right: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xFF10B981), borderRadius: BorderRadius.circular(8)),
                              child: Text("PUBLISHED", style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.0)),
                            ),
                            const SizedBox(width: 8),
                            Text("\$${_room!.activePrice.toInt()} / night", style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(_room!.roomTypeName, style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1, letterSpacing: -0.5)),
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
                  // 1. INVENTORY OVERVIEW
                  Text("INVENTORY OVERVIEW", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _kpiBox("Total Units", total.toString(), textColor, const Color(0xFFF1F5F9), isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _kpiBox("Available", availableCount.toString(), const Color(0xFF10B981), const Color(0xFFECFDF5), isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _kpiBox("Occupied", occupiedCount.toString(), const Color(0xFF4F46E5), const Color(0xFFEEF2FF), isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _kpiBox("Dirty", dirty.toString(), const Color(0xFFF97316), const Color(0xFFFFEDD5), isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _kpiBox("Maint", maintenance.toString(), const Color(0xFFE11D48), const Color(0xFFFFE4E6), isDark)),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // 2. ROOM DETAILS
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: cardColor, borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                      boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Room Details", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
                        const SizedBox(height: 16),
                        _detailRow("Maximum Guests", _room!.maxOccupancy, textColor),
                        _detailRow("Adults", _roomData!['adults']?.toString() ?? '2', textColor),
                        _detailRow("Children", _roomData!['children']?.toString() ?? '0', textColor),
                        _detailRow("Bed Type", _roomData!['beds'] != null && _roomData!['beds'].isNotEmpty ? _roomData!['beds'][0]['type'] : 'Standard', textColor),
                        _detailRow("Room Size", "${_roomData!['roomSize'] ?? '--'} m²", textColor, isLast: true),
                        const SizedBox(height: 24),
                        Text("Description", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w800, color: textColor)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
                          child: Text(_roomData!['description'] ?? 'No description provided.', style: GoogleFonts.poppins(fontSize: 13, color: const Color(0xFF64748B), fontWeight: FontWeight.w500)),
                        )
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 3. PHYSICAL ROOMS HEADER & LIST
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Physical Rooms — $total", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: textColor)),
                      Row(
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(backgroundColor: const Color(0xFFEEF2FF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                            onPressed: () => _openManualBooking(DateTime.now()),
                            icon: const Icon(Icons.person_add_rounded, color: Color(0xFF4F46E5), size: 16),
                            label: Text("Manual Booking", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: const Color(0xFF4F46E5), fontSize: 12)),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            style: TextButton.styleFrom(backgroundColor: const Color(0xFFEFF6FF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditPhysicalRoomScreen(hotelId: widget.hotelId))).then((_) => _fetchData()),
                            icon: const Icon(Icons.add_rounded, color: Color(0xFF2563EB), size: 16),
                            label: Text("Add Room", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: const Color(0xFF2563EB), fontSize: 12)),
                          ),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (_linkedRooms.isEmpty)
                    Container(
                      width: double.infinity, padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
                      child: Column(
                        children: [
                          const Icon(Icons.door_front_door_rounded, size: 40, color: Color(0xFFCBD5E1)),
                          const SizedBox(height: 12),
                          Text("No physical rooms linked yet.", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: cardColor, borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                        boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)))),
                            child: Row(
                              children: [
                                Expanded(flex: 2, child: Text("ROOM", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8)))),
                                Expanded(flex: 2, child: Text("STATUS", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8)))),
                                Expanded(flex: 2, child: Text("HOUSEKEEPING", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8)))),
                                const SizedBox(width: 40),
                              ],
                            ),
                          ),
                          ..._linkedRooms.map((pr) {
                            final isActive = pr.operationalStatus == 'active';
                            final isClean = pr.housekeepingStatus == 'clean' || pr.housekeepingStatus == 'inspected';
                            
                            bool isOcc = _bookings.any((b) {
                              if (!['confirmed', 'checked-in'].contains(b['status'])) return false;
                              if (b['physicalRoomId'] != pr.id && b['assignedRoomNumber'] != pr.roomNumber) return false;
                              final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
                              final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
                              if (cIn == null || cOut == null) return false;
                              final normIn = DateTime(cIn.year, cIn.month, cIn.day);
                              final normOut = DateTime(cOut.year, cOut.month, cOut.day);
                              return (todayNorm.isAtSameMomentAs(normIn) || todayNorm.isAfter(normIn)) && todayNorm.isBefore(normOut);
                            });

                            String statusTxt = 'Available';
                            Color statusCol = const Color(0xFF10B981);
                            Color statusBg = const Color(0xFFD1FAE5);
                            if (!isActive) { statusTxt = 'Maint'; statusCol = const Color(0xFFE11D48); statusBg = const Color(0xFFFFE4E6); }
                            else if (isOcc) { statusTxt = 'Occupied'; statusCol = const Color(0xFF4F46E5); statusBg = const Color(0xFFEEF2FF); }

                            return InkWell(
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PhysicalRoomDashboard(hotelId: widget.hotelId, room: pr))).then((_) => _fetchData()),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9)))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: Row(
                                        children: [
                                          Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.door_front_door_rounded, size: 14, color: Color(0xFF94A3B8))),
                                          const SizedBox(width: 8),
                                          Text(pr.roomNumber, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w900, color: textColor)),
                                        ],
                                      ),
                                    ),
                                    Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(6)), child: Text(statusTxt.toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: statusCol))))),
                                    Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: isClean ? const Color(0xFFCCFBF1) : const Color(0xFFFFEDD5), borderRadius: BorderRadius.circular(6)), child: Text(pr.housekeepingStatus.toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: isClean ? const Color(0xFF115E59) : const Color(0xFF9A3412)))))),
                                    const Icon(Icons.chevron_right_rounded, color: Color(0xFFCBD5E1), size: 20),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  const SizedBox(height: 32),

                  // 4. 7-DAY LIVE AVAILABILITY CALENDAR
                  Text("7-DAY LIVE AVAILABILITY", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
                  const SizedBox(height: 4),
                  Text("Click any green available date to instantly open manual booking for this room type.", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 110,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: 7,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final date = DateTime.now().add(Duration(days: index));
                        final normalizedDate = DateTime(date.year, date.month, date.day);

                        int occForDay = 0;
                        for (var pr in _linkedRooms) {
                          bool isOccupied = _bookings.any((b) {
                            if (!['confirmed', 'checked-in'].contains(b['status'])) return false;
                            bool matchesRoom = b['physicalRoomId'] == pr.id || b['assignedRoomNumber'] == pr.roomNumber;
                            if (!matchesRoom) return false;
                            final cIn = (b['checkInDate'] as Timestamp?)?.toDate();
                            final cOut = (b['checkOutDate'] as Timestamp?)?.toDate();
                            if (cIn == null || cOut == null) return false;
                            final normIn = DateTime(cIn.year, cIn.month, cIn.day);
                            final normOut = DateTime(cOut.year, cOut.month, cOut.day);
                            return (normalizedDate.isAtSameMomentAs(normIn) || normalizedDate.isAfter(normIn)) && normalizedDate.isBefore(normOut);
                          });
                          if (isOccupied) occForDay++;
                        }

                        final availForDay = (total - maintenance - occForDay).clamp(0, total);
                        final isSoldOut = availForDay == 0;

                        Color textColor = const Color(0xFF047857); // emerald-700
                        Color bgColor = const Color(0xFFD1FAE5); // emerald-100
                        Color borderColor = const Color(0xFFA7F3D0); // emerald-200

                        if (isSoldOut) {
                          textColor = const Color(0xFFBE123C); // rose-700
                          bgColor = const Color(0xFFFFE4E6); // rose-100
                          borderColor = const Color(0xFFFECDD3); // rose-200
                        }

                        return InkWell(
                          onTap: isSoldOut ? null : () => _openManualBooking(normalizedDate),
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            width: 85,
                            decoration: BoxDecoration(
                              color: isDark ? textColor.withOpacity(0.1) : bgColor,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: isDark ? textColor.withOpacity(0.3) : borderColor),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(DateFormat('EEE').format(date).toUpperCase(), style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w900, color: textColor)),
                                const SizedBox(height: 2),
                                Text(DateFormat('dd').format(date), style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: textColor, height: 1.1)),
                                const SizedBox(height: 6),
                                Text(isSoldOut ? "SOLD OUT" : "$availForDay AVAIL", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w800, color: textColor, letterSpacing: 0.5)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String value, Color color, Color bg, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(color: isDark ? color.withOpacity(0.1) : bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.2))),
      child: Column(
        children: [
          Text(value, style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 4),
          Text(label.toUpperCase(), style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.w800, color: color.withOpacity(0.8), letterSpacing: 0.5)),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, Color textColor, {bool isLast = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: isLast ? Colors.transparent : const Color(0xFFF1F5F9)))),
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: textColor)),
            Text(value, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2.5 THE NEW PHYSICAL ROOM DASHBOARD (Modern Detail View)
// ============================================================================
class PhysicalRoomDashboard extends StatefulWidget {
  final String hotelId;
  final PhysicalRoom room;

  const PhysicalRoomDashboard({super.key, required this.hotelId, required this.room});

  @override
  State<PhysicalRoomDashboard> createState() => _PhysicalRoomDashboardState();
}

class _PhysicalRoomDashboardState extends State<PhysicalRoomDashboard> {
  late String _opStatus;
  late String _hkStatus;
  bool _isLoadingBookings = true;
  Map<String, dynamic>? _activeBooking;
  List<Map<String, dynamic>> _allRoomBookings = [];

  @override
  void initState() {
    super.initState();
    _opStatus = widget.room.operationalStatus;
    _hkStatus = widget.room.housekeepingStatus;
    _fetchActiveBooking();
  }

  Future<void> _fetchActiveBooking() async {
    final res = await HotelApiService().getBookings(hotelId: widget.hotelId);
    if (res.isSuccess && res.data != null) {
      try {
        final allForRoom = res.data!.where((b) => 
          b['physicalRoomId'] == widget.room.id && 
          ['confirmed', 'checked-in'].contains(b['status'])
        ).toList();

        Map<String, dynamic>? active;
        final today = DateTime.now();
        final todayNorm = DateTime(today.year, today.month, today.day);

        for (var b in allForRoom) {
          final cInStr = b['checkIn'] ?? b['checkInDate']?.toString();
          final cOutStr = b['checkOut'] ?? b['checkOutDate']?.toString();
          if (cInStr != null && cOutStr != null) {
            final cIn = DateTime.parse(cInStr);
            final cOut = DateTime.parse(cOutStr);
            final normIn = DateTime(cIn.year, cIn.month, cIn.day);
            final normOut = DateTime(cOut.year, cOut.month, cOut.day);
            
            // Set the currently active guest for the "CURRENT RESERVATION" section
            if ((todayNorm.isAtSameMomentAs(normIn) || todayNorm.isAfter(normIn)) && todayNorm.isBefore(normOut)) {
              active = b;
            }
          }
        }

        if (mounted) {
          setState(() {
            _allRoomBookings = allForRoom;
            _activeBooking = active;
            _isLoadingBookings = false;
          });
        }
      } catch (e) {
        if (mounted) setState(() => _isLoadingBookings = false);
      }
    } else {
      if (mounted) setState(() => _isLoadingBookings = false);
    }
  }

  Future<void> _updateField(String field, dynamic value) async {
    // Optimistic UI Update (Instantly changes color on tap)
    setState(() {
      if (field == 'operationalStatus') _opStatus = value;
      if (field == 'housekeepingStatus') _hkStatus = value;
    });

    await HotelApiService().updatePhysicalRoom(
      physicalRoomId: widget.room.id,
      hotelId: widget.hotelId,
      updatePayload: {field: value},
    );
  }

  Future<void> _deletePhysicalRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFE4E6), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.warning_rounded, color: Color(0xFFE11D48)),
            ),
            const SizedBox(width: 12),
            Text("Delete Unit", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 20)),
          ],
        ),
        content: Text("Are you sure you want to permanently delete Room ${widget.room.roomNumber}? This cannot be undone.", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w600, fontSize: 14)),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text("Cancel", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text("Delete Unit", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await HotelApiService().deletePhysicalRoom(widget.room.id, widget.hotelId);
        if (mounted) Navigator.pop(context); // Go back to inventory screen
      } catch (e) {
        debugPrint("Delete error: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFFFFF1F2), shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFE4E6))),
              child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE11D48), size: 20)
            ),
            onPressed: _deletePhysicalRoom,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE2E8F0))),
                child: const Icon(Icons.edit_rounded, color: Color(0xFF475569), size: 20)
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditPhysicalRoomScreen(hotelId: widget.hotelId, existingRoom: widget.room))),
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  width: 64, height: 64,
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFDBEAFE))),
                  child: Center(child: Text("#${widget.room.roomNumber}", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: const Color(0xFF2563EB)))),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Room ${widget.room.roomNumber}", style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w900, color: textColor, height: 1.1, letterSpacing: -0.5)),
                    const SizedBox(height: 4),
                    Text(widget.room.roomTypeName, style: GoogleFonts.poppins(fontSize: 14, color: const Color(0xFF64748B), fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),

            // 4-GRID STATUS AREA
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              childAspectRatio: 1.6,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _gridPanel("Status", _opStatus.replaceAll('_', ' ').toUpperCase(), _opStatus == 'active' ? const Color(0xFF10B981) : const Color(0xFFE11D48), _opStatus == 'active' ? const Color(0xFFD1FAE5) : const Color(0xFFFFE4E6), cardColor, isDark),
                _gridPanel("Housekeeping", _hkStatus.toUpperCase(), ['clean', 'inspected'].contains(_hkStatus) ? const Color(0xFF0D9488) : const Color(0xFFEA580C), ['clean', 'inspected'].contains(_hkStatus) ? const Color(0xFFCCFBF1) : const Color(0xFFFFEDD5), cardColor, isDark),
                _gridPanel("Floor", widget.room.floor.isEmpty ? '—' : widget.room.floor, textColor, isDark ? Colors.white10 : const Color(0xFFF1F5F9), cardColor, isDark, isTextOnly: true),
                _gridPanel("Building/Wing", widget.room.building.isEmpty ? '—' : widget.room.building, textColor, isDark ? Colors.white10 : const Color(0xFFF1F5F9), cardColor, isDark, isTextOnly: true),
              ],
            ),
            const SizedBox(height: 32),

            // 7-DAY LIVE AVAILABILITY
            Text("7-DAY LIVE AVAILABILITY", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
            const SizedBox(height: 4),
            Text("Visual timeline of this room's occupancy status.", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
            const SizedBox(height: 12),
            if (_isLoadingBookings)
              const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
            else
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: 7,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final date = DateTime.now().add(Duration(days: index));
                    final normalizedDate = DateTime(date.year, date.month, date.day);

                    String status = 'AVAILABLE';
                    if (_opStatus != 'active') {
                      status = 'MAINTENANCE';
                    } else {
                      for (var b in _allRoomBookings) {
                        final cInStr = b['checkIn'] ?? b['checkInDate']?.toString();
                        final cOutStr = b['checkOut'] ?? b['checkOutDate']?.toString();
                        if (cInStr != null && cOutStr != null) {
                          final cIn = DateTime.parse(cInStr);
                          final cOut = DateTime.parse(cOutStr);
                          final normIn = DateTime(cIn.year, cIn.month, cIn.day);
                          final normOut = DateTime(cOut.year, cOut.month, cOut.day);
                          
                          if ((normalizedDate.isAtSameMomentAs(normIn) || normalizedDate.isAfter(normIn)) && normalizedDate.isBefore(normOut)) {
                            status = 'OCCUPIED';
                            break;
                          }
                        }
                      }
                    }

                    Color textColor = const Color(0xFF047857); // emerald-700
                    Color bgColor = const Color(0xFFD1FAE5); // emerald-100
                    Color borderColor = const Color(0xFFA7F3D0); // emerald-200

                    if (status == 'OCCUPIED') {
                      textColor = const Color(0xFFBE123C); // rose-700
                      bgColor = const Color(0xFFFFE4E6); // rose-100
                      borderColor = const Color(0xFFFECDD3); // rose-200
                    } else if (status == 'MAINTENANCE') {
                      textColor = const Color(0xFF64748B); // slate-500
                      bgColor = const Color(0xFFF1F5F9); // slate-100
                      borderColor = const Color(0xFFE2E8F0); // slate-200
                    }

                    return Container(
                      width: 85,
                      decoration: BoxDecoration(
                        color: isDark ? textColor.withOpacity(0.1) : bgColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: isDark ? textColor.withOpacity(0.3) : borderColor),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(DateFormat('EEE').format(date).toUpperCase(), style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w900, color: textColor)),
                          const SizedBox(height: 2),
                          Text(DateFormat('dd').format(date), style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: textColor, height: 1.1)),
                          const SizedBox(height: 6),
                          Text(status, style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w800, color: textColor, letterSpacing: 0.5)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 32),

            // CURRENT RESERVATION
            Text("CURRENT RESERVATION", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
            const SizedBox(height: 12),
            if (_isLoadingBookings)
              const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
            else if (_activeBooking == null)
              Container(
                width: double.infinity, padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
                child: Row(
                  children: [
                    const Icon(Icons.event_available_rounded, color: Color(0xFF94A3B8), size: 28),
                    const SizedBox(width: 16),
                    Text("No Active Guest", style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 16, color: const Color(0xFF64748B))),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity, padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFDBEAFE))),
                child: Row(
                  children: [
                    Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(color: Color(0xFF2563EB), shape: BoxShape.circle), child: const Icon(Icons.person_rounded, color: Colors.white, size: 24)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_activeBooking!['guestName'] ?? 'Guest', style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 18, color: const Color(0xFF0F172A))),
                          const SizedBox(height: 4),
                          Text("${DateFormat('MMM dd').format(DateTime.parse(_activeBooking!['checkIn'] ?? _activeBooking!['checkInDate'].toString()))} → ${DateFormat('MMM dd').format(DateTime.parse(_activeBooking!['checkOut'] ?? _activeBooking!['checkOutDate'].toString()))}", style: GoogleFonts.poppins(color: const Color(0xFF2563EB), fontWeight: FontWeight.w700, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 32),

            // INTERNAL NOTES
            Text("INTERNAL NOTES", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity, padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFFEF3C7))),
              child: Text(widget.room.notes.isNotEmpty ? widget.room.notes : 'No internal notes provided for this unit.', style: GoogleFonts.poppins(fontSize: 13, color: const Color(0xFF92400E), fontWeight: FontWeight.w500)),
            ),
            const SizedBox(height: 32),

            // QUICK ACTIONS
            Text("QUICK ACTIONS", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 1.2)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _actionBtn(
                    label: ['clean', 'inspected'].contains(_hkStatus) ? "Mark as Dirty" : "Mark as Clean",
                    isActive: ['clean', 'inspected'].contains(_hkStatus),
                    onTap: () => _updateField('housekeepingStatus', ['clean', 'inspected'].contains(_hkStatus) ? 'dirty' : 'clean'),
                    activeColor: const Color(0xFFEA580C), activeBg: const Color(0xFFFFEDD5),
                    inactiveColor: const Color(0xFF0D9488), inactiveBg: const Color(0xFFCCFBF1)
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _actionBtn(
                    label: _opStatus == 'active' ? "Set Out of Order" : "Set as Active",
                    isActive: _opStatus == 'active',
                    onTap: () => _updateField('operationalStatus', _opStatus == 'active' ? 'out_of_order' : 'active'),
                    activeColor: const Color(0xFFE11D48), activeBg: const Color(0xFFFFE4E6),
                    inactiveColor: const Color(0xFF10B981), inactiveBg: const Color(0xFFD1FAE5)
                  ),
                ),
              ],
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  Widget _gridPanel(String label, String value, Color color, Color bg, Color cardColor, bool isDark, {bool isTextOnly = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(20), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label.toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 0.5)),
          const SizedBox(height: 8),
          isTextOnly 
            ? Text(value, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: color))
            : Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)), child: Text(value, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: color))),
        ],
      ),
    );
  }

  Widget _actionBtn({required String label, required bool isActive, required VoidCallback onTap, required Color activeColor, required Color activeBg, required Color inactiveColor, required Color inactiveBg}) {
    final color = isActive ? activeColor : inactiveColor;
    final bg = isActive ? activeBg : inactiveBg;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))),
        child: Center(child: Text(label, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w900, color: color))),
      ),
    );
  }
}

// ============================================================================
// 3. SMART CALENDAR POPUP MODAL (Modern Calendar & UI)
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

  void _handleDateTap(DateTime date, Map<String, dynamic>? existingBooking) {
    if (existingBooking != null) {
      _openExistingBookingModal(existingBooking);
    } else {
      setState(() => _selectedDate = date);
    }
  }

  void _openExistingBookingModal(Map<String, dynamic> bookingDoc) {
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
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
              width: 60, height: 6,
              decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 24),
          Text("Inventory Master Calendar", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
          
          // LEGEND
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              decoration: BoxDecoration(
                color: cardColor, borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _legendItem(const Color(0xFF10B981), "Available"),
                  _legendItem(const Color(0xFFF59E0B), "Limited"),
                  _legendItem(const Color(0xFFE11D48), "Sold Out"),
                  _legendItem(const Color(0xFF64748B), "Maint."),
                ],
              ),
            ),
          ),

          Expanded(
            child: FutureBuilder(
              future: Future.wait([
                HotelApiService().getPhysicalRooms(hotelId: widget.hotelId, roomTypeId: widget.roomTypeId),
                HotelApiService().getBookings(hotelId: widget.hotelId)
              ]),
              builder: (context, AsyncSnapshot<List<dynamic>> snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)));
                }

                final prRes = snapshot.data?[0] as ApiResponse<List<Map<String, dynamic>>>?;
                final bkRes = snapshot.data?[1] as ApiResponse<List<Map<String, dynamic>>>?;

                final physicalRooms = prRes?.data ?? [];
                final int baseCapacity = physicalRooms.isNotEmpty ? physicalRooms.length : (widget.roomData['numberOfRooms'] ?? 1);

                final allBookings = bkRes?.data ?? [];
                final bookings = allBookings.where((b) => 
                  b['roomId'] == widget.roomTypeId && 
                  ['pending', 'confirmed', 'checked-in'].contains((b['status'] ?? '').toString().toLowerCase())
                ).toList();

                final today = DateTime.now();
                final Map<DateTime, Map<String, dynamic>> precomputedBookings = {};

                for (var data in bookings) {
                  final cInStr = data['checkIn'] ?? data['checkInDate']?.toString();
                  final cOutStr = data['checkOut'] ?? data['checkOutDate']?.toString();

                  if (cInStr != null && cOutStr != null) {
                    final checkIn = DateTime.parse(cInStr);
                    final checkOut = DateTime.parse(cOutStr);
                    final start = DateTime(checkIn.year, checkIn.month, checkIn.day);
                    final end = DateTime(checkOut.year, checkOut.month, checkOut.day);

                    for (var d = start; d.isBefore(end) || d.isAtSameMomentAs(end); d = d.add(const Duration(days: 1))) {
                      precomputedBookings[DateTime(d.year, d.month, d.day)] = data;
                    }
                  }
                }

                return GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.8
                  ),
                  itemCount: 42, // 6 Weeks
                  itemBuilder: (context, index) {
                    final date = today.add(Duration(days: index));
                    final normalizedDate = DateTime(date.year, date.month, date.day);

                    int roomsInMaintenanceToday = 0;
                    for (var prData in physicalRooms) {
                      if (prData['operationalStatus'] != 'active') roomsInMaintenanceToday++;
                    }

                    final int trueCapacity = baseCapacity - roomsInMaintenanceToday;
                    int bookedCount = 0;
                    for(var data in bookings) {
                       final cInStr = data['checkIn'] ?? data['checkInDate']?.toString();
                       final cOutStr = data['checkOut'] ?? data['checkOutDate']?.toString();
                       if(cInStr != null && cOutStr != null) {
                         final cIn = DateTime.parse(cInStr);
                         final cOut = DateTime.parse(cOutStr);
                         final normIn = DateTime(cIn.year, cIn.month, cIn.day);
                         final normOut = DateTime(cOut.year, cOut.month, cOut.day);
                         
                         if((normalizedDate.isAtSameMomentAs(normIn) || normalizedDate.isAfter(normIn)) && normalizedDate.isBefore(normOut)) {
                           bookedCount++;
                         }
                       }
                    }

                    Color color = const Color(0xFF10B981); 
                    if (trueCapacity <= 0) { color = const Color(0xFF64748B); } 
                    else if (bookedCount >= trueCapacity) { color = const Color(0xFFE11D48); } 
                    else if (bookedCount > 0) { color = const Color(0xFFF59E0B); }

                    final existingBooking = precomputedBookings[normalizedDate];
                    final isSelected = _selectedDate != null && _selectedDate!.day == date.day && _selectedDate!.month == date.month;

                    return GestureDetector(
                      onTap: () {
                         if (trueCapacity <= 0 && existingBooking == null) return;
                         _handleDateTap(date, existingBooking);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: isSelected ? color : (isDark ? color.withOpacity(0.15) : Colors.white),
                          border: Border.all(color: isSelected ? color : color.withOpacity(0.3), width: isSelected ? 2 : 1),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [if(isSelected) BoxShadow(color: color.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4))]
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(DateFormat('EEE').format(date).toUpperCase(), style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, color: isSelected ? Colors.white : color)),
                            Text(DateFormat('dd').format(date), style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: isSelected ? Colors.white : color)),
                          ],
                        ),
                      ),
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
              color: cardColor, 
              borderRadius: const BorderRadius.vertical(top: Radius.circular(36)), 
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 24, offset: const Offset(0, -10))]
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity, height: 64,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedDate == null ? (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)) : const Color(0xFF2563EB),
                      foregroundColor: _selectedDate == null ? const Color(0xFF94A3B8) : Colors.white,
                      elevation: _selectedDate == null ? 0 : 8,
                      shadowColor: const Color(0xFF2563EB).withOpacity(0.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                  onPressed: _selectedDate == null ? null : _openManualBookingForm,
                  child: Text(
                      _selectedDate == null ? "Select a Green Date" : "BOOK FOR ${DateFormat('MMM dd').format(_selectedDate!).toUpperCase()}",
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
        Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle), child: Icon(Icons.circle, color: color, size: 10)),
        const SizedBox(width: 8),
        Text(text, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF64748B))),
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

      final bookingPayload = {
        'hotelId': widget.hotelId,
        'hotelName': widget.roomData['hotelName'] ?? 'Hotel',
        'roomId': widget.roomTypeId,
        'roomName': widget.roomData['roomTypeName'] ?? 'Room',
        'userName': _nameCtrl.text.trim(),
        'userPhone': _phoneCtrl.text.trim(),
        'guestName': _nameCtrl.text.trim(),
        'guestPhone': _phoneCtrl.text.trim(),
        'checkInDate': proposedCheckIn.toIso8601String(),
        'checkOutDate': proposedCheckOut.toIso8601String(),
        'adults': int.tryParse(_adultsCtrl.text) ?? 1,
        'children': int.tryParse(_childrenCtrl.text) ?? 0,
        'roomsBooked': 1,
        'totalAmount': totalAmount,
        'status': 'confirmed',
        'paymentStatus': _isPaid ? 'paid' : 'unpaid',
        'source': 'admin_manual',
        'userId': 'admin_manual',
      };

      final result = await HotelApiService().createBooking(bookingPayload);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(result.isSuccess ? "Confirmed & Secured!" : result.message),
            backgroundColor: result.isSuccess ? const Color(0xFF10B981) : const Color(0xFFE11D48)));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: const Color(0xFFE11D48)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(color: bgColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(width: 60, height: 6, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Text("Manual Reservation", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A))),
            
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(color: const Color(0xFFEFF6FF), border: Border.all(color: const Color(0xFFDBEAFE)), borderRadius: BorderRadius.circular(24)),
                      child: Row(
                        children: [
                          Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(color: Color(0xFF2563EB), shape: BoxShape.circle), child: const Icon(Icons.event_available_rounded, color: Colors.white, size: 28)),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Check-In Date", style: GoogleFonts.poppins(color: const Color(0xFF1E40AF), fontSize: 13, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(DateFormat('EEEE, MMM dd, yyyy').format(widget.checkInDate), style: GoogleFonts.poppins(color: const Color(0xFF2563EB), fontSize: 16, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    _buildModernTextField(controller: _nameCtrl, label: "Guest Full Name *", icon: Icons.person_rounded, theme: theme, isDark: isDark, validator: (v) => v!.isEmpty ? "Required" : null),
                    const SizedBox(height: 24),
                    _buildModernTextField(controller: _phoneCtrl, label: "Guest Phone *", icon: Icons.phone_rounded, theme: theme, isDark: isDark, keyboardType: TextInputType.phone, validator: (v) => v!.isEmpty ? "Required" : null),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(child: _buildModernTextField(controller: _adultsCtrl, label: "Adults *", icon: Icons.person, theme: theme, isDark: isDark, keyboardType: TextInputType.number)),
                        const SizedBox(width: 16),
                        Expanded(child: _buildModernTextField(controller: _childrenCtrl, label: "Children", icon: Icons.child_care, theme: theme, isDark: isDark, keyboardType: TextInputType.number)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildModernTextField(controller: _nightsCtrl, label: "Nights *", icon: Icons.nightlight_round, theme: theme, isDark: isDark, keyboardType: TextInputType.number, validator: (v) => v!.isEmpty ? "Required" : null),
                    const SizedBox(height: 40),
                    
                    Container(
                      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        title: Text("Payment Received", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                        subtitle: Text("Toggle ON if guest paid.", style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
                        value: _isPaid, activeColor: const Color(0xFF10B981),
                        onChanged: (val) => setState(() => _isPaid = val),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: cardColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(36)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 24, offset: const Offset(0, -8))]),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity, height: 64,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), elevation: 8, shadowColor: const Color(0xFF2563EB).withOpacity(0.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                    onPressed: _isLoading ? null : _submitBookingWithSafety,
                    child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text("CONFIRM ASSIGNMENT", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                  ),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildModernTextField({required TextEditingController controller, required String label, required IconData icon, required ThemeData theme, required bool isDark, TextInputType? keyboardType, String? Function(String?)? validator}) {
    return TextFormField(
      controller: controller, keyboardType: keyboardType,
      style: GoogleFonts.poppins(color: isDark ? Colors.white : const Color(0xFF0F172A), fontWeight: FontWeight.w700),
      decoration: InputDecoration(
          labelText: label, labelStyle: GoogleFonts.poppins(color: const Color(0xFF94A3B8), fontWeight: FontWeight.w600),
          prefixIcon: Icon(icon, color: const Color(0xFF64748B)),
          filled: true, fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE11D48))),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE11D48), width: 2)),
          contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20)),
      validator: validator,
    );
  }
}

// ============================================================================
// 5. EXISTING BOOKING MANAGER MODAL
// ============================================================================
class ExistingBookingManager extends StatelessWidget {
  final Map<String, dynamic> bookingDoc;
  final String roomTypeId;
  final String hotelId;

  const ExistingBookingManager({super.key, required this.bookingDoc, required this.roomTypeId, required this.hotelId});

  Future<void> _updateStatus(BuildContext context, String newStatus, {bool markDirty = false}) async {
    try {
      final String bookingId = bookingDoc['_id'] ?? bookingDoc['id'] ?? '';
      
      if (newStatus == 'cancelled') {
        final response = await HotelApiService().cancelBooking(bookingId, hotelId);
        if (response.isSuccess && context.mounted) {
           ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(response.message), backgroundColor: const Color(0xFF10B981)));
           Navigator.pop(context);
        }
        return;
      }

      await HotelApiService().updateBooking(bookingId: bookingId, hotelId: hotelId, updatePayload: {'status': newStatus});

      final physicalRoomId = bookingDoc['physicalRoomId'];

      if (markDirty && physicalRoomId != null) {
        await HotelApiService().updatePhysicalRoom(physicalRoomId: physicalRoomId, hotelId: hotelId, updatePayload: {'housekeepingStatus': 'dirty'});
      }

      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    final cInStr = bookingDoc['checkIn'] ?? bookingDoc['checkInDate']?.toString();
    final cOutStr = bookingDoc['checkOut'] ?? bookingDoc['checkOutDate']?.toString();

    final checkIn = cInStr != null ? DateFormat('MMM dd, yyyy').format(DateTime.parse(cInStr)) : 'N/A';
    final checkOut = cOutStr != null ? DateFormat('MMM dd, yyyy').format(DateTime.parse(cOutStr)) : 'N/A';
    final status = bookingDoc['status'] ?? 'pending';
    final String bookingId = bookingDoc['_id'] ?? bookingDoc['id'] ?? '';

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(color: bgColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(36))),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 60, height: 6, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 32),
            Text("Manage Booking", style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.w900, color: textColor)),
            const SizedBox(height: 24),
            
            // Profile Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)), boxShadow: [if(!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]),
              child: Row(
                children: [
                  Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF2563EB).withOpacity(0.1), shape: BoxShape.circle), child: const Icon(Icons.person_rounded, color: Color(0xFF2563EB), size: 32)),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bookingDoc['guestName'] ?? 'Guest', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
                        const SizedBox(height: 4),
                        Text(bookingDoc['guestPhone'] ?? 'No Phone', style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w700, fontSize: 13)),
                      ],
                    ),
                  ),
                  Text("\$${bookingDoc['totalAmount'] ?? '0'}", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: const Color(0xFF10B981), fontSize: 24)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Info Section
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
              child: Column(
                children: [
                  _infoRow("Check-In", checkIn, Icons.login_rounded, const Color(0xFF10B981), textColor),
                  Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Divider(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9))),
                  _infoRow("Check-Out", checkOut, Icons.logout_rounded, const Color(0xFFE11D48), textColor),
                  Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Divider(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9))),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: Color(0xFF94A3B8), size: 24),
                          const SizedBox(width: 12),
                          Text("Status", style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w700, fontSize: 14)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: (status == 'confirmed' || status == 'checked-in' ? const Color(0xFF2563EB) : const Color(0xFFF59E0B)).withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                        child: Text(status.toUpperCase(), style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 11, color: status == 'confirmed' || status == 'checked-in' ? const Color(0xFF2563EB) : const Color(0xFFF59E0B))),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            if (status == 'confirmed' || status == 'checked-in')
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFDBEAFE))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Room Assignment", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 14, color: const Color(0xFF1E40AF))),
                    const SizedBox(height: 12),
                    FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
                      future: HotelApiService().getPhysicalRooms(hotelId: hotelId, roomTypeId: roomTypeId),
                      builder: (context, prSnap) {
                        if (prSnap.connectionState == ConnectionState.waiting) return const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()));
                        final allRooms = prSnap.data?.data ?? [];
                        final rooms = allRooms.where((r) => r['operationalStatus'] == 'active').toList();
                        final currentRoomId = bookingDoc['physicalRoomId'];
                        final safeRoomId = (currentRoomId != null && currentRoomId.toString().isNotEmpty && rooms.any((r) => (r['_id'] ?? r['id']) == currentRoomId)) ? currentRoomId : null;

                        return Container(
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFBFDBFE))),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: safeRoomId, isExpanded: true,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              hint: Text("Assign a physical room", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF2563EB)),
                              items: rooms.map((rData) {
                                final roomId = rData['_id'] ?? rData['id'] ?? '';
                                return DropdownMenuItem<String>(
                                  value: roomId,
                                  child: Text("Room ${rData['roomNumber']} - ${(rData['housekeepingStatus'] ?? '').toString().toUpperCase()}", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) HotelApiService().updateBooking(bookingId: bookingId, hotelId: hotelId, updatePayload: {'physicalRoomId': val});
                              },
                            ),
                          ),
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
                width: double.infinity, height: 60,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => _updateStatus(context, 'checked-in'),
                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                  label: Text("MARK CHECKED-IN", style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                ),
              ),
            if (status == 'checked-in')
              SizedBox(
                width: double.infinity, height: 60,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => _updateStatus(context, 'completed', markDirty: true),
                  icon: const Icon(Icons.done_all_rounded, color: Colors.white, size: 20),
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text("CHECK-OUT GUEST", style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.5))),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity, height: 60,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE11D48), side: BorderSide(color: const Color(0xFFE11D48).withOpacity(0.5), width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () => _updateStatus(context, 'cancelled'),
                icon: const Icon(Icons.cancel_outlined, size: 20),
                label: Text("CANCEL BOOKING", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, IconData icon, Color iconColor, Color textColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Text(label, style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontWeight: FontWeight.w700, fontSize: 14)),
          ],
        ),
        Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: textColor, fontSize: 15)),
      ],
    );
  }
}

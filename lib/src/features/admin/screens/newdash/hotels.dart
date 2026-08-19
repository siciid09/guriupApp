import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
import 'package:guriup/src/features/admin/screens/newdash/edithotel1.dart';
import 'package:intl/intl.dart';

// TODO: Make sure these import paths are correct for your project
// IMPORTANT: Your 'AddHotelPage' must now add a 'createdAt' timestamp for sorting to work.
// e.g., 'createdAt': FieldValue.serverTimestamp()
import 'package:guriup/src/features/admin/screens/newdash/editroom.dart';
import 'package:guriup/src/features/admin/screens/newdash/addhotel1.dart';


// --- Data Models (for clarity and type safety) ---

class Hotel {
  final String id;
  final String name;
  final String city;
  final num price;
  final double rating;
  final String imageUrl;
  final int roomCount;
  final Map<String, dynamic> rawData;
  final Timestamp? createdAt; // Added for sorting

  Hotel({
    required this.id,
    required this.name,
    required this.city,
    required this.price,
    required this.rating,
    required this.imageUrl,
    required this.roomCount,
    required this.rawData,
    this.createdAt,
  });
}

class Room {
  final String id;
  final String name;
  final num price;
  final String imageUrl;
  final String maxOccupancy;

  Room({
    required this.id,
    required this.name,
    required this.price,
    required this.imageUrl,
    required this.maxOccupancy,
  });
}

class Booking {
  final String id;
  final String hotelName;
  final String roomName;
  final String userName;
  final Timestamp checkInDate;
  final Timestamp checkOutDate;
  final num totalAmount;
  final bool isApproved; // Added for approval feature

  Booking({
    required this.id,
    required this.hotelName,
    required this.roomName,
    required this.userName,
    required this.checkInDate,
    required this.checkOutDate,
    required this.totalAmount,
    required this.isApproved,
  });
}

// --- Main Page Widget ---

class HotelsPage extends StatelessWidget {
  const HotelsPage({super.key});

  void _showAddOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Create New",
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading:
                    const Icon(Icons.hotel_rounded, color: Color(0xFF2563EB)),
                title: Text("Add a new Hotel", style: GoogleFonts.poppins()),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AddHotelPage()));
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.king_bed_rounded,
                    color: Color(0xFF2563EB)),
                title: Text("Add a new Room", style: GoogleFonts.poppins()),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AddEditRoomPage()));
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9), // Light grey background
        appBar: AppBar(
          title: Text(
            "Hotel Management",
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1E293B),
            ),
          ),
          backgroundColor: Colors.white,
          elevation: 1,
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: primaryColor,
            indicatorWeight: 3,
            labelColor: primaryColor,
            unselectedLabelColor: Colors.grey.shade600,
            labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            unselectedLabelStyle: GoogleFonts.poppins(),
            tabs: const [
              Tab(text: "HOTELS"),
              Tab(text: "ROOMS"),
              Tab(text: "BOOKINGS"),
              Tab(text: "ANALYTICS"),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _HotelsListTab(),
            _RoomsManagementTab(),
            _BookingsListTab(),
            _HotelAnalyticsTab(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'hotels_fab', // Unique tag to prevent hero animation errors
          onPressed: () => _showAddOptions(context),
          backgroundColor: primaryColor,
          tooltip: 'Add New',
          child: const Icon(Icons.add, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}

// --- 1. HOTELS TAB (NOW STATEFUL) ---

class _HotelsListTab extends StatefulWidget {
  const _HotelsListTab();

  Map<String, dynamic>? get hotelData => null;

  String? get hotelId => null;

  @override
  State<_HotelsListTab> createState() => _HotelsListTabState();
}

class _HotelsListTabState extends State<_HotelsListTab> {
  final _searchController = TextEditingController();
  String _sortValue = 'name_asc';

  Stream<QuerySnapshot> _buildStream() {
    Query query = FirebaseFirestore.instance.collection('hotels');

    // Sorting Logic
    switch (_sortValue) {
      case 'name_asc':
        query = query.orderBy('name', descending: false);
        break;
      case 'name_desc':
        query = query.orderBy('name', descending: true);
        break;
      case 'latest':
        // NOTE: This requires a 'createdAt' field in your hotel documents.
        query = query.orderBy('createdAt', descending: true);
        break;
      case 'oldest':
        // NOTE: This requires a 'createdAt' field in your hotel documents.
        query = query.orderBy('createdAt', descending: false);
        break;
    }

    // Search Logic (chains with sorting)
    if (_searchController.text.isNotEmpty) {
      String searchTerm = _searchController.text;
      query = query
          .where('name', isGreaterThanOrEqualTo: searchTerm)
          .where('name', isLessThanOrEqualTo: '$searchTerm\uf8ff');
    }

    return query.snapshots();
  }

  Future<void> _deleteHotel(
      BuildContext context, String hotelId, String hotelName) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Deletion", style: GoogleFonts.poppins()),
        content: Text(
            "Are you sure you want to delete '$hotelName'?\n\nThis will also delete ALL associated rooms. This action cannot be undone.",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final hotelRef =
            FirebaseFirestore.instance.collection('hotels').doc(hotelId);
        final roomsSnapshot = await hotelRef.collection('rooms').get();
        final WriteBatch batch = FirebaseFirestore.instance.batch();
        for (var doc in roomsSnapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();

        await hotelRef.delete();

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Hotel and all its rooms deleted successfully."),
          backgroundColor: Colors.green,
        ));
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Error deleting hotel: $e"),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search and Filter UI
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              // Search Field
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                      hintText: 'Search hotels by name...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.zero),
                ),
              ),
              const SizedBox(width: 12),
              // Sort Dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _sortValue,
                    items: const [
                      DropdownMenuItem(value: 'name_asc', child: Text('A-Z')),
                      DropdownMenuItem(value: 'name_desc', child: Text('Z-A')),
                      DropdownMenuItem(value: 'latest', child: Text('Latest')),
                      DropdownMenuItem(value: 'oldest', child: Text('Oldest')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _sortValue = value;
                        });
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        // Hotel List
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _buildStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                    child: Text("Error: ${snapshot.error}",
                        style: GoogleFonts.poppins()));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                    child: Text("No hotels found. Add one to get started!",
                        style: GoogleFonts.poppins()));
              }

              final hotels = snapshot.data!.docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final location =
                    data['location'] as Map<String, dynamic>? ?? {};
                final images = data['images'] as List<dynamic>? ?? [];
                return Hotel(
                  id: doc.id,
                  name: data['name'] ?? 'No Name',
                  city: location['city'] ?? 'No City',
                  price: data['pricePerNight'] ?? 0,
                  rating: (data['rating'] as num? ?? 0.0).toDouble(),
                  imageUrl: images.isNotEmpty ? images.first : '',
                  roomCount: 0,
                  rawData: data,
                  createdAt: data['createdAt'],
                );
              }).toList();

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                itemCount: hotels.length,
                itemBuilder: (context, index) {
                  final hotel = hotels[index];
                  return _HotelAdminCard(
                    hotel: hotel,
                    onEdit: () {
                      Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AddEditHotelScreen(
                                hotelId: widget.hotelId,
                                hotelData: widget.hotelData,
                              ),
                            ),
                          );
                    },
                    onDelete: () => _deleteHotel(context, hotel.id, hotel.name),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// --- 2. ROOMS TAB ---

class _RoomsManagementTab extends StatefulWidget {
  const _RoomsManagementTab();

  @override
  State<_RoomsManagementTab> createState() => _RoomsManagementTabState();
}

class _RoomsManagementTabState extends State<_RoomsManagementTab> {
  String? _selectedHotelId;
  String? _selectedHotelName;

  void _selectHotel(String hotelId, String hotelName) {
    setState(() {
      _selectedHotelId = hotelId;
      _selectedHotelName = hotelName;
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedHotelId = null;
      _selectedHotelName = null;
    });
  }

  Future<void> _deleteRoom(BuildContext context, String roomId) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Deletion", style: GoogleFonts.poppins()),
        content: Text("Are you sure you want to delete this room?",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms')
          .doc(roomId)
          .delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedHotelId == null) {
      return _HotelSelectorView(onHotelSelected: _selectHotel);
    } else {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    "Rooms for $_selectedHotelName",
                    style: GoogleFonts.poppins(
                        fontSize: 18, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: _clearSelection,
                  icon: const Icon(Icons.close),
                  label: const Text("Change"),
                )
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('hotels')
                  .doc(_selectedHotelId)
                  .collection('rooms')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                      child: Text("No rooms found for this hotel.",
                          style: GoogleFonts.poppins()));
                }
                final rooms = snapshot.data!.docs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final images = data['images'] as List<dynamic>? ?? [];
                  return Room(
                    id: doc.id,
                    name: data['roomTypeName'] ?? 'No Name',
                    price: data['pricePerNight'] ?? 0,
                    imageUrl: images.isNotEmpty ? images.first : '',
                    maxOccupancy: data['maxOccupancy'] ?? '',
                  );
                }).toList();

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  itemCount: rooms.length,
                  itemBuilder: (context, index) {
                    final room = rooms[index];
                    return _RoomAdminCard(
                      room: room,
                      onEdit: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => EditRoomPage(
                                hotelId: _selectedHotelId!, roomId: room.id)));
                      },
                      onDelete: () => _deleteRoom(context, room.id),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
    }
  }
}

class _HotelSelectorView extends StatelessWidget {
  final Function(String, String) onHotelSelected;
  const _HotelSelectorView({required this.onHotelSelected});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            "Select a hotel to view its rooms",
            style:
                GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('hotels')
                .orderBy('name')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                    child: Text("No hotels available.",
                        style: GoogleFonts.poppins()));
              }
              return ListView.builder(
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final doc = snapshot.data!.docs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return ListTile(
                    title: Text(data['name'] ?? 'No Name',
                        style: GoogleFonts.poppins()),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: () => onHotelSelected(doc.id, data['name']),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// --- 3. BOOKINGS TAB (NOW STATEFUL) ---

class _BookingsListTab extends StatefulWidget {
  const _BookingsListTab();

  @override
  State<_BookingsListTab> createState() => _BookingsListTabState();
}

class _BookingsListTabState extends State<_BookingsListTab> {
  final _searchController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _buildStream() {
    Query query = FirebaseFirestore.instance
        .collection('bookings')
        .orderBy('createdAt', descending: true);

    if (_searchController.text.isNotEmpty) {
      String searchTerm = _searchController.text;
      query = query
          .where('userName', isGreaterThanOrEqualTo: searchTerm)
          .where('userName', isLessThanOrEqualTo: '$searchTerm\uf8ff');
    }

    if (_startDate != null) {
      query = query.where('checkInDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(_startDate!));
    }

    if (_endDate != null) {
      // To include the whole end day, we add 23:59:59 to the date.
      final endOfDay =
          DateTime(_endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
      query = query.where('checkInDate',
          isLessThanOrEqualTo: Timestamp.fromDate(endOfDay));
    }

    return query.snapshots();
  }

  Future<void> _selectDateRange() async {
    final initialRange = DateTimeRange(
      start: _startDate ?? DateTime.now(),
      end: _endDate ?? DateTime.now().add(const Duration(days: 7)),
    );

    final newRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5),
      initialDateRange: initialRange,
    );

    if (newRange != null) {
      setState(() {
        _startDate = newRange.start;
        _endDate = newRange.end;
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _startDate = null;
      _endDate = null;
    });
  }

  Future<void> _approveBooking(String bookingId) async {
    await FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId)
        .update({'isApproved': true});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text("Booking approved!"),
      backgroundColor: Colors.green,
    ));
  }

  Future<void> _deleteBooking(BuildContext context, String bookingId) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Deletion", style: GoogleFonts.poppins()),
        content: Text("Are you sure you want to delete this booking record?",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('bookings')
            .doc(bookingId)
            .delete();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Booking deleted successfully."),
          backgroundColor: Colors.green,
        ));
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Error deleting booking: $e"),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isFiltered = _searchController.text.isNotEmpty ||
        _startDate != null ||
        _endDate != null;

    return Column(
      children: [
        // Filter UI Section
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                    hintText: 'Search by user name...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _selectDateRange,
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Filter by Date'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  if (isFiltered) ...[
                    const SizedBox(width: 12),
                    IconButton(
                      icon: const Icon(Icons.clear, color: Colors.red),
                      onPressed: _clearFilters,
                      tooltip: 'Clear Filters',
                    )
                  ]
                ],
              ),
              if (_startDate != null && _endDate != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    'Filtering from ${DateFormat.yMd().format(_startDate!)} to ${DateFormat.yMd().format(_endDate!)}',
                    style: GoogleFonts.poppins(color: Colors.blue.shade800),
                  ),
                )
            ],
          ),
        ),
        // Bookings List
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _buildStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                    child: Text("No bookings found.",
                        style: GoogleFonts.poppins()));
              }

              final bookings = snapshot.data!.docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return Booking(
                  id: doc.id,
                  hotelName: data['hotelName'] ?? 'N/A',
                  roomName: data['roomName'] ?? 'N/A',
                  userName: data['userName'] ?? 'N/A',
                  checkInDate: data['checkInDate'] ?? Timestamp.now(),
                  checkOutDate: data['checkOutDate'] ?? Timestamp.now(),
                  totalAmount: data['totalAmount'] ?? 0,
                  isApproved: data['isApproved'] ?? false, // Handle new field
                );
              }).toList();

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: bookings.length,
                itemBuilder: (context, index) {
                  final booking = bookings[index];
                  return _BookingCard(
                    booking: booking,
                    onApprove: () => _approveBooking(booking.id),
                    onDelete: () => _deleteBooking(context, booking.id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// --- 4. ANALYTICS TAB ---

class _HotelAnalyticsTab extends StatelessWidget {
  const _HotelAnalyticsTab();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchAnalyticsData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
              child: Text("Could not load analytics. Error: ${snapshot.error}",
                  style: GoogleFonts.poppins()));
        }

        final data = snapshot.data!;
        final Map<String, int> bookingsPerHotel = data['bookingsPerHotel'];
        final Map<int, int> monthlyBookings = data['monthlyBookings'];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Overall Statistics",
                  style: GoogleFonts.poppins(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth > 600 ? 4 : 2;
                final aspectRatio = constraints.maxWidth < 400
                    ? 1.5
                    : (constraints.maxWidth < 600 ? 1.8 : 2.0);

                return GridView.count(
                  crossAxisCount: crossAxisCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: aspectRatio,
                  children: [
                    _AnalyticsStatCard(
                        title: 'Total Hotels',
                        value: data['totalHotels'].toString(),
                        icon: Icons.hotel_rounded,
                        color: const Color(0xFF2563EB)),
                    _AnalyticsStatCard(
                        title: 'Total Rooms',
                        value: data['totalRooms'].toString(),
                        icon: Icons.king_bed_rounded,
                        color: const Color(0xFF16A34A)),
                    _AnalyticsStatCard(
                        title: 'Total Bookings',
                        value: data['totalBookings'].toString(),
                        icon: Icons.bookmark_added_rounded,
                        color: const Color(0xFFD97706)),
                    _AnalyticsStatCard(
                        title: 'Avg. Rating',
                        value: (data['avgRating'] as double).toStringAsFixed(1),
                        icon: Icons.star_half_rounded,
                        color: const Color(0xFF9333EA)),
                  ],
                );
              }),
              const SizedBox(height: 24),
              _ChartCard(
                title: 'Bookings per Hotel',
                child: _HotelBookingsChart(bookingsPerHotel: bookingsPerHotel),
              ),
              const SizedBox(height: 16),
              _ChartCard(
                title: 'Monthly Bookings (This Year)',
                child: _MonthlyBookingsChart(monthlyBookings: monthlyBookings),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>> _fetchAnalyticsData() async {
    final hotelsSnapshot =
        await FirebaseFirestore.instance.collection('hotels').get();
    final bookingsSnapshot =
        await FirebaseFirestore.instance.collection('bookings').get();

    int totalHotels = hotelsSnapshot.docs.length;
    int totalRooms = 0;
    double totalRatingSum = 0;

    for (var doc in hotelsSnapshot.docs) {
      final data = doc.data();
      totalRatingSum += (data['rating'] as num? ?? 0.0).toDouble();
      final roomsSnapshot = await doc.reference.collection('rooms').get();
      totalRooms += roomsSnapshot.size;
    }

    final Map<String, int> bookingsPerHotel = {};
    final Map<int, int> monthlyBookings = {};
    final currentYear = DateTime.now().year;

    for (var doc in bookingsSnapshot.docs) {
      final data = doc.data();
      final hotelName = data['hotelName'] as String? ?? 'Unknown';
      bookingsPerHotel.update(hotelName, (value) => value + 1,
          ifAbsent: () => 1);

      final createdAt = data['createdAt'] as Timestamp?;
      if (createdAt != null && createdAt.toDate().year == currentYear) {
        final month = createdAt.toDate().month;
        monthlyBookings.update(month, (value) => value + 1, ifAbsent: () => 1);
      }
    }

    return {
      'totalHotels': totalHotels,
      'totalRooms': totalRooms,
      'totalBookings': bookingsSnapshot.size,
      'avgRating': totalHotels > 0 ? totalRatingSum / totalHotels : 0.0,
      'bookingsPerHotel': bookingsPerHotel,
      'monthlyBookings': monthlyBookings,
    };
  }
}

// --- UI WIDGETS ---

class _HotelAdminCard extends StatelessWidget {
  final Hotel hotel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _HotelAdminCard(
      {required this.hotel, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            child: CachedNetworkImage(
              imageUrl: hotel.imageUrl,
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  Container(color: Colors.grey.shade200),
              errorWidget: (context, url, error) => Container(
                  color: Colors.grey.shade200,
                  child: const Icon(Icons.business_rounded,
                      size: 50, color: Colors.grey)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hotel.name,
                    style: GoogleFonts.poppins(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.location_city,
                        size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(hotel.city, style: GoogleFonts.poppins()),
                    const Spacer(),
                    Icon(Icons.star, size: 16, color: Colors.amber.shade700),
                    const SizedBox(width: 4),
                    Text(hotel.rating.toStringAsFixed(1),
                        style:
                            GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text("Edit")),
                    const SizedBox(width: 8),
                    TextButton.icon(
                        onPressed: onDelete,
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                        label: const Text("Delete",
                            style: TextStyle(color: Colors.red))),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _RoomAdminCard extends StatelessWidget {
  final Room room;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RoomAdminCard(
      {required this.room, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: room.imageUrl,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                errorWidget: (context, url, error) => Container(
                    color: Colors.grey.shade200,
                    child:
                        const Icon(Icons.king_bed_rounded, color: Colors.grey)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.name,
                      style: GoogleFonts.poppins(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  Text("Max: ${room.maxOccupancy}",
                      style: GoogleFonts.poppins(color: Colors.grey.shade700)),
                  Text("\$${room.price.toStringAsFixed(2)} / night",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2563EB))),
                ],
              ),
            ),
            IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                tooltip: "Edit"),
            IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: "Delete"),
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onApprove;
  final VoidCallback onDelete;

  const _BookingCard(
      {required this.booking, required this.onApprove, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final bool isApproved = booking.isApproved;

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(booking.hotelName,
                      style: GoogleFonts.poppins(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isApproved
                        ? Colors.green.withOpacity(0.1)
                        : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isApproved ? "Approved" : "Pending",
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: isApproved
                          ? Colors.green.shade800
                          : Colors.orange.shade800,
                    ),
                  ),
                )
              ],
            ),
            Text(booking.roomName,
                style: GoogleFonts.poppins(
                    fontSize: 15, color: Colors.grey.shade700)),
            const Divider(height: 20),
            Text("Booked by: ${booking.userName}",
                style: GoogleFonts.poppins()),
            Text(
                "Dates: ${dateFormat.format(booking.checkInDate.toDate())} - ${dateFormat.format(booking.checkOutDate.toDate())}",
                style: GoogleFonts.poppins()),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "\$${booking.totalAmount.toStringAsFixed(2)}",
                  style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2563EB)),
                ),
                // Action Buttons
                Row(
                  children: [
                    if (!isApproved)
                      TextButton(
                        onPressed: onApprove,
                        child: const Text("Approve"),
                      ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: onDelete,
                      tooltip: 'Delete Booking',
                    )
                  ],
                )
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _AnalyticsStatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, size: 30, color: color),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: color.withOpacity(0.9),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _HotelBookingsChart extends StatelessWidget {
  final Map<String, int> bookingsPerHotel;
  const _HotelBookingsChart({required this.bookingsPerHotel});

  @override
  Widget build(BuildContext context) {
    if (bookingsPerHotel.isEmpty) {
      return Center(
          child:
              Text("No booking data available.", style: GoogleFonts.poppins()));
    }
    final sortedEntries = bookingsPerHotel.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final chartEntries = sortedEntries.take(5).toList();

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barGroups: chartEntries.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                  toY: entry.value.value.toDouble(),
                  color: const Color(0xFF2563EB),
                  width: 15,
                  borderRadius: BorderRadius.zero)
            ],
          );
        }).toList(),
        titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < chartEntries.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(chartEntries[index].key,
                        style: GoogleFonts.poppins(fontSize: 10),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  );
                }
                return const Text('');
              },
              reservedSize: 22,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthlyBookingsChart extends StatelessWidget {
  final Map<int, int> monthlyBookings;
  const _MonthlyBookingsChart({required this.monthlyBookings});

  @override
  Widget build(BuildContext context) {
    if (monthlyBookings.isEmpty) {
      return Center(
          child: Text("No booking data for this year.",
              style: GoogleFonts.poppins()));
    }
    List<FlSpot> spots = [];
    for (int i = 1; i <= 12; i++) {
      spots.add(FlSpot(i.toDouble(), (monthlyBookings[i] ?? 0).toDouble()));
    }

    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: const Color(0xFF2563EB),
            barWidth: 4,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
                show: true, color: const Color(0xFF2563EB).withOpacity(0.2)),
          )
        ],
        titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: 1,
              getTitlesWidget: (value, meta) {
                const months = [
                  'Jan',
                  'Feb',
                  'Mar',
                  'Apr',
                  'May',
                  'Jun',
                  'Jul',
                  'Aug',
                  'Sep',
                  'Oct',
                  'Nov',
                  'Dec'
                ];
                if (value.toInt() >= 1 && value.toInt() <= 12) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(months[value.toInt() - 1],
                        style: GoogleFonts.poppins(fontSize: 10)),
                  );
                }
                return const Text('');
              },
            ),
          ),
        ),
      ),
    );
  }
}

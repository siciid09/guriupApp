/*import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // Import for date formatting
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cached_network_image/cached_network_image.dart';

// Import the Hotel, Property, Room, and Booking models
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/hotelview.dart'
    show Room, Booking; // Explicitly import Room and Booking

// Import screens
import 'package:guriup/src/features/admin/screens/add_pro.dart';
import 'package:guriup/src/features/admin/screens/edit_prop.dart';
import 'package:guriup/src/features/auth/screens/wrapper.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Main entry point for the new Admin Dashboard
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();

  final List<Widget> _pages = [
    const _DashboardPage(),
    const _PropertiesPage(),
    const _HotelsPage(),
    const _UsersPage(),
    const _SettingsPage(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        children: _pages,
      ),
      bottomNavigationBar: _ModernBottomNav(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
      ),
    );
  }
}

// -------------------------------------------------
// 1. Dashboard Page
// -------------------------------------------------
class _DashboardPage extends StatelessWidget {
  const _DashboardPage();

  Future<Map<String, int>> _fetchStats() async {
    final propertiesSnapshot =
        await FirebaseFirestore.instance.collection('property').get();
    final hotelsSnapshot =
        await FirebaseFirestore.instance.collection('hotels').get();
    final usersSnapshot =
        await FirebaseFirestore.instance.collection('users').get();

    int totalProps = propertiesSnapshot.docs.length;
    int rentedCount = propertiesSnapshot.docs
        .where((doc) => doc.data()['status'] == 'rented_out')
        .length;
    int soldCount = propertiesSnapshot.docs
        .where((doc) => doc.data()['status'] == 'sold')
        .length;
    int hotelsCount = hotelsSnapshot.docs.length;
    int usersCount = usersSnapshot.docs.length;
    int agentsCount = usersSnapshot.docs.where((doc) {
      final data = doc.data();
      return (data.containsKey('role') && data['role'] == 'agent');
    }).length;

    return {
      'total': totalProps,
      'rented': rentedCount,
      'sold': soldCount,
      'hotels': hotelsCount,
      'users': usersCount,
      'agents': agentsCount,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Dashboard',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: FutureBuilder<Map<String, int>>(
        future: _fetchStats(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final stats = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            children: [
              const Text("Welcome Back, Admin!",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.2,
                children: [
                  _StatCard(
                      title: 'Total Properties',
                      value: stats['total'].toString(),
                      icon: Icons.apartment_rounded,
                      color: Colors.blue.shade400),
                  _StatCard(
                      title: 'Total Users',
                      value: stats['users'].toString(),
                      icon: Icons.group_rounded,
                      color: Colors.orange.shade400),
                  _StatCard(
                      title: 'Total Agents',
                      value: stats['agents'].toString(),
                      icon: Icons.support_agent_rounded,
                      color: Colors.green.shade400),
                  _StatCard(
                      title: 'Total Hotels',
                      value: stats['hotels'].toString(),
                      icon: Icons.hotel_rounded,
                      color: Colors.purple.shade400),
                ],
              ),
              const SizedBox(height: 24),
              const SizedBox(height: 16),
              _UserGrowthChart(),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

// -------------------------------------------------
// 2. Properties Page
// -------------------------------------------------
class _PropertiesPage extends StatelessWidget {
  const _PropertiesPage();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          title: const Text('Properties',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: const Color(0xFF4338CA),
            labelColor: const Color(0xFF4338CA),
            unselectedLabelColor: Colors.grey.shade600,
            tabs: const [
              Tab(text: 'FOR SALE'),
              Tab(text: 'FOR RENT'),
              Tab(text: 'LAND'),
              Tab(text: 'SOLD'),
              Tab(text: 'RENTED'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PropertySubList(queryType: 'for_sale'),
            _PropertySubList(queryType: 'for_rent'),
            _PropertySubList(queryType: 'land'),
            _PropertySubList(queryType: 'sold'),
            _PropertySubList(queryType: 'rented_out'),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (context) => const AddPropertyScreen())),
          backgroundColor: const Color(0xFF4338CA),
          tooltip: 'Add New Property',
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }
}

class _PropertySubList extends StatefulWidget {
  final String queryType;
  const _PropertySubList({required this.queryType});

  @override
  State<_PropertySubList> createState() => _PropertySubListState();
}

class _PropertySubListState extends State<_PropertySubList>
    with AutomaticKeepAliveClientMixin<_PropertySubList> {
  @override
  bool get wantKeepAlive => true;

  Query _getQuery() {
    Query query = FirebaseFirestore.instance
        .collection('property')
        .orderBy('createdAt', descending: true);
    switch (widget.queryType) {
      case 'for_sale':
        return query
            .where('isForSale', isEqualTo: true)
            .where('status', isEqualTo: 'available');
      case 'for_rent':
        return query
            .where('isForSale', isEqualTo: false)
            .where('type', isNotEqualTo: 'Land')
            .where('status', isEqualTo: 'available');
      case 'land':
        return query.where('type', isEqualTo: 'Land');
      case 'sold':
        return query.where('status', isEqualTo: 'sold');
      case 'rented_out':
        return query.where('status', isEqualTo: 'rented_out');
      default:
        return query;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<QuerySnapshot>(
      stream: _getQuery().snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return Center(child: Text("Error: ${snapshot.error}"));
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
          return Center(
              child: Text("No properties in this category.",
                  style: TextStyle(color: Colors.grey.shade600)));

        final properties = snapshot.data!.docs
            .map((doc) => Property.fromFirestore(doc))
            .toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: properties.length,
          itemBuilder: (context, index) {
            final isLand = properties[index].type == 'Land';
            return isLand
                ? _LandAdminCard(property: properties[index])
                : _PropertyAdminCard(property: properties[index]);
          },
        );
      },
    );
  }
}

// -------------------------------------------------
// 3. Hotels Page
// -------------------------------------------------

enum HotelMenuAction { edit, delete, toggleFeatured }

class _HotelsPage extends StatelessWidget {
  const _HotelsPage();

  void _confirmDeleteHotel(
      BuildContext context, String docId, String hotelName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Confirm Deletion"),
        content: Text(
            "Are you sure you want to delete the hotel '$hotelName'? This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              FirebaseFirestore.instance
                  .collection('hotels')
                  .doc(docId)
                  .delete();
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Hotel deleted successfully.'),
                backgroundColor: Colors.green,
              ));
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _toggleFeaturedStatus(
      BuildContext context, String docId, bool isFeatured) async {
    try {
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(docId)
          .update({'featured': !isFeatured});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isFeatured
            ? 'Hotel unmarked as featured.'
            : 'Hotel marked as featured.'),
        backgroundColor: Colors.green,
      ));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error updating hotel: $e'),
        backgroundColor: Colors.red,
      ));
    }
  }

  void _showEditHotelDialog(BuildContext context, QueryDocumentSnapshot hotel) {
    showDialog(
      context: context,
      builder: (context) => _EditHotelDialog(hotel: hotel),
    );
  }

  void _handleHotelMenuAction(BuildContext context, HotelMenuAction action,
      QueryDocumentSnapshot hotel) {
    final data = hotel.data() as Map<String, dynamic>;
    final hotelName = data['name'] ?? 'Unnamed Hotel';
    final isFeatured = data['featured'] ?? false;

    switch (action) {
      case HotelMenuAction.edit:
        _showEditHotelDialog(context, hotel);
        break;
      case HotelMenuAction.delete:
        _confirmDeleteHotel(context, hotel.id, hotelName);
        break;
      case HotelMenuAction.toggleFeatured:
        _toggleFeaturedStatus(context, hotel.id, isFeatured);
        break;
    }
  }

  void _showAddOptions(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("What would you like to add?"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.hotel_rounded),
              title: const Text("Add a new Hotel"),
              onTap: () {
                Navigator.of(ctx).pop(); // Close the options dialog
                showDialog(
                  context: context,
                  builder: (context) => const _AddHotelDialog(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.bed_rounded),
              title: const Text("Add a new Room"),
              onTap: () {
                Navigator.of(ctx).pop(); // Close the options dialog
                showDialog(
                  context: context,
                  builder: (context) => const _AddRoomDialog(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          title: const Text('Hotel Management',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          bottom: TabBar(
            indicatorColor: const Color(0xFF4338CA),
            labelColor: const Color(0xFF4338CA),
            unselectedLabelColor: Colors.grey.shade600,
            tabs: const [
              Tab(text: 'ALL HOTELS'),
              Tab(text: 'BOOKINGS'),
              Tab(text: 'ANALYTICS'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _HotelList(onMenuAction: _handleHotelMenuAction),
            const _BookingsTab(),
            const _HotelAnalyticsTab(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showAddOptions(context),
          backgroundColor: const Color(0xFF4338CA),
          tooltip: 'Add...',
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }
}

class _HotelList extends StatelessWidget {
  final Function(BuildContext, HotelMenuAction, QueryDocumentSnapshot)
      onMenuAction;

  const _HotelList({required this.onMenuAction});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No hotels found."));
        }

        final hotels = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: hotels.length,
          itemBuilder: (context, index) {
            final hotel = hotels[index];
            return _HotelAdminCard(
              hotel: hotel,
              onSelected: (action) => onMenuAction(context, action, hotel),
            );
          },
        );
      },
    );
  }
}

// NEW WIDGET: Bookings Tab
class _BookingsTab extends StatelessWidget {
  const _BookingsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No bookings found."));
        }

        final bookings = snapshot.data!.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return Booking(
            id: doc.id,
            hotelId: data['hotelId'] ?? '',
            hotelName: data['hotelName'] ?? '',
            roomId: data['roomId'] ?? '',
            roomName: data['roomName'] ?? '',
            userName: data['userName'] ?? '',
            userPhone: data['userPhone'] ?? '',
            // Corrected: Convert Timestamp to DateTime
            checkInDate: (data['checkInDate'] as Timestamp).toDate(),
            checkOutDate: (data['checkOutDate'] as Timestamp).toDate(),
            adults: data['adults'] ?? 0, // Corrected parameter name
            children: data['children'] ?? 0, // Added children parameter
            roomsBooked: data['roomsBooked'] ?? 0, // Corrected parameter name
            totalAmount: (data['totalAmount'] as num?)?.toDouble() ??
                0.0, // Handle null num
            paymentStatus: data['paymentStatus'] ?? 'pending',
            paymentMethod: data['paymentMethod'] as String?,
            createdAt: (data['createdAt'] as Timestamp)
                .toDate(), // Corrected: Convert Timestamp to DateTime
          );
        }).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            final booking = bookings[index];
            return _BookingCard(booking: booking);
          },
        );
      },
    );
  }
}

// NEW WIDGET: Booking Card
class _BookingCard extends StatelessWidget {
  final Booking booking;
  const _BookingCard({required this.booking});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'paid':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, yyyy');
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(booking.hotelName,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(booking.roomName,
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(booking.userName),
                const SizedBox(width: 16),
                Icon(Icons.phone, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(booking.userPhone),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.calendar_today,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                // Corrected: Removed .toDate() as checkInDate/checkOutDate are already DateTime
                Text(
                    '${dateFormat.format(booking.checkInDate)} - ${dateFormat.format(booking.checkOutDate)}'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _StatusChip(
                    label: booking.paymentStatus.toUpperCase(),
                    color: _getStatusColor(booking.paymentStatus)),
                Text(
                  '\$${booking.totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4338CA)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// NEW WIDGET: Hotel Analytics Tab
class _HotelAnalyticsTab extends StatefulWidget {
  const _HotelAnalyticsTab();

  @override
  State<_HotelAnalyticsTab> createState() => _HotelAnalyticsTabState();
}

class _HotelAnalyticsTabState extends State<_HotelAnalyticsTab> {
  int _totalHotels = 0;
  int _totalRooms = 0;
  int _totalBookings = 0;
  double _averageHotelRating = 0.0;
  bool _isLoadingAnalytics = true;

  Map<String, int> _bookingsPerHotel = {};
  Map<int, int> _monthlyBookings = {};

  @override
  void initState() {
    super.initState();
    _fetchAnalyticsData();
  }

  Future<void> _fetchAnalyticsData() async {
    setState(() => _isLoadingAnalytics = true);
    try {
      // Fetch Hotels
      final hotelsSnapshot =
          await FirebaseFirestore.instance.collection('hotels').get();
      _totalHotels = hotelsSnapshot.docs.length;

      // Calculate average rating
      double totalRatingSum = 0;
      int ratedHotelsCount = 0;
      for (var doc in hotelsSnapshot.docs) {
        final data = doc.data();
        if (data.containsKey('rating') && data['rating'] != null) {
          totalRatingSum += (data['rating'] as num).toDouble();
          ratedHotelsCount++;
        }
      }
      _averageHotelRating =
          ratedHotelsCount > 0 ? totalRatingSum / ratedHotelsCount : 0.0;

      // Fetch Rooms and Bookings
      _totalRooms = 0;
      _bookingsPerHotel = {}; // Reset for fresh calculation

      for (var hotelDoc in hotelsSnapshot.docs) {
        final roomsSnapshot = await FirebaseFirestore.instance
            .collection('hotels')
            .doc(hotelDoc.id)
            .collection('rooms')
            .get();
        _totalRooms += roomsSnapshot.docs.length;
      }

      // Fetch Bookings data
      final bookingsSnapshot =
          await FirebaseFirestore.instance.collection('bookings').get();
      _totalBookings = bookingsSnapshot.docs.length;

      _monthlyBookings = {}; // Reset for fresh calculation
      for (var bookingDoc in bookingsSnapshot.docs) {
        final data = bookingDoc.data();
        if (data.containsKey('hotelName') && data['hotelName'] != null) {
          String hotelName = data['hotelName'];
          _bookingsPerHotel.update(hotelName, (value) => value + 1,
              ifAbsent: () => 1);
        }
        if (data.containsKey('createdAt') && data['createdAt'] != null) {
          DateTime createdAt = (data['createdAt'] as Timestamp).toDate();
          int month = createdAt.month;
          _monthlyBookings.update(month, (value) => value + 1,
              ifAbsent: () => 1);
        }
      }
    } catch (e) {
      // Handle error
      print("Error fetching hotel analytics: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoadingAnalytics = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get current theme to adjust text colors for charts
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyLarge?.color; // Use general text color for contrast

    if (_isLoadingAnalytics) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Overall Hotel Statistics",
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor)), // Adjusted color
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.5,
            children: [
              _AnalyticsStatCard(
                  title: 'Total Hotels',
                  value: _totalHotels.toString(),
                  icon: Icons.hotel_outlined,
                  color: Colors.blueAccent),
              _AnalyticsStatCard(
                  title: 'Total Rooms',
                  value: _totalRooms.toString(),
                  icon: Icons.king_bed_outlined,
                  color: Colors.green),
              _AnalyticsStatCard(
                  title: 'Total Bookings',
                  value: _totalBookings.toString(),
                  icon: Icons.bookmark_added_outlined,
                  color: Colors.orange),
              _AnalyticsStatCard(
                  title: 'Avg. Rating',
                  value: _averageHotelRating.toStringAsFixed(1),
                  icon: Icons.star_half_outlined,
                  color: Colors.purple),
            ],
          ),
          const SizedBox(height: 24),
          _HotelBookingsChart(
              bookingsPerHotel: _bookingsPerHotel,
              textColor: textColor!), // Pass textColor
          const SizedBox(height: 24),
          _MonthlyBookingsChart(
              monthlyBookings: _monthlyBookings,
              textColor: textColor), // Pass textColor
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _AnalyticsStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _AnalyticsStatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyLarge?.color; // Use general text color

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, size: 30, color: color),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        // Adjusted color
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: textColor)),
                const SizedBox(height: 4),
                Text(title, style: TextStyle(color: Colors.grey.shade600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HotelBookingsChart extends StatelessWidget {
  final Map<String, int> bookingsPerHotel;
  final Color textColor; // NEW: Receive text color
  const _HotelBookingsChart(
      {required this.bookingsPerHotel, required this.textColor});

  @override
  Widget build(BuildContext context) {
    final List<BarChartGroupData> barGroups = [];
    final List<String> hotelNames = bookingsPerHotel.keys.toList();

    if (hotelNames.isEmpty) {
      return _ChartCard(
        title: 'Bookings per Hotel',
        child: Center(
            child: Text("No booking data for hotels yet.",
                style: TextStyle(color: textColor))), // Adjusted color
      );
    }

    for (int i = 0; i < hotelNames.length; i++) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: bookingsPerHotel[hotelNames[i]]!.toDouble(),
              color: const Color(0xFF4338CA), // Your primary blue
              width: 16,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );
    }

    return _ChartCard(
      title: 'Bookings per Hotel',
      child: RotatedBox(
        quarterTurns: 0,
        child: BarChart(
          BarChartData(
            barGroups:
                barGroups, // Corrected: barGroups is a direct property of BarChartData
            alignment: BarChartAlignment.spaceAround,
            titlesData: FlTitlesData(
              show: true,
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index >= 0 && index < hotelNames.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: RotatedBox(
                          quarterTurns: 0,
                          child: Text(
                            hotelNames[index],
                            style: TextStyle(
                                fontSize: 10,
                                color: textColor), // Adjusted color
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );
                    }
                    return const Text('');
                  },
                  reservedSize: 40,
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, meta) {
                    return Text(value.toInt().toString(),
                        style: TextStyle(
                            fontSize: 10, color: textColor)); // Adjusted color
                  },
                ),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (value) =>
                  const FlLine(color: Color(0xffe7e8ec), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
          ),
        ),
      ),
    );
  }
}

class _MonthlyBookingsChart extends StatelessWidget {
  final Map<int, int> monthlyBookings;
  final Color textColor; // NEW: Receive text color
  const _MonthlyBookingsChart(
      {required this.monthlyBookings, required this.textColor});

  @override
  Widget build(BuildContext context) {
    List<FlSpot> spots = [];
    for (int i = 1; i <= 12; i++) {
      spots.add(FlSpot(i.toDouble(), (monthlyBookings[i] ?? 0).toDouble()));
    }

    return _ChartCard(
      title: 'Monthly Bookings (Current Year)',
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) =>
                const FlLine(color: Color(0xffe7e8ec), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            leftTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        style: TextStyle(
                            fontSize: 10,
                            color: textColor)))), // Adjusted color
            bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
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
                        return Text(months[value.toInt() - 1],
                            style: TextStyle(
                                fontSize: 10,
                                color: textColor)); // Adjusted color
                      }
                      return const Text('');
                    })),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: const Color(0xFF4338CA),
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                  show: true, color: const Color(0xFF4338CA).withOpacity(0.2)),
            )
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------
// 4. People/Users Page
// -------------------------------------------------
class _UsersPage extends StatelessWidget {
  const _UsersPage();

  void _updateUserRole(String docId, String role, bool isAdding) async {
    final userRef = FirebaseFirestore.instance.collection('users').doc(docId);
    await userRef.update({'role': isAdding ? role : 'user'});
  }

  void _showAddUserDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const _AddUserDialog());
  }

  void _confirmDeleteUser(BuildContext context, String docId, String name) {
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Confirm Deletion"),
              content: Text(
                  "Are you sure you want to delete the user '$name'? This action cannot be undone."),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text("Cancel")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () {
                    FirebaseFirestore.instance
                        .collection('users')
                        .doc(docId)
                        .delete();
                    Navigator.of(ctx).pop();
                  },
                  child: const Text("Delete"),
                )
              ],
            ));
  }

  void _confirmDeleteAllUsers(BuildContext context) {
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("⚠️ Confirm Bulk Deletion"),
              content: const Text(
                  "Are you sure you want to delete ALL users? This is a permanent action and cannot be undone."),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text("Cancel")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () {
                    _deleteAllUsers();
                    Navigator.of(ctx).pop();
                  },
                  child: const Text("Yes, Delete All"),
                )
              ],
            ));
  }

  void _deleteAllUsers() async {
    final users = await FirebaseFirestore.instance.collection('users').get();
    final batch = FirebaseFirestore.instance.batch();
    for (var doc in users.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title:
            const Text('People', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Delete All Users',
            onPressed: () => _confirmDeleteAllUsers(context),
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
            return const Center(child: Text("No users found."));

          final users = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: users.length,
            itemBuilder: (context, index) {
              final user = users[index];
              final data = user.data() as Map<String, dynamic>;
              final String currentRole =
                  data.containsKey('role') ? data['role'] : 'user';

              return Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(
                                  data['displayName'] ??
                                      'N/A', // Use data map for safety
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16))),
                          IconButton(
                            icon: Icon(Icons.delete_outline,
                                color: Colors.red.shade400, size: 20),
                            onPressed: () => _confirmDeleteUser(
                                context,
                                user.id,
                                data['displayName'] ??
                                    'N/A'), // Pass display name
                          )
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                          data['phoneNumber'] ??
                              'N/A', // Use data map for safety
                          style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _RoleToggleButton(
                              label: 'Admin',
                              isActive: currentRole == 'admin',
                              onTap: () => _updateUserRole(
                                  user.id, 'admin', currentRole != 'admin')),
                          const SizedBox(width: 8),
                          _RoleToggleButton(
                              label: 'Agent',
                              isActive: currentRole == 'agent',
                              onTap: () => _updateUserRole(
                                  user.id, 'agent', currentRole != 'agent')),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddUserDialog(context),
        backgroundColor: const Color(0xFF4338CA),
        tooltip: 'Add New User',
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

// -------------------------------------------------
// 5. Settings Page
// -------------------------------------------------
class _SettingsPage extends StatelessWidget {
  const _SettingsPage();

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut(); // Signs out from Firebase

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('userId'); // Also clear your saved userId
    await prefs.setBool('hasLoggedIn', false); // Clear login flag

    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const Wrapper()),
        (Route<dynamic> route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get current theme to adjust text colors for headers
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
          title: const Text('Settings',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.transparent,
          elevation: 0),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(title: "Profile"),
          Card(
            color: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              // Removed const from ListTile to allow dynamic text color
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text("Admin User",
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: textColor)), // Adjusted color
              subtitle: Text("admin@myguri.com",
                  style:
                      TextStyle(color: Colors.grey.shade600)), // Adjusted color
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: "Application"),
          Card(
            color: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                ListTile(
                    // Removed const from ListTile
                    title: Text("App Name",
                        style: TextStyle(color: textColor)), // Adjusted color
                    trailing:
                        Text("MyGuri", style: TextStyle(color: Colors.grey))),
                ListTile(
                    // Removed const from ListTile
                    title: Text("Version",
                        style: TextStyle(color: textColor)), // Adjusted color
                    trailing:
                        Text("1.0.0", style: TextStyle(color: Colors.grey))),
              ],
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => _logout(context),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade50,
                foregroundColor: Colors.red.shade700,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text("Logout",
                style: TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }
}

// -------------------------------------------------
// Reusable UI Components & Dialogs
// -------------------------------------------------

class _ModernBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _ModernBottomNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _BottomNavItem(
              icon: Icons.grid_view_outlined,
              label: 'Dashboard',
              isSelected: currentIndex == 0,
              onTap: () => onTap(0)),
          _BottomNavItem(
              icon: Icons.real_estate_agent_outlined,
              label: 'Properties',
              isSelected: currentIndex == 1,
              onTap: () => onTap(1)),
          _BottomNavItem(
              icon: Icons.hotel_outlined,
              label: 'Hotels',
              isSelected: currentIndex == 2,
              onTap: () => onTap(2)),
          _BottomNavItem(
              icon: Icons.group_outlined,
              label: 'People',
              isSelected: currentIndex == 3,
              onTap: () => onTap(3)),
          _BottomNavItem(
              icon: Icons.person_outline,
              label: 'Settings',
              isSelected: currentIndex == 4,
              onTap: () => onTap(4)),
        ],
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _BottomNavItem(
      {required this.icon,
      required this.label,
      required this.isSelected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? const Color(0xFF4338CA) : Colors.grey.shade500;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}

class _PropertyAdminCard extends StatelessWidget {
  final Property property;
  const _PropertyAdminCard({required this.property});

  void _updatePropertyStatus(BuildContext context, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('property')
          .doc(property.id)
          .update({
        'status': newStatus,
        'statusChangeDate': newStatus == 'available' ? null : Timestamp.now(),
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Property status updated.'),
          backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  // NEW: Method to confirm and delete a property
  void _confirmDeleteProperty(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Confirm Deletion"),
        content: Text(
            "Are you sure you want to delete the property '${property.title}'? This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                // Delete property images from Firebase Storage
                final List<String> imageUrls = property.images;
                for (String url in imageUrls) {
                  // Only delete if the URL is a Firebase Storage URL
                  if (url.contains('firebasestorage.googleapis.com')) {
                    await FirebaseStorage.instance.refFromURL(url).delete();
                  }
                }

                // Delete the property document
                await FirebaseFirestore.instance
                    .collection('property')
                    .doc(property.id)
                    .delete();

                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Property deleted successfully.'),
                    backgroundColor: Colors.green,
                  ));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Error deleting property: $e'),
                    backgroundColor: Colors.red,
                  ));
                }
              }
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAvailable = property.status == 'available';
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(property.title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(property.displayPrice,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4338CA))),
            const SizedBox(height: 8),
            Row(
              children: [
                _StatusChip(
                    label: property.isForSale ? 'For Sale' : 'For Rent',
                    color: Colors.blue),
                const SizedBox(width: 8),
                _StatusChip(
                    label: property.status,
                    color: isAvailable ? Colors.green : Colors.grey),
              ],
            ),
            if (!isAvailable) ...[
              const SizedBox(height: 8),
              Text('Marked on: ${property.formattedStatusChangeDate}',
                  style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade600)),
            ],
            const Divider(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _ActionButton(
                    label: 'Edit',
                    icon: Icons.edit_outlined,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) =>
                            EditPropertyScreen(property: property)))),
                _ActionButton(
                    label: 'Delete',
                    icon: Icons.delete_outline,
                    isDestructive: true,
                    onTap: () =>
                        _confirmDeleteProperty(context)), // Implemented delete
                if (isAvailable)
                  _ActionButton(
                      label: property.isForSale ? 'Mark Sold' : 'Mark Rented',
                      icon: Icons.check_circle_outline,
                      onTap: () => _updatePropertyStatus(
                          context, property.isForSale ? 'sold' : 'rented_out')),
                if (!isAvailable)
                  _ActionButton(
                      label: 'Unmark',
                      icon: Icons.undo_outlined,
                      onTap: () => _updatePropertyStatus(context, 'available')),
              ],
            )
          ],
        ),
      ),
    );
  }
}

class _HotelAdminCard extends StatelessWidget {
  final QueryDocumentSnapshot hotel;
  final ValueChanged<HotelMenuAction> onSelected;

  const _HotelAdminCard({required this.hotel, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final data = hotel.data() as Map<String, dynamic>;

    final location = data['location'] as Map<String, dynamic>? ?? {};
    final images = data['images'] as List<dynamic>? ?? [];
    final imageUrl = images.isNotEmpty ? images.first as String : null;
    final rating = (data['rating'] as num?)?.toDouble() ?? 0.0;
    final bool isFeatured = data['featured'] ?? false;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12), // Adjust padding
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 80,
                height: 80,
                child: imageUrl != null
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            Container(color: Colors.grey.shade200),
                        errorWidget: (context, url, error) => Container(
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.business)),
                      )
                    : Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.business)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data['name'] ?? 'No Name',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(location['city'] ?? 'No City',
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _StarRatingDisplay(rating: rating),
                      if (isFeatured) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.check_circle,
                            color: Colors.green.shade500, size: 16),
                      ]
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<HotelMenuAction>(
              onSelected: onSelected,
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<HotelMenuAction>>[
                const PopupMenuItem<HotelMenuAction>(
                  value: HotelMenuAction.edit,
                  child: Text('Edit'),
                ),
                PopupMenuItem<HotelMenuAction>(
                  value: HotelMenuAction.toggleFeatured,
                  child: Text(
                      isFeatured ? 'Unmark as Featured' : 'Mark as Featured'),
                ),
                const PopupMenuItem<HotelMenuAction>(
                  value: HotelMenuAction.delete,
                  child: Text('Delete', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditHotelDialog extends StatefulWidget {
  final QueryDocumentSnapshot hotel;
  const _EditHotelDialog({required this.hotel});

  @override
  State<_EditHotelDialog> createState() => _EditHotelDialogState();
}

class _EditHotelDialogState extends State<_EditHotelDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _cityController;
  late TextEditingController _ratingController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final data = widget.hotel.data() as Map<String, dynamic>;
    final location = data['location'] as Map<String, dynamic>? ?? {};

    _nameController = TextEditingController(text: data['name'] ?? '');
    _cityController = TextEditingController(text: location['city'] ?? '');
    _ratingController =
        TextEditingController(text: (data['rating'] ?? 0.0).toString());
  }

  Future<void> _updateHotel() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final double rating = double.tryParse(_ratingController.text) ?? 0.0;
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotel.id)
          .update({
        'name': _nameController.text.trim(),
        'location.city': _cityController.text.trim(),
        'rating': rating > 5.0 ? 5.0 : rating, // cap rating at 5
      });
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Hotel updated successfully!'),
        backgroundColor: Colors.green,
      ));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error updating hotel: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Edit Hotel"),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Hotel Name"),
              validator: (v) => v!.isEmpty ? "Name is required" : null,
            ),
            TextFormField(
              controller: _cityController,
              decoration: const InputDecoration(labelText: "City"),
              validator: (v) => v!.isEmpty ? "City is required" : null,
            ),
            TextFormField(
              controller: _ratingController,
              decoration:
                  const InputDecoration(labelText: "Rating (0.0 - 5.0)"),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v!.isEmpty) return "Rating is required";
                final val = double.tryParse(v);
                if (val == null || val < 0 || val > 5) {
                  return "Please enter a valid rating between 0 and 5.";
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isLoading ? null : _updateHotel,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Save Changes"),
        )
      ],
    );
  }
}

// ------------------------------------------------------------------
// START: ALL NEW W IDGETS FOR ADDING HOTELS/ROOMS
// ------------------------------------------------------------------

// NEW WIDGET: Add Hotel Dialog

// CORRECTED WIDGET: Add Hotel Dialog with BOTH Map and Image Pickers
// FINAL & CORRECTED WIDGET: Add Hotel Dialog to match your Hotel Model
class _AddHotelDialog extends StatefulWidget {
  const _AddHotelDialog({super.key});

  @override
  State<_AddHotelDialog> createState() => _AddHotelDialogState();
}

class _AddHotelDialogState extends State<_AddHotelDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- Controllers aligned with your model ---
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _pricePerNightController = TextEditingController(); // CHANGED
  final _cityController = TextEditingController();
  final _areaController = TextEditingController(); // ADDED
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();
  final _checkInTimeController = TextEditingController();
  final _cancellationPolicyController = TextEditingController();
  final _paymentMethodsController = TextEditingController();

  // --- State for Images ---
  List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  // --- State for other inputs ---
  int _starRating = 3;

  // CHANGED: Amenities map now uses programmatic keys to match HotelAmenities.fromMap
  final Map<String, bool> _amenities = {
    'hasWifi': false,
    'hasPool': false,
    'hasGym': false,
    'hasRestaurant': false,
    'hasParking': false,
    'hasAirConditioning': false,
  };
  // Helper map to get display names for the UI
  final Map<String, String> _amenityLabels = {
    'hasWifi': 'Free Wi-Fi',
    'hasPool': 'Pool',
    'hasGym': 'Gym',
    'hasRestaurant': 'Restaurant',
    'hasParking': 'Parking',
    'hasAirConditioning': 'A/C',
  };

  // --- Method for Image Picking ---
  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 85);
    if (pickedFiles.isNotEmpty) {
      setState(() => _selectedImages.addAll(pickedFiles));
    }
  }

  // --- Method for Map Picking ---
  Future<void> _pickLocationOnMap() async {
    final pickedLocation = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (ctx) => const MapPickerScreen()),
    );
    if (pickedLocation == null) return;
    setState(() {
      _latController.text = pickedLocation.latitude.toStringAsFixed(6);
      _lonController.text = pickedLocation.longitude.toStringAsFixed(6);
    });
  }

  // --- Method for Uploading and Saving ---
  Future<void> _addHotel() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one hotel photo."),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final hotelRef = FirebaseFirestore.instance.collection('hotels').doc();
      List<String> imageUrls = [];
      for (var imageFile in _selectedImages) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('hotel_images')
            .child(hotelRef.id)
            .child('${DateTime.now().toIso8601String()}_${imageFile.name}');
        await storageRef.putFile(File(imageFile.path));
        final url = await storageRef.getDownloadURL();
        imageUrls.add(url);
      }

      // NOTE: Creating the GeoPoint for the nested location map
      final latitude = double.tryParse(_latController.text.trim()) ?? 0.0;
      final longitude = double.tryParse(_lonController.text.trim()) ?? 0.0;
      final GeoPoint coordinates = GeoPoint(latitude, longitude);

      // *** CRITICAL CHANGE: The data structure now perfectly matches Hotel.fromFirestore ***
      await hotelRef.set({
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'pricePerNight':
            double.tryParse(_pricePerNightController.text.trim()) ??
                0.0, // CHANGED to double
        'rating': _starRating.toDouble(),
        'images': imageUrls,
        'featured': false,
        'createdAt': Timestamp.now(),
        // NESTED MAP: For location data
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'coordinates': coordinates,
        },
        // NESTED MAP: For amenities data
        'amenities': _amenities,
        // NESTED MAP: For contact data
        'contact': {
          'phone': _phoneController.text.trim(),
          'website': _websiteController.text.trim(),
        },
        'policies': {
          'checkInTime': _checkInTimeController.text.trim(),
          'cancellation': _cancellationPolicyController.text.trim(),
        },
        'paymentMethods': _paymentMethodsController.text.trim(),
      });

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Hotel added successfully!'),
          backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("Failed to add hotel: $e"),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("🏨 Add New Hotel"),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: "Hotel Name"),
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _pricePerNightController,
                    decoration: const InputDecoration(
                        labelText: "Price Per Night (\$)", prefixText: "\$"),
                    keyboardType: TextInputType.number,
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _cityController,
                    decoration: const InputDecoration(labelText: "City"),
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _areaController,
                    decoration: const InputDecoration(
                        labelText: "Area (e.g., Downtown)"),
                    validator: (v) => v!.isEmpty ? "Required" : null),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                        child: TextFormField(
                            controller: _latController,
                            decoration:
                                const InputDecoration(labelText: "Latitude"),
                            keyboardType: TextInputType.number)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextFormField(
                            controller: _lonController,
                            decoration:
                                const InputDecoration(labelText: "Longitude"),
                            keyboardType: TextInputType.number)),
                    const SizedBox(width: 8),
                    IconButton(
                        icon: Icon(Icons.map_rounded,
                            color: Theme.of(context).primaryColor),
                        tooltip: 'Pick on Map',
                        onPressed: _pickLocationOnMap)
                  ],
                ),
                TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(labelText: "Description"),
                    maxLines: 3),
                const SizedBox(height: 16),
                const Text("Hotel Photos",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    children: [
                      if (_selectedImages.isNotEmpty)
                        SizedBox(
                          height: 100,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedImages.length,
                            itemBuilder: (context, index) => Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                          File(_selectedImages[index].path),
                                          width: 80,
                                          height: 80,
                                          fit: BoxFit.cover)),
                                  Positioned(
                                    top: -10,
                                    right: -10,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(Icons.cancel,
                                          color: Colors.red),
                                      onPressed: () => setState(() =>
                                          _selectedImages.removeAt(index)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      OutlinedButton.icon(
                          onPressed: _pickImages,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text("Choose Photos")),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  value: _starRating,
                  decoration: const InputDecoration(labelText: "Star Rating"),
                  items: [1, 2, 3, 4, 5]
                      .map((s) =>
                          DropdownMenuItem(value: s, child: Text("$s Stars")))
                      .toList(),
                  onChanged: (value) => setState(() => _starRating = value!),
                ),
                const SizedBox(height: 16),
                const Text("Facilities",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Wrap(
                  spacing: 4.0,
                  children: _amenities.keys
                      .map((key) => SizedBox(
                            width: 200,
                            child: CheckboxListTile(
                              title: Text(_amenityLabels[
                                  key]!), // Use the label for display
                              value: _amenities[key],
                              onChanged: (val) =>
                                  setState(() => _amenities[key] = val!),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ))
                      .toList(),
                ),
                const Divider(height: 24),
                TextFormField(
                    controller: _phoneController,
                    decoration:
                        const InputDecoration(labelText: "Contact Phone")),
                TextFormField(
                    controller: _websiteController,
                    decoration: const InputDecoration(
                        labelText: "Website / Email (optional)")),
                TextFormField(
                    controller: _checkInTimeController,
                    decoration: const InputDecoration(
                        labelText: "Check-in / Check-out Time")),
                TextFormField(
                    controller: _cancellationPolicyController,
                    decoration: const InputDecoration(
                        labelText: "Cancellation Policy")),
                TextFormField(
                    controller: _paymentMethodsController,
                    decoration: const InputDecoration(
                        labelText: "Payment Methods Accepted")),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isLoading ? null : _addHotel,
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text("Add Hotel"),
        ),
      ],
    );
  }
}

// IMPROVED WIDGET: Add Room Dialog with Image Picker and Removal
class _AddRoomDialog extends StatefulWidget {
  const _AddRoomDialog({super.key});

  @override
  State<_AddRoomDialog> createState() => _AddRoomDialogState();
}

class _AddRoomDialogState extends State<_AddRoomDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _selectedHotelId;

  // Controllers
  final _roomNameController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _numRoomsController = TextEditingController();

  // State for selected image files
  List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  // State for features checkboxes
  final Map<String, bool> _features = {
    'Air Conditioning': false,
    'TV': false,
    'Private Bathroom': false,
    'Balcony': false,
    'Sea View': false,
    'City View': false,
    'Mini Fridge': false,
    'Safe Box': false,
  };

  // Method to pick images from the gallery
  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 85);
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(pickedFiles);
      });
    }
  }

  // Method to upload files and get URLs
  Future<List<String>> _uploadImages(String roomId) async {
    List<String> imageUrls = [];
    for (var imageFile in _selectedImages) {
      final ref = FirebaseStorage.instance
          .ref()
          .child('room_images')
          .child(roomId)
          .child('${DateTime.now().toIso8601String()}_${imageFile.name}');

      await ref.putFile(File(imageFile.path));
      final url = await ref.getDownloadURL();
      imageUrls.add(url);
    }
    return imageUrls;
  }

  Future<void> _addRoom() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedHotelId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a hotel first.")));
      return;
    }
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please select at least one room image.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final roomRef = FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms')
          .doc();

      final List<String> imageUrls = await _uploadImages(roomRef.id);

      await roomRef.set({
        'roomTypeName': _roomNameController.text.trim(),
        'maxOccupancy': _maxOccupancyController.text.trim(),
        'pricePerNight': double.tryParse(_priceController.text) ?? 0.0,
        'discountPrice': double.tryParse(_discountPriceController.text) ?? 0.0,
        'roomSize': _roomSizeController.text.trim(),
        'numberOfRooms': int.tryParse(_numRoomsController.text) ?? 1,
        'features': _features,
        'images': imageUrls,
        'createdAt': Timestamp.now(),
      });

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Room added successfully!'),
          backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Failed to add room: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("🛏️ Add New Room"),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hotel selection dropdown
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('hotels')
                      .orderBy('name')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final hotels = snapshot.data!.docs;
                    return DropdownButtonFormField<String>(
                      value: _selectedHotelId,
                      hint: const Text("Select Hotel"),
                      decoration:
                          const InputDecoration(labelText: "Link to Hotel"),
                      items: hotels.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return DropdownMenuItem(
                          value: doc.id,
                          child: Text(data['name'] ?? 'Unnamed Hotel'),
                        );
                      }).toList(),
                      onChanged: (value) =>
                          setState(() => _selectedHotelId = value),
                      validator: (v) =>
                          v == null ? "You must select a hotel" : null,
                    );
                  },
                ),
                // Other TextFormFields
                TextFormField(
                    controller: _roomNameController,
                    decoration: const InputDecoration(
                        labelText: "Room Type Name (e.g. Deluxe King)"),
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _priceController,
                    decoration:
                        const InputDecoration(labelText: "Price Per Night"),
                    keyboardType: TextInputType.number,
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _discountPriceController,
                    decoration: const InputDecoration(
                        labelText: "Discount Price (optional)"),
                    keyboardType: TextInputType.number),
                TextFormField(
                    controller: _maxOccupancyController,
                    decoration: const InputDecoration(
                        labelText: "Max Occupancy (e.g., 2 adults)")),
                TextFormField(
                    controller: _roomSizeController,
                    decoration: const InputDecoration(
                        labelText: "Room Size (e.g., 25 sqm)")),
                TextFormField(
                    controller: _numRoomsController,
                    decoration: const InputDecoration(
                        labelText: "Number of Available Rooms"),
                    keyboardType: TextInputType.number),

                const SizedBox(height: 24),
                // --- START: IMPROVED Image Picker UI ---
                const Text("Room Photos",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      // Grid to show selected image thumbnails
                      if (_selectedImages.isNotEmpty)
                        SizedBox(
                          height: 100, // Increased height for the 'X' button
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedImages.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        File(_selectedImages[index].path),
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: -10,
                                      right: -10,
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.cancel,
                                            color: Colors.red),
                                        onPressed: () {
                                          setState(() {
                                            _selectedImages.removeAt(index);
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      // Button to add more images
                      OutlinedButton.icon(
                        onPressed: _pickImages,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text("Choose Photos"),
                      ),
                    ],
                  ),
                ),
                // --- END: IMPROVED Image Picker UI ---

                const SizedBox(height: 24),
                const Text("Room Features",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Wrap(
                  spacing: 4.0,
                  children: _features.keys.map((key) {
                    return SizedBox(
                      width: 200,
                      child: CheckboxListTile(
                        title: Text(key),
                        value: _features[key],
                        onChanged: (val) =>
                            setState(() => _features[key] = val!),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isLoading ? null : _addRoom,
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text("Add Room"),
        ),
      ],
    );
  }
}

// NEW WIDGET: Add Room Dialog (OLD, for reference, replaced by _AddRoomDialog above)
class _AddRoomDialog1 extends StatefulWidget {
  const _AddRoomDialog1();

  @override
  State<_AddRoomDialog1> createState() => _AddRoomDialog1State();
}

class _AddRoomDialog1State extends State<_AddRoomDialog1> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _selectedHotelId;

  // Controllers
  final _roomNameController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _numRoomsController = TextEditingController();
  final _imageUrlsController = TextEditingController();

  // State for features checkboxes
  final Map<String, bool> _features = {
    'Air Conditioning': false,
    'TV': false,
    'Private Bathroom': false,
    'Balcony': false,
    'Sea View': false,
    'City View': false,
    'Mini Fridge': false,
    'Safe Box': false,
  };

  Future<void> _addRoom() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedHotelId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a hotel first.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final imageList =
          _imageUrlsController.text.split(',').map((e) => e.trim()).toList();

      // Save the room as a subcollection of the selected hotel
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms')
          .add({
        'roomTypeName': _roomNameController.text.trim(),
        'maxOccupancy': _maxOccupancyController.text.trim(),
        'pricePerNight': double.tryParse(_priceController.text) ?? 0.0,
        'discountPrice': double.tryParse(_discountPriceController.text) ?? 0.0,
        'roomSize': _roomSizeController.text.trim(),
        'numberOfRooms': int.tryParse(_numRoomsController.text) ?? 1,
        'features': _features,
        'images': imageList,
        'createdAt': Timestamp.now(),
      });

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Room added successfully!'),
          backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Failed to add room: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("🛏️ Add New Room"),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('hotels')
                      .orderBy('name')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData)
                      return const Center(child: CircularProgressIndicator());

                    final hotels = snapshot.data!.docs;
                    return DropdownButtonFormField<String>(
                      value: _selectedHotelId,
                      hint: const Text("Select Hotel"),
                      decoration:
                          const InputDecoration(labelText: "Link to Hotel"),
                      items: hotels.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return DropdownMenuItem(
                          value: doc.id,
                          child: Text(data['name'] ?? 'Unnamed Hotel'),
                        );
                      }).toList(),
                      onChanged: (value) =>
                          setState(() => _selectedHotelId = value),
                      validator: (v) =>
                          v == null ? "You must select a hotel" : null,
                    );
                  },
                ),
                TextFormField(
                    controller: _roomNameController,
                    decoration: const InputDecoration(
                        labelText: "Room Type Name (e.g. Deluxe King)"),
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _priceController,
                    decoration:
                        const InputDecoration(labelText: "Price Per Night"),
                    keyboardType: TextInputType.number,
                    validator: (v) => v!.isEmpty ? "Required" : null),
                TextFormField(
                    controller: _discountPriceController,
                    decoration: const InputDecoration(
                        labelText: "Discount Price (optional)"),
                    keyboardType: TextInputType.number),
                TextFormField(
                    controller: _maxOccupancyController,
                    decoration: const InputDecoration(
                        labelText: "Max Occupancy (e.g., 2 adults)")),
                TextFormField(
                    controller: _roomSizeController,
                    decoration: const InputDecoration(
                        labelText: "Room Size (e.g., 25 sqm)")),
                TextFormField(
                    controller: _numRoomsController,
                    decoration: const InputDecoration(
                        labelText: "Number of Available Rooms"),
                    keyboardType: TextInputType.number),
                TextFormField(
                    controller: _imageUrlsController,
                    decoration: const InputDecoration(
                        labelText: "Room Image URLs (comma-separated)")),
                const SizedBox(height: 16),
                const Text("Room Features",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Wrap(
                  spacing: 4.0,
                  children: _features.keys.map((key) {
                    return SizedBox(
                      width: 200,
                      child: CheckboxListTile(
                        title: Text(key),
                        value: _features[key],
                        onChanged: (val) =>
                            setState(() => _features[key] = val!),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isLoading ? null : _addRoom,
          child: _isLoading
              ? const CircularProgressIndicator(strokeWidth: 2)
              : const Text("Add Room"),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------
// END: ALL NEW WIDGETS
// ------------------------------------------------------------------

class _UserGrowthChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Get current theme to adjust text colors for charts
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;

    return _ChartCard(
      title: 'User Growth',
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy('createdAt')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          Map<int, int> monthlyCounts = {};
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            if (data.containsKey('createdAt') && data['createdAt'] != null) {
              DateTime date = (data['createdAt'] as Timestamp).toDate();
              if (date.year == DateTime.now().year) {
                monthlyCounts.update(date.month, (value) => value + 1,
                    ifAbsent: () => 1);
              }
            }
          }

          List<FlSpot> spots = [];
          int cumulative = 0;
          for (int i = 1; i <= 12; i++) {
            cumulative += monthlyCounts[i] ?? 0;
            spots.add(FlSpot(i.toDouble(), cumulative.toDouble()));
          }

          return LineChart(
            LineChartData(
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) =>
                    const FlLine(color: Color(0xffe7e8ec), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                rightTitles: const AxisTitles(),
                topTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) => Text(
                            value.toInt().toString(),
                            style: TextStyle(
                                fontSize: 10,
                                color: textColor)))), // Adjusted color
                bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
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
                            return Text(months[value.toInt() - 1],
                                style: TextStyle(
                                    fontSize: 10,
                                    color: textColor)); // Adjusted color
                          }
                          return const Text('');
                        })),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: const Color(0xFF4338CA),
                  barWidth: 4,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF4338CA).withOpacity(0.2)),
                )
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final Color color;
  const _StatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyLarge?.color; // Use general text color

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 24),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(
                      // Adjusted color
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: textColor)),
              const SizedBox(height: 4),
              Text(title, style: TextStyle(color: Colors.grey.shade600)),
            ],
          )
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
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyLarge?.color; // Use general text color

    return Container(
      height: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor)), // Adjusted color
          const SizedBox(height: 16),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyLarge?.color; // Use general text color

    return Text(title,
        style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textColor)); // Adjusted color
  }
}

class _LandAdminCard extends StatelessWidget {
  final Property property;
  const _LandAdminCard({required this.property});
  @override
  Widget build(BuildContext context) {
    // NEW: Method to confirm and delete a property
    void _confirmDeleteProperty(BuildContext context) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text("Confirm Deletion"),
          content: Text(
              "Are you sure you want to delete the land '${property.title}'? This action cannot be undone."),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                try {
                  // Delete property images from Firebase Storage
                  final List<String> imageUrls = property.images;
                  for (String url in imageUrls) {
                    // Only delete if the URL is a Firebase Storage URL
                    if (url.contains('firebasestorage.googleapis.com')) {
                      await FirebaseStorage.instance.refFromURL(url).delete();
                    }
                  }

                  // Delete the property document
                  await FirebaseFirestore.instance
                      .collection('property')
                      .doc(property.id)
                      .delete();

                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Land deleted successfully.'),
                      backgroundColor: Colors.green,
                    ));
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Error deleting land: $e'),
                      backgroundColor: Colors.red,
                    ));
                  }
                }
              },
              child: const Text("Delete"),
            ),
          ],
        ),
      );
    }

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(property.title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(property.displayPrice,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4338CA))),
            const SizedBox(height: 8),
            _StatusChip(
                label: 'Size: ${property.size} sqm', color: Colors.teal),
            const Divider(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _ActionButton(
                    label: 'Edit',
                    icon: Icons.edit_outlined,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) =>
                            EditPropertyScreen(property: property)))),
                _ActionButton(
                    label: 'Delete',
                    icon: Icons.delete_outline,
                    isDestructive: true,
                    onTap: () =>
                        _confirmDeleteProperty(context)), // Implemented delete
              ],
            )
          ],
        ),
      ),
    );
  }
}

class _RoleToggleButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  const _RoleToggleButton(
      {required this.label, required this.isActive, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
            color: isActive ? const Color(0xFF4338CA) : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: TextStyle(
                color: isActive ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDestructive;
  const _ActionButton(
      {required this.label,
      required this.icon,
      required this.onTap,
      this.isDestructive = false});
  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? Colors.red.shade700 : const Color(0xFF4338CA);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip({required this.label, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _AddUserDialog extends StatefulWidget {
  const _AddUserDialog();
  @override
  State<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends State<_AddUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;
  Future<void> _addUser() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('users').add({
        'displayName': _nameController.text.trim(),
        'phoneNumber': _phoneController.text.trim(),
        'role': 'user',
        'createdAt': Timestamp.now(),
      });
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error adding user: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Add New User"),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Full Name"),
              validator: (v) => v!.isEmpty ? "Name is required" : null,
            ),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: "Phone Number"),
              keyboardType: TextInputType.phone,
              validator: (v) => v!.isEmpty ? "Phone is required" : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isLoading ? null : _addUser,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Add User"),
        )
      ],
    );
  }
}

class _StarRatingDisplay extends StatelessWidget {
  final double rating;
  const _StarRatingDisplay({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(Icons.star, color: Colors.amber, size: 16);
        } else if (index < rating) {
          return const Icon(Icons.star_half, color: Colors.amber, size: 16);
        } else {
          return const Icon(Icons.star_border, color: Colors.amber, size: 16);
        }
      }),
    );
  }
}

// NEW WIDGET: A full-screen map for picking a location
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  // Default to Hargeisa if location is unavailable
  static const _initialPosition = LatLng(9.5623, 44.0653);

  LatLng? _pickedLocation;
  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return; // User denied permissions
      }
      Position position = await Geolocator.getCurrentPosition();
      _mapController?.animateCamera(
        CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)),
      );
    } catch (e) {
      // Could not get location, map will remain at default
    }
  }

  void _selectLocation(LatLng position) {
    setState(() {
      _pickedLocation = position;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick Location'),
        actions: [
          if (_pickedLocation != null)
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: () => Navigator.of(context).pop(_pickedLocation),
            ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: const CameraPosition(
          target: _initialPosition,
          zoom: 14.0,
        ),
        onMapCreated: (controller) {
          _mapController = controller;
        },
        onTap: _selectLocation,
        markers: (_pickedLocation == null)
            ? {}
            : {
                Marker(
                  markerId: const MarkerId('m1'),
                  position: _pickedLocation!,
                  infoWindow: const InfoWindow(title: 'Selected Location'),
                ),
              },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _getCurrentLocation,
        tooltip: 'My Location',
        child: const Icon(Icons.my_location),
      ),
    );
  }
}
*/

// lib/src/features/admin/screens/maindash.dart
// This is a simplified version focusing on the problematic Booking instantiation.
// You will need to integrate this corrected snippet into your full maindash.dart file.

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/features/hotels/hotelview.dart'
    show Booking; // Assuming Booking is imported from hotelview.dart
import 'package:intl/intl.dart';

// ... (other imports and widgets in your maindash.dart file) ...

// Example snippet from maindash.dart where the error occurred (around line 537)
// This is likely within a StreamBuilder or FutureBuilder that fetches bookings.

// Assuming this is inside a builder function that provides `snapshot`
// For instance:
/*
StreamBuilder<QuerySnapshot>(
  stream: FirebaseFirestore.instance.collection('bookings').snapshots(),
  builder: (context, snapshot) {
    if (snapshot.hasData) {
      final bookings = snapshot.data!.docs.map((doc) {
        // ... (existing code before the problematic line) ...
*/

// FIX: Add the 'userId' parameter to the Booking constructor
// This is the problematic block you provided:
// final data = doc.data() as Map<String, dynamic>;
// return Booking(
//   id: doc.id,
//   hotelId: data['hotelId'] ?? '',
//   hotelName: data['hotelName'] ?? '',
//   roomId: data['roomId'] ?? '',
//   roomName: data['roomName'] ?? '',
//   userName: data['userName'] ?? '',
//   userPhone: data['userPhone'] ?? '',
//   checkInDate: (data['checkInDate'] as Timestamp).toDate(),
//   checkOutDate: (data['checkOutDate'] as Timestamp).toDate(),
//   adults: data['adults'] ?? 0,
//   children: data['children'] ?? 0,
//   roomsBooked: data['roomsBooked'] ?? 0,
//   totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
//   paymentStatus: data['paymentStatus'] ?? 'pending',
//   paymentMethod: data['paymentMethod'] as String?,
//   createdAt: (data['createdAt'] as Timestamp).toDate(),
// );

// The corrected way to parse the document to a Booking object:
// You should replace the entire block above with this single line:
// This uses the factory method which handles all required fields, including 'userId'.
// This is the most robust way to create Booking objects from Firestore documents.

// Assuming 'doc' is a DocumentSnapshot from your Firestore query
// You should find the line that starts with 'return Booking(' and replace it.
// For example, if your code looks like this:
/*
final bookings = snapshot.data!.docs.map((doc) {
  final data = doc.data() as Map<String, dynamic>;
  return Booking(
    id: doc.id,
    hotelId: data['hotelId'],
    // ... other fields ...
  );
}).toList();
*/
// You should change it to:

// ... (rest of your maindash.dart file) ...

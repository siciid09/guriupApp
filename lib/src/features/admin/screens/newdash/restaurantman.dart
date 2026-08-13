import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/admin/screens/newdash/AddEditMenuItemPage.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Update these imports to match your actual project paths ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_restaurant.dart';
//import 'package:guriup/src/features/admin/screens/newdash/manage_menu_screen.dart';

class RestaurantManScreen extends StatefulWidget {
  const RestaurantManScreen({super.key});

  @override
  State<RestaurantManScreen> createState() => _RestaurantManScreenState();
}

class _RestaurantManScreenState extends State<RestaurantManScreen> {
  String? _managedHotelId;
  bool _isLoading = true;

  // --- SEARCH FIX STATE ---
  bool _isSearching = false;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchAdminData();
  }

  Future<void> _fetchAdminData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          _managedHotelId = doc.data()?['managedHotelId'];
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: const Center(child: CircularProgressIndicator()));
    }

    if (_managedHotelId == null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
            child: Text("No Hotel Assigned to this Admin.",
                style: GoogleFonts.poppins(color: Colors.grey, fontSize: 16))),
      );
    }

    return DefaultTabController(
      length: 4, // ✅ KDS FIX: Increased to 4 to make room for Live Orders
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          automaticallyImplyLeading: false, // NO BACK BUTTON
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          toolbarHeight: 70,
          // --- SEARCH BAR FIX ---
          title: _isSearching
              ? TextField(
                  autofocus: true,
                  style: GoogleFonts.poppins(
                      color: theme.textTheme.bodyLarge?.color),
                  decoration: InputDecoration(
                      hintText: "Search restaurants...",
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      border: InputBorder.none),
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.toLowerCase()),
                )
              : Text("Dining Hub",
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 26,
                      color: theme.textTheme.bodyLarge?.color)),
          actions: [
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.grey[200],
                    shape: BoxShape.circle),
                child:
                    Icon(_isSearching ? Icons.close : Icons.search, size: 20),
              ),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) _searchQuery = ""; // Reset on close
                });
              },
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.grey[200],
                        shape: BoxShape.circle),
                    child: const Icon(Icons.notifications_none, size: 20),
                  ),
                  Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                              color: Colors.red, shape: BoxShape.circle))),
                ],
              ),
              onPressed: () {},
            ),
            const SizedBox(width: 16),
          ],
          bottom: TabBar(
            labelColor: Colors.blue,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Colors.blue,
            indicatorWeight: 4,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle:
                GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14),
            unselectedLabelStyle:
                GoogleFonts.poppins(fontWeight: FontWeight.w500, fontSize: 14),
            tabs: const [
              Tab(text: "Locations"),
              Tab(text: "All Menus"),
              Tab(text: "Table Bookings"),
              Tab(text: "Live Orders"), // ✅ THE KDS TAB
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _LocationsTab(hotelId: _managedHotelId!, searchQuery: _searchQuery),
            _AllMenusTab(hotelId: _managedHotelId!),
            BookingsTab(hotelId: _managedHotelId!),
            LiveOrdersTab(hotelId: _managedHotelId!), // ✅ THE KDS SCREEN
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 0: LOCATIONS (Restaurants)
// ============================================================================
class _LocationsTab extends StatelessWidget {
  final String hotelId;
  final String searchQuery;
  const _LocationsTab({required this.hotelId, this.searchQuery = ""});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(hotelId)
          .collection('restaurants')
          .where('status', isNotEqualTo: 'archived')
          // LIMIT REMOVED: You cannot do client-side search if you limit the backend query.
          // Hotels rarely have > 50 restaurants, so fetching all here is safe and cheap.
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());

        final allDocs = snapshot.data?.docs ?? [];

        // --- SEARCH FILTER APPLIED HERE ---
        final docs = allDocs.where((doc) {
          if (searchQuery.isEmpty) return true;
          final name = (doc.data() as Map<String, dynamic>)['name']
                  ?.toString()
                  .toLowerCase() ??
              '';
          return name.contains(searchQuery);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Modern Add Button
            InkWell(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AddEditRestaurantPage(hotelId: hotelId))),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFF0052D4),
                    Color(0xFF4364F7),
                    Color(0xFF6FB1FC)
                  ]),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.blue.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 6))
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_business,
                        color: Colors.white, size: 24),
                    const SizedBox(width: 12),
                    Text("Add New Restaurant",
                        style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            if (docs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                    child: Text("No restaurants active. Add one above.",
                        style: GoogleFonts.poppins(color: Colors.grey))),
              ),

            ...docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final images = List<String>.from(data['images'] ?? []);

              return Container(
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 15,
                            offset: const Offset(0, 8))
                    ]),
                child: Column(
                  children: [
                    // Banner Image
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      child: images.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: images.first,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover)
                          : Container(
                              height: 140,
                              width: double.infinity,
                              color:
                                  isDark ? Colors.grey[800] : Colors.grey[200],
                              child: const Icon(Icons.restaurant,
                                  size: 40, color: Colors.grey)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                  child: Text(data['name'] ?? 'Unnamed',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 20),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8)),
                                child: Text("ACTIVE",
                                    style: GoogleFonts.poppins(
                                        color: Colors.green,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold)),
                              )
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                              "${data['cuisineType'] ?? 'Cuisine'} • ${data['priceLevel'] ?? '\$\$'}",
                              style: GoogleFonts.poppins(
                                  fontSize: 13, color: Colors.grey)),
                          const SizedBox(height: 4),
                          // ADDED: Internal Location and Extension
                          Row(
                            children: [
                              const Icon(Icons.location_on,
                                  size: 14, color: Colors.blue),
                              const SizedBox(width: 4),
                              Text(
                                  data['internalLocation']
                                              ?.toString()
                                              .isNotEmpty ==
                                          true
                                      ? data['internalLocation']
                                      : "Location not set",
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(width: 12),
                              const Icon(Icons.phone,
                                  size: 14, color: Colors.green),
                              const SizedBox(width: 4),
                              Text(
                                  data['roomExtension']
                                              ?.toString()
                                              .isNotEmpty ==
                                          true
                                      ? "Ext. ${data['roomExtension']}"
                                      : "No Ext.",
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12))),
                                  onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => AddEditRestaurantPage(
                                              hotelId: hotelId,
                                              restaurantId: doc.id))),
                                  icon: const Icon(Icons.edit, size: 18),
                                  label: Text("Settings",
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.black,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12))),
                                  onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => ManageMenuScreen(
                                              hotelId: hotelId,
                                              restaurantId: doc.id,
                                              restaurantName:
                                                  data['name'] ?? ''))),
                                  icon: const Icon(Icons.menu_book, size: 18),
                                  label: Text("Menu",
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold)),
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
            }),
            const SizedBox(height: 60), // Bottom padding
          ],
        );
      },
    );
  }
}

// ============================================================================
// TAB 1: ALL MENUS (Super Modern Accordion)
// ============================================================================
class _AllMenusTab extends StatelessWidget {
  final String hotelId;
  const _AllMenusTab({required this.hotelId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(hotelId)
          .collection('restaurants')
          .where('status', isNotEqualTo: 'archived')
          // LIMIT REMOVED: You cannot do client-side search if you limit the backend query.
          // Hotels rarely have > 50 restaurants, so fetching all here is safe and cheap.
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        final restaurants = snapshot.data?.docs ?? [];

        if (restaurants.isEmpty) {
          return Center(
              child: Text("No restaurants found to build menus.",
                  style: GoogleFonts.poppins(color: Colors.grey)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: restaurants.length,
          itemBuilder: (context, index) {
            final restDoc = restaurants[index];
            final restData = restDoc.data() as Map<String, dynamic>;

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
              ),
              child: Theme(
                data: theme.copyWith(
                    dividerColor: Colors
                        .transparent), // Removes the ugly divider line in ExpansionTile
                child: ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12)),
                    child:
                        const Icon(Icons.restaurant_menu, color: Colors.orange),
                  ),
                  title: Text(restData['name'] ?? 'Restaurant',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Text("Expand to view all items",
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey)),
                  children: [
                    Container(
                        height: 1,
                        color: isDark
                            ? Colors.grey[800]
                            : Colors.grey[200]), // Custom divider
                    // CHANGED TO FUTUREBUILDER: Prevents the N+1 WebSocket billing nightmare.
                    // This fetches the menu once when expanded, instead of keeping a constant live stream.
                    FutureBuilder<QuerySnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('hotels')
                          .doc(hotelId)
                          .collection('restaurants')
                          .doc(restDoc.id)
                          .collection('menuItems')
                          .orderBy('category')
                          .limit(50)
                          .get(),
                      builder: (context, menuSnap) {
                        if (menuSnap.connectionState == ConnectionState.waiting)
                          return const Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator());

                        final items = menuSnap.data?.docs ?? [];

                        if (items.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                const Icon(Icons.fastfood_outlined,
                                    color: Colors.grey, size: 40),
                                const SizedBox(height: 12),
                                Text("Menu is empty.",
                                    style: GoogleFonts.poppins(
                                        color: Colors.grey)),
                                const SizedBox(height: 12),
                                TextButton.icon(
                                    onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => ManageMenuScreen(
                                                hotelId: hotelId,
                                                restaurantId: restDoc.id,
                                                restaurantName:
                                                    restData['name'] ?? ''))),
                                    icon: const Icon(Icons.add),
                                    label: const Text("Add First Item"))
                              ],
                            ),
                          );
                        }

                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color:
                                  isDark ? Colors.grey[800] : Colors.grey[100]),
                          itemBuilder: (context, i) {
                            final itemDoc = items[i];
                            final itemData =
                                itemDoc.data() as Map<String, dynamic>;
                            final isAvailable = itemData['isAvailable'] ?? true;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 8),
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: itemData['imageUrl'] != null &&
                                        itemData['imageUrl']
                                            .toString()
                                            .isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: itemData['imageUrl'],
                                        width: 50,
                                        height: 50,
                                        fit: BoxFit.cover,
                                        color: isAvailable ? null : Colors.grey,
                                        colorBlendMode: isAvailable
                                            ? null
                                            : BlendMode.saturation)
                                    : Container(
                                        width: 50,
                                        height: 50,
                                        color: isDark
                                            ? Colors.grey[800]
                                            : Colors.grey[200],
                                        child: const Icon(Icons.fastfood,
                                            size: 20, color: Colors.grey)),
                              ),
                              title: Text(itemData['name'] ?? '',
                                  style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      decoration: isAvailable
                                          ? null
                                          : TextDecoration.lineThrough)),
                              subtitle: Text(
                                  "\$${itemData['price'] ?? 0.00} • ${itemData['category'] ?? ''}",
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: isAvailable
                                          ? Colors.green
                                          : Colors.grey)),
                              trailing: IconButton(
                                icon: const Icon(Icons.edit_note,
                                    color: Colors.blue),
                                onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => ManageMenuScreen(
                                            hotelId: hotelId,
                                            restaurantId: restDoc.id,
                                            restaurantName:
                                                restData['name'] ?? ''))),
                              ),
                            );
                          },
                        );
                      },
                    )
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================================
// TAB 2: BOOKINGS (The Swipe-to-Action Mobile UI)
// ============================================================================
class BookingsTab extends StatefulWidget {
  final String hotelId;
  const BookingsTab({super.key, required this.hotelId});

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  String _selectedFilter = 'All';
  DateTime _selectedDate = DateTime.now(); // For Date filtering

  // --- SWIPE DESYNC FIX: Optimistic UI state to hide items mid-swipe ---
  final Set<String> _hiddenBookings = {};

  // --- ACTIONS ---
  Future<void> _updateBookingStatus(String bookingId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('restaurant_bookings')
          .doc(bookingId)
          .update({'status': newStatus});
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  // --- BOTTOM SHEETS ---
  void _openAddBookingSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ManualBookingForm(
          hotelId: widget.hotelId, selectedDate: _selectedDate),
    );
  }

  void _showBookingDetails(Map<String, dynamic> data, String bookingId) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Booking Details",
                    style: GoogleFonts.poppins(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                _buildStatusBadge(data['status'] ?? 'pending'),
              ],
            ),
            const Divider(height: 32),

            // Customer Section
            Text("CUSTOMER INFO",
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.withOpacity(0.2))),
              child: Row(
                children: [
                  const CircleAvatar(
                      backgroundColor: Colors.blue,
                      radius: 24,
                      child: Icon(Icons.person, color: Colors.white)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['customerName'] ?? 'Guest',
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(data['customerPhone'] ?? 'No Phone',
                            style: GoogleFonts.poppins(color: Colors.grey)),
                      ],
                    ),
                  ),
                  IconButton(
                      style: IconButton.styleFrom(
                          backgroundColor: Colors.green.withOpacity(0.1)),
                      icon: const Icon(Icons.phone, color: Colors.green),
                      onPressed: () {} // TODO: URL Launcher tel://
                      ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Booking Details
            Text("RESERVATION INFO",
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.withOpacity(0.2))),
              child: Column(
                children: [
                  _buildDetailRow(Icons.restaurant, "Restaurant",
                      data['restaurantName'] ?? 'Unknown'),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1)),
                  _buildDetailRow(
                      Icons.calendar_today,
                      "Date & Time",
                      data['bookingTime'] != null
                          ? DateFormat('MMM dd, yyyy • hh:mm a').format(
                              (data['bookingTime'] as Timestamp).toDate())
                          : 'Unknown'),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1)),
                  _buildDetailRow(Icons.people, "Party Size",
                      "${data['guestCount'] ?? 2} Guests"),
                  if (data['specialRequests'] != null &&
                      data['specialRequests'].toString().isNotEmpty) ...[
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1)),
                    _buildDetailRow(Icons.note_alt_outlined, "Notes",
                        data['specialRequests']),
                  ]
                ],
              ),
            ),

            const Spacer(),

            // Sticky Bottom Actions
            if (data['status'] == 'pending') ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      onPressed: () {
                        _updateBookingStatus(bookingId, 'cancelled');
                        Navigator.pop(context);
                      },
                      child: Text("DECLINE",
                          style:
                              GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      onPressed: () {
                        _updateBookingStatus(bookingId, 'confirmed');
                        Navigator.pop(context);
                      },
                      child: Text("CONFIRM",
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              )
            ] else if (data['status'] == 'confirmed') ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: () {
                    _updateBookingStatus(
                        bookingId, 'completed'); // Mark as seated/completed
                    Navigator.pop(context);
                  },
                  child: Text("MARK AS SEATED",
                      style: GoogleFonts.poppins(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              )
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.grey, size: 20),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: GoogleFonts.poppins(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 2),
              Text(value,
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold, fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Filter range for "Today" / Selected Date
    final startOfDay =
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.black,
        onPressed: _openAddBookingSheet,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text("Add Booking",
            style: GoogleFonts.poppins(
                color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('restaurant_bookings')
            .where('hotelId', isEqualTo: widget.hotelId)
            .orderBy('bookingTime', descending: true)
            .limit(
                100) // <-- FIX: Restricts historical bookings from bloating memory
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());

          final allDocs = snapshot.data?.docs ?? [];

          // 1. Filter by Selected Date
          final dateFilteredDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            if (data['bookingTime'] == null) return false;
            final date = (data['bookingTime'] as Timestamp).toDate();
            return date.isAfter(startOfDay) && date.isBefore(endOfDay);
          }).toList();

          // 2. Calculate Stats based on Date Filter
          int total = dateFilteredDocs.length;
          int confirmed = dateFilteredDocs
              .where((d) => (d.data() as Map)['status'] == 'confirmed')
              .length;
          int pending = dateFilteredDocs
              .where((d) => (d.data() as Map)['status'] == 'pending')
              .length;
          int cancelled = dateFilteredDocs
              .where((d) => (d.data() as Map)['status'] == 'cancelled')
              .length;

          // 3. Final Filter for ListView (including Optimistic UI)
          final finalDocs = dateFilteredDocs.where((d) {
            if (_hiddenBookings.contains(d.id))
              return false; // Hide swiped items
            if (_selectedFilter == 'All') return true;
            return (d.data() as Map)['status'] == _selectedFilter.toLowerCase();
          }).toList();

          return Column(
            children: [
              // DATE PICKER HEADER
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Overview",
                        style: GoogleFonts.poppins(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: isDark ? Colors.grey[800] : Colors.grey[200],
                            borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today,
                                size: 14, color: Colors.blue),
                            const SizedBox(width: 8),
                            Text(
                                DateFormat('MMM dd, yyyy')
                                    .format(_selectedDate),
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.blue)),
                            const Icon(Icons.arrow_drop_down,
                                color: Colors.blue),
                          ],
                        ),
                      ),
                    )
                  ],
                ),
              ),

              // QUICK STATS (Horizontal Scroll)
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildStatCard(
                        "Total",
                        "$total",
                        Colors.blue,
                        _selectedFilter == 'All',
                        () => setState(() => _selectedFilter = 'All'),
                        theme),
                    _buildStatCard(
                        "Pending",
                        "$pending",
                        Colors.orange,
                        _selectedFilter == 'Pending',
                        () => setState(() => _selectedFilter = 'Pending'),
                        theme),
                    _buildStatCard(
                        "Confirmed",
                        "$confirmed",
                        Colors.green,
                        _selectedFilter == 'Confirmed',
                        () => setState(() => _selectedFilter = 'Confirmed'),
                        theme),
                    _buildStatCard(
                        "Cancelled",
                        "$cancelled",
                        Colors.red,
                        _selectedFilter == 'Cancelled',
                        () => setState(() => _selectedFilter = 'Cancelled'),
                        theme),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // BOOKING LIST (Swipeable Cards)
              Expanded(
                child: finalDocs.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.event_busy,
                                size: 60, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text("No $_selectedFilter bookings for this date.",
                                style: GoogleFonts.poppins(
                                    color: Colors.grey, fontSize: 16)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(
                            left: 20,
                            right: 20,
                            bottom: 120), // Bottom padding for FAB
                        itemCount: finalDocs.length,
                        itemBuilder: (context, index) {
                          final doc = finalDocs[index];
                          final data = doc.data() as Map<String, dynamic>;
                          final status = data['status'] ?? 'pending';

                          return Dismissible(
                            key: Key(doc.id),
                            direction: status == 'pending'
                                ? DismissDirection.horizontal
                                : DismissDirection.none, // Only swipe pending
                            background: _buildSwipeBackground(Colors.green,
                                Icons.check, "CONFIRM", Alignment.centerLeft),
                            secondaryBackground: _buildSwipeBackground(
                                Colors.red,
                                Icons.close,
                                "CANCEL",
                                Alignment.centerRight),
                            onDismissed: (direction) {
                              if (direction == DismissDirection.startToEnd) {
                                _updateBookingStatus(doc.id, 'confirmed');
                              } else {
                                _updateBookingStatus(doc.id, 'cancelled');
                              }
                            },
                            confirmDismiss: (direction) async {
                              setState(() => _hiddenBookings.add(
                                  doc.id)); // Optimistic update fixes glitch
                              return true;
                            },
                            child: GestureDetector(
                              onTap: () => _showBookingDetails(data, doc.id),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: isDark
                                            ? Colors.grey[800]!
                                            : Colors.grey[200]!),
                                    boxShadow: [
                                      if (!isDark)
                                        BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.04),
                                            blurRadius: 10,
                                            offset: const Offset(0, 5))
                                    ]),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                            child: Text(
                                                data['customerName'] ?? 'Guest',
                                                style: GoogleFonts.poppins(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 18),
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis)),
                                        _buildStatusBadge(status),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                                color: Colors.blue
                                                    .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                            child: const Icon(Icons.access_time,
                                                size: 16, color: Colors.blue)),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                                data['bookingTime'] != null
                                                    ? DateFormat('hh:mm a')
                                                        .format(
                                                            (data['bookingTime']
                                                                    as Timestamp)
                                                                .toDate())
                                                    : 'Time',
                                                style: GoogleFonts.poppins(
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            Text(
                                                data['restaurantName'] ??
                                                    'Restaurant',
                                                style: GoogleFonts.poppins(
                                                    fontSize: 12,
                                                    color: Colors.grey)),
                                          ],
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.grey[800]
                                                  : Colors.grey[100],
                                              borderRadius:
                                                  BorderRadius.circular(20)),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.people,
                                                  size: 14, color: Colors.grey),
                                              const SizedBox(width: 6),
                                              Text("${data['guestCount'] ?? 2}",
                                                  style: GoogleFonts.poppins(
                                                      fontWeight:
                                                          FontWeight.bold)),
                                            ],
                                          ),
                                        )
                                      ],
                                    ),
                                    if (status == 'pending') ...[
                                      const SizedBox(height: 16),
                                      Text(
                                          "Swipe right to Confirm, left to Decline ⟷",
                                          style: GoogleFonts.poppins(
                                              fontSize: 10,
                                              color: Colors.grey,
                                              fontStyle: FontStyle.italic)),
                                    ]
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSwipeBackground(
      Color color, IconData icon, String text, Alignment alignment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 32),
          const SizedBox(height: 4),
          Text(text,
              style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String count, Color color,
      bool isSelected, VoidCallback onTap, ThemeData theme) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 100,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? color : theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isSelected ? color : Colors.grey.withOpacity(0.2)),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                      color: color.withOpacity(0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ]
              : [],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(count,
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? Colors.white
                        : theme.textTheme.bodyLarge?.color)),
            Text(title,
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: isSelected ? Colors.white : Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    switch (status.toLowerCase()) {
      case 'confirmed':
        color = Colors.green;
        break;
      case 'pending':
        color = Colors.orange;
        break;
      case 'cancelled':
        color = Colors.red;
        break;
      case 'completed':
        color = Colors.blue;
        break;
      default:
        color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20)),
      child: Text(status.toUpperCase(),
          style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: 1.0)),
    );
  }
}

// ============================================================================
// MANUAL ADD BOOKING FORM (Triggered by FAB)
// ============================================================================
class _ManualBookingForm extends StatefulWidget {
  final String hotelId;
  final DateTime selectedDate;
  const _ManualBookingForm({required this.hotelId, required this.selectedDate});

  @override
  State<_ManualBookingForm> createState() => _ManualBookingFormState();
}

class _ManualBookingFormState extends State<_ManualBookingForm> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _guestsCtrl = TextEditingController(text: "2");
  final _notesCtrl = TextEditingController();

  String? _selectedRestaurantId;
  String? _selectedRestaurantName;
  TimeOfDay _selectedTime = TimeOfDay.now();

  // ADDED: Room Service Context
  String _bookingType = 'dine_in'; // 'dine_in' or 'room_service'
  final _roomNumberCtrl = TextEditingController();

  Future<void> _submitManualBooking() async {
    if (!_formKey.currentState!.validate() || _selectedRestaurantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "Please fill all required fields and select a restaurant.")));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final bookingDateTime = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final requestedGuests = int.tryParse(_guestsCtrl.text) ?? 2;

      // --- MANUAL BOOKING VALIDATION FIX (CAPACITY CHECK) ---
      // 1. FETCH DYNAMIC CAPACITY (Fixes hardcoded 50)
      final restDoc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('restaurants')
          .doc(_selectedRestaurantId)
          .get();

      final int maxCapacity =
          (restDoc.data()?['tableCapacity'] as num?)?.toInt() ?? 0;

      // 2. CAPACITY CHECK (Only applies to Dine-in, room service doesn't take up tables)
      if (_bookingType == 'dine_in' && maxCapacity > 0) {
        final activeBookingsSnap = await FirebaseFirestore.instance
            .collection('restaurant_bookings')
            .where('restaurantId', isEqualTo: _selectedRestaurantId)
            .where('status', whereIn: ['confirmed', 'seated']).get();

        int currentGuestsAtTime = 0;
        for (var doc in activeBookingsSnap.docs) {
          final data = doc.data();
          if (data['bookingTime'] != null &&
              data['bookingType'] != 'room_service') {
            final existingTime = (data['bookingTime'] as Timestamp).toDate();
            if (existingTime.difference(bookingDateTime).inMinutes.abs() < 90) {
              currentGuestsAtTime += (data['guestCount'] as num?)?.toInt() ?? 2;
            }
          }
        }

        if (currentGuestsAtTime + requestedGuests > maxCapacity) {
          throw Exception(
              "Over capacity! Restaurant max is $maxCapacity. Currently $currentGuestsAtTime booked.");
        }
      }

      // 3. SAVE WITH CONTEXT
      final bookingData = {
        'hotelId': widget.hotelId,
        'restaurantId': _selectedRestaurantId,
        'restaurantName': _selectedRestaurantName,
        'customerName': _nameCtrl.text.trim(),
        'customerPhone': _phoneCtrl.text.trim(),
        'guestCount': _bookingType == 'dine_in'
            ? requestedGuests
            : 1, // Room service doesn't strictly need guest count
        'bookingType': _bookingType, // 'dine_in' or 'room_service'
        'roomNumber':
            _bookingType == 'room_service' ? _roomNumberCtrl.text.trim() : '',
        'specialRequests': _notesCtrl.text.trim(),
        'bookingTime': Timestamp.fromDate(bookingDateTime),
        'status': 'confirmed',
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'admin_manual'
      };

      await FirebaseFirestore.instance
          .collection('restaurant_bookings')
          .add(bookingData);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Booking Added Successfully"),
            backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString().replaceAll("Exception: ", "")),
            backgroundColor: Colors.red));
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Text("Add Walk-in / Call Reservation",
                style: GoogleFonts.poppins(
                    fontSize: 20, fontWeight: FontWeight.bold)),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Restaurant Dropdown Stream
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('hotels')
                          .doc(widget.hotelId)
                          .collection('restaurants')
                          .where('status', isNotEqualTo: 'archived')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData)
                          return const LinearProgressIndicator();
                        final rests = snapshot.data!.docs;
                        return DropdownButtonFormField<String>(
                          value: _selectedRestaurantId,
                          decoration: InputDecoration(
                              labelText: "Select Restaurant *",
                              filled: true,
                              fillColor:
                                  isDark ? Colors.grey[900] : Colors.grey[100],
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none)),
                          items: rests
                              .map((doc) => DropdownMenuItem(
                                  value: doc.id,
                                  child: Text((doc.data() as Map)['name'])))
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedRestaurantId = val;
                              _selectedRestaurantName = rests
                                  .firstWhere((d) => d.id == val)
                                  .get('name');
                            });
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Inputs
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                          labelText: "Guest Name *",
                          filled: true,
                          fillColor:
                              isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none)),
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                          labelText: "Phone Number",
                          filled: true,
                          fillColor:
                              isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none)),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _guestsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                                labelText: "Guests *",
                                filled: true,
                                fillColor: isDark
                                    ? Colors.grey[900]
                                    : Colors.grey[100],
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide.none)),
                            validator: (v) => v!.isEmpty ? "Required" : null,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: () async {
                              final time = await showTimePicker(
                                  context: context, initialTime: _selectedTime);
                              if (time != null)
                                setState(() => _selectedTime = time);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 20, horizontal: 16),
                              decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.grey[900]
                                      : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(16)),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Time: ${_selectedTime.format(context)}",
                                      style: GoogleFonts.poppins(fontSize: 16)),
                                  const Icon(Icons.access_time,
                                      color: Colors.blue),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                          labelText: "Special Notes / Allergies",
                          filled: true,
                          fillColor:
                              isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none)),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Button
            Container(
              padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24),
              decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5))
                  ]),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: _isLoading ? null : _submitManualBooking,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text("CONFIRM BOOKING",
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 1.2)),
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
// 3. LIVE ORDERS TAB (Real-Time Kitchen Display System / Room Service)
// ============================================================================
class LiveOrdersTab extends StatefulWidget {
  final String hotelId;
  const LiveOrdersTab({super.key, required this.hotelId});

  @override
  State<LiveOrdersTab> createState() => _LiveOrdersTabState();
}

class _LiveOrdersTabState extends State<LiveOrdersTab> {
  // Update status (This triggers the Cloud Function to deduct inventory & WhatsApp the guest!)
  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    await FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotelId)
        .collection('room_service_orders')
        .doc(orderId)
        .update(
            {'status': newStatus, 'updatedAt': FieldValue.serverTimestamp()});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('room_service_orders')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt',
              descending:
                  false) // Oldest first (like a real kitchen ticket queue)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final orders = snapshot.data?.docs ?? [];

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline,
                    size: 80, color: Colors.green.withOpacity(0.5)),
                const SizedBox(height: 16),
                Text("Kitchen is clear!",
                    style:
                        GoogleFonts.poppins(fontSize: 20, color: Colors.grey)),
                Text("Waiting for new room service orders...",
                    style: GoogleFonts.poppins(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final doc = orders[index];
            final data = doc.data() as Map<String, dynamic>;
            final items = List<Map<String, dynamic>>.from(data['items'] ?? []);

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: Colors.orange.withOpacity(0.5), width: 2),
                boxShadow: [
                  BoxShadow(
                      color: Colors.orange.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5))
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.orange,
                            borderRadius: BorderRadius.circular(20)),
                        child: Text("NEW ORDER",
                            style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10)),
                      ),
                      Text(
                          // ✅ FIXED: Using the new unified delivery location field
                          data['deliveryLocation'] != null
                              ? "${data['deliveryLocation']}"
                              : "Table Order",
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold, fontSize: 18)),
                    ],
                  ),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider()),

                  // List out the food items ordered
                  ...items.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("${item['quantity']}x",
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(item['name'] ?? 'Item',
                                    style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600))),
                            Text("\$${item['price']}",
                                style: GoogleFonts.poppins(color: Colors.grey)),
                          ],
                        ),
                      )),

                  if (data['notes'] != null &&
                      data['notes'].toString().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Colors.red, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text("Note: ${data['notes']}",
                                  style: GoogleFonts.poppins(
                                      color: Colors.red,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold))),
                        ],
                      ),
                    )
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: () =>
                              _updateOrderStatus(doc.id, 'cancelled'),
                          child: Text("REJECT",
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: () => _updateOrderStatus(doc.id,
                              'preparing'), // Triggers Cloud Function for inventory/WhatsApp!
                          child: Text("ACCEPT & PREPARE",
                              style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  )
                ],
              ),
            );
          },
        );
      },
    );
  }
}
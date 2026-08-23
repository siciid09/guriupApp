import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/newdash/AddEditMenuItemPage.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Update these imports to match your actual project paths ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_restaurant.dart';
//import 'package:guriup/src/features/admin/screens/newdash/manage_menu_screen.dart';

// --- MODERN BRANDING COLORS ---
const Color thickBlue = Color(0xFF0052FF); // Premium Thick Blue
const Color thickBlueLight = Color(0xFFE5EDFF);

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
      final userData = await ApiService.getUserProfile(user.uid);
      if (userData != null && mounted) {
        setState(() {
          _managedHotelId = userData['managedHotelId'];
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
          body: const Center(child: CircularProgressIndicator(color: thickBlue)));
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
      length: 4, 
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          toolbarHeight: 80,
          title: _isSearching
              ? TextField(
                  autofocus: true,
                  style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                      hintText: "Search restaurants...",
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      border: InputBorder.none),
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.toLowerCase()),
                )
              : Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: thickBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.restaurant_rounded, color: thickBlue, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Text("Dining Hub",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w800,
                            fontSize: 26,
                            letterSpacing: -0.5,
                            color: theme.textTheme.bodyLarge?.color)),
                  ],
                ),
          actions: [
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.grey[100],
                    borderRadius: BorderRadius.circular(14)),
                child: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded, size: 22, color: isDark ? Colors.white : Colors.black87),
              ),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) _searchQuery = ""; 
                });
              },
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.grey[100],
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.notifications_none_rounded, size: 22, color: isDark ? Colors.white : Colors.black87),
                  ),
                  Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                              color: thickBlue, 
                              shape: BoxShape.circle,
                              border: Border.all(color: theme.scaffoldBackgroundColor, width: 2)))),
                ],
              ),
              onPressed: () {},
            ),
            const SizedBox(width: 16),
          ],
          bottom: TabBar(
            splashFactory: NoSplash.splashFactory,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            indicator: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: isDark ? thickBlue.withOpacity(0.3) : thickBlue,
              boxShadow: isDark ? [] : [
                BoxShadow(color: thickBlue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))
              ],
            ),
            labelColor: isDark ? thickBlue : Colors.white,
            unselectedLabelColor: Colors.grey,
            labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.2),
            unselectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
            tabs: const [
              Tab(text: "Locations"),
              Tab(text: "Menus"),
              Tab(text: "Bookings"),
              Tab(text: "Orders"), 
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _LocationsTab(hotelId: _managedHotelId!, searchQuery: _searchQuery),
            _AllMenusTab(hotelId: _managedHotelId!),
            BookingsTab(hotelId: _managedHotelId!),
            LiveOrdersTab(hotelId: _managedHotelId!), 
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

    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getRestaurants(hotelId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: thickBlue));
        }

        final allDocs = snapshot.data?.data ?? [];
        final docs = allDocs.where((data) {
          if (data['status'] == 'archived') return false;
          if (searchQuery.isEmpty) return true;
          final name = data['name']?.toString().toLowerCase() ?? '';
          return name.contains(searchQuery);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // --- SUPER MODERN ADD BUTTON ---
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AddEditRestaurantPage(hotelId: hotelId))
                );
              },
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: thickBlue,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: thickBlue.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 8))
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 16),
                    Text("Create New Restaurant",
                        style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            letterSpacing: 0.5)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            if (docs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                    child: Text("No active restaurants. Add your first location.",
                        style: GoogleFonts.poppins(color: Colors.grey, fontWeight: FontWeight.w500))),
              ),

            ...docs.map((data) {
              final String restId = data['_id'] ?? data['id'] ?? '';
              final images = List<String>.from(data['images'] ?? []);

              return Container(
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                        color: isDark ? Colors.grey[800]! : Colors.grey[100]!, width: 1.5),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 24,
                            offset: const Offset(0, 8))
                    ]),
                child: Column(
                  children: [
                    // Banner Image
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                      child: images.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: images.first,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover)
                          : Container(
                              height: 160,
                              width: double.infinity,
                              color: isDark ? Colors.grey[800] : thickBlueLight,
                              child: Icon(Icons.restaurant_rounded, size: 48, color: isDark ? Colors.grey[600] : thickBlue.withOpacity(0.5))),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                  child: Text(data['name'] ?? 'Unnamed',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 22,
                                          letterSpacing: -0.5),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10)),
                                child: Text("ACTIVE",
                                    style: GoogleFonts.poppins(
                                        color: const Color(0xFF10B981),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.0)),
                              )
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                              "${data['cuisineType'] ?? 'Cuisine'} • ${data['priceLevel'] ?? '\$\$'}",
                              style: GoogleFonts.poppins(
                                  fontSize: 14, color: Colors.grey[600], fontWeight: FontWeight.w600)),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.grey[900] : Colors.grey[50],
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.location_on_rounded, size: 18, color: thickBlue),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                      data['internalLocation']?.toString().isNotEmpty == true
                                          ? data['internalLocation']
                                          : "Location not set",
                                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold)),
                                ),
                                Container(width: 1.5, height: 20, color: Colors.grey[300]),
                                const SizedBox(width: 12),
                                const Icon(Icons.phone_rounded, size: 18, color: Color(0xFF10B981)),
                                const SizedBox(width: 8),
                                Text(
                                    data['roomExtension']?.toString().isNotEmpty == true
                                        ? "Ext. ${data['roomExtension']}"
                                        : "No Ext.",
                                    style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      side: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300]!, width: 2),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                  onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => AddEditRestaurantPage(
                                              hotelId: hotelId,
                                              restaurantId: restId))),
                                  icon: const Icon(Icons.tune_rounded, size: 20),
                                  label: Text("Settings",
                                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: thickBlue,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                  onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => ManageMenuScreen(
                                              hotelId: hotelId,
                                              restaurantId: restId,
                                              restaurantName: data['name'] ?? ''))),
                                  icon: const Icon(Icons.menu_book_rounded, size: 20),
                                  label: Text("Edit Menu",
                                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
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
            const SizedBox(height: 80),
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

    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getRestaurants(hotelId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: thickBlue));
        }
        
        final allRestaurants = snapshot.data?.data ?? [];
        final restaurants = allRestaurants.where((r) => r['status'] != 'archived').toList();

        if (restaurants.isEmpty) {
          return Center(
              child: Text("No restaurants found to build menus.",
                  style: GoogleFonts.poppins(color: Colors.grey, fontWeight: FontWeight.w500)));
        }

        return ListView.builder(
          padding: const EdgeInsets.only(left: 24, right: 24, top: 24, bottom: 120),
          itemCount: restaurants.length,
          itemBuilder: (context, index) {
            final restData = restaurants[index];
            final restId = restData['_id'] ?? restData['id'] ?? '';

            return Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!, width: 1.5),
                boxShadow: isDark ? [] : [
                  BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 16, offset: const Offset(0, 6))
                ]
              ),
              child: Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  iconColor: thickBlue,
                  collapsedIconColor: Colors.grey,
                  leading: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: thickBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.restaurant_menu_rounded, color: thickBlue, size: 22),
                  ),
                  title: Text(restData['name'] ?? 'Restaurant',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18)),
                  subtitle: Text("Expand to view menu items",
                      style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                  children: [
                    Container(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[100]), 
                    FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
                      future: HotelApiService().getMenuItems(hotelId: hotelId, restaurantId: restId),
                      builder: (context, menuSnap) {
                        if (menuSnap.connectionState == ConnectionState.waiting) {
                          return const Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(child: CircularProgressIndicator(color: thickBlue)));
                        }

                        final items = menuSnap.data?.data ?? [];

                        if (items.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              children: [
                                Icon(Icons.fastfood_rounded, color: Colors.grey[400], size: 48),
                                const SizedBox(height: 16),
                                Text("Menu is currently empty.",
                                    style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.w500)),
                                const SizedBox(height: 20),
                                FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: thickBlue,
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                                    ),
                                    onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => AddEditMenuItemPage(
                                                hotelId: hotelId,
                                                restaurantId: restId))),
                                    icon: const Icon(Icons.add_rounded, size: 20),
                                    label: Text("Add First Item", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)))
                              ],
                            ),
                          );
                        }

                        return Column(
                          children: [
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: items.length,
                              separatorBuilder: (_, __) => Divider(height: 1, color: isDark ? Colors.grey[800] : Colors.grey[100]),
                              itemBuilder: (context, i) {
                                final itemData = items[i];
                                final isAvailable = itemData['isAvailable'] ?? true;
                                final itemId = itemData['_id'] ?? itemData['id'];

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: itemData['imageUrl'] != null && itemData['imageUrl'].toString().isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: itemData['imageUrl'],
                                            width: 56,
                                            height: 56,
                                            fit: BoxFit.cover,
                                            color: isAvailable ? null : Colors.grey,
                                            colorBlendMode: isAvailable ? null : BlendMode.saturation)
                                        : Container(
                                            width: 56,
                                            height: 56,
                                            color: isDark ? Colors.grey[800] : thickBlueLight,
                                            child: Icon(Icons.fastfood_rounded, size: 24, color: thickBlue.withOpacity(0.5))),
                                  ),
                                  title: Text(itemData['name'] ?? '',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          decoration: isAvailable ? null : TextDecoration.lineThrough)),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4.0),
                                    child: Text(
                                        "\$${itemData['price'] ?? 0.00} • ${itemData['category'] ?? 'General'}",
                                        style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: isAvailable ? const Color(0xFF10B981) : Colors.grey)),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        decoration: BoxDecoration(color: thickBlue.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                                        child: IconButton(
                                          icon: const Icon(Icons.edit_rounded, color: thickBlue, size: 20),
                                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditMenuItemPage(hotelId: hotelId, restaurantId: restId, itemId: itemId, existingData: itemData))),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                                        child: IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                                          onPressed: () async {
                                            await HotelApiService().deleteMenuItem(itemId: itemId, hotelId: hotelId);
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Item deleted. Please refresh the page."), backgroundColor: Colors.red));
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: thickBlue,
                                  minimumSize: const Size(double.infinity, 50),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
                                ),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditMenuItemPage(hotelId: hotelId, restaurantId: restId))),
                                icon: const Icon(Icons.add_rounded, size: 20),
                                label: Text("Add Food Item", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14))
                              ),
                            ),
                          ],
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
  DateTime _selectedDate = DateTime.now(); 
  final Set<String> _hiddenBookings = {};

  Future<void> _updateBookingStatus(String bookingId, String newStatus) async {
    try {
      await HotelApiService().updateBooking(
        bookingId: bookingId,
        hotelId: widget.hotelId,
        updatePayload: {'status': newStatus},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: thickBlue,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Booking Details",
                    style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                _buildStatusBadge(data['status'] ?? 'pending'),
              ],
            ),
            const SizedBox(height: 24),

            Text("CUSTOMER INFO",
                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 1.0)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.withOpacity(0.15)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)]),
              child: Row(
                children: [
                  const CircleAvatar(
                      backgroundColor: thickBlue,
                      radius: 28,
                      child: Icon(Icons.person_rounded, color: Colors.white, size: 28)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['customerName'] ?? 'Guest',
                            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18)),
                        const SizedBox(height: 4),
                        Text(data['customerPhone'] ?? 'No Phone',
                            style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  IconButton(
                      style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981).withOpacity(0.1),
                          padding: const EdgeInsets.all(12)),
                      icon: const Icon(Icons.phone_rounded, color: Color(0xFF10B981)),
                      onPressed: () {} 
                      ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text("RESERVATION INFO",
                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 1.0)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.withOpacity(0.15)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)]),
              child: Column(
                children: [
                  _buildDetailRow(Icons.restaurant_rounded, "Restaurant",
                      data['restaurantName'] ?? 'Unknown'),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1)),
                  _buildDetailRow(
                      Icons.calendar_today_rounded,
                      "Date & Time",
                      data['bookingTime'] != null
                          ? DateFormat('MMM dd, yyyy • hh:mm a').format(
                              data['bookingTime'] is Timestamp 
                                  ? (data['bookingTime'] as Timestamp).toDate() 
                                  : DateTime.tryParse(data['bookingTime'].toString()) ?? DateTime.now())
                          : 'Unknown'),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1)),
                  _buildDetailRow(Icons.people_alt_rounded, "Party Size",
                      "${data['guestCount'] ?? 2} Guests"),
                  if (data['specialRequests'] != null &&
                      data['specialRequests'].toString().isNotEmpty) ...[
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1)),
                    _buildDetailRow(Icons.note_alt_rounded, "Notes",
                        data['specialRequests']),
                  ]
                ],
              ),
            ),

            const Spacer(),

            if (data['status'] == 'pending') ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red, width: 2),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      onPressed: () {
                        _updateBookingStatus(bookingId, 'cancelled');
                        Navigator.pop(context);
                      },
                      child: Text("DECLINE", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: thickBlue,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      onPressed: () {
                        _updateBookingStatus(bookingId, 'confirmed');
                        Navigator.pop(context);
                      },
                      child: Text("CONFIRM", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                  ),
                ],
              )
            ] else if (data['status'] == 'confirmed') ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () {
                    _updateBookingStatus(bookingId, 'completed'); 
                    Navigator.pop(context);
                  },
                  child: Text("MARK AS SEATED", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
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
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: thickBlue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: thickBlue, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15)),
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

    final startOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80.0), // Lifts it above bottom nav
        child: FloatingActionButton.extended(
          backgroundColor: thickBlue,
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          onPressed: _openAddBookingSheet,
          icon: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
          label: Text("New Booking", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
        ),
      ),
      body: FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
        future: HotelApiService().getBookings(hotelId: widget.hotelId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: thickBlue));
          }

          final allDocs = snapshot.data?.data ?? [];

          final dateFilteredDocs = allDocs.where((data) {
            if (data['bookingTime'] == null) return false;
            final dynamic rawTime = data['bookingTime'];
            DateTime? date;
            if (rawTime is Timestamp) {
              date = rawTime.toDate();
            } else {
              date = DateTime.tryParse(rawTime.toString());
            }
            if (date == null) return false;
            return date.isAfter(startOfDay) && date.isBefore(endOfDay);
          }).toList();

          int total = dateFilteredDocs.length;
          int confirmed = dateFilteredDocs.where((d) => (d['status'] ?? '').toString().toLowerCase() == 'confirmed').length;
          int pending = dateFilteredDocs.where((d) => (d['status'] ?? '').toString().toLowerCase() == 'pending').length;
          int cancelled = dateFilteredDocs.where((d) => (d['status'] ?? '').toString().toLowerCase() == 'cancelled').length;

          final finalDocs = dateFilteredDocs.where((d) {
            final id = d['_id'] ?? d['id'] ?? '';
            if (_hiddenBookings.contains(id)) return false; 
            if (_selectedFilter == 'All') return true;
            return (d['status'] ?? '').toString().toLowerCase() == _selectedFilter.toLowerCase();
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Overview", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800)),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                            color: thickBlue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month_rounded, size: 16, color: thickBlue),
                            const SizedBox(width: 8),
                            Text(
                                DateFormat('MMM dd, yyyy').format(_selectedDate),
                                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: thickBlue)),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down_rounded, color: thickBlue, size: 20),
                          ],
                        ),
                      ),
                    )
                  ],
                ),
              ),

              SizedBox(
                height: 110,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _buildStatCard("Total", "$total", thickBlue, _selectedFilter == 'All', () => setState(() => _selectedFilter = 'All'), theme),
                    _buildStatCard("Pending", "$pending", const Color(0xFFF59E0B), _selectedFilter == 'Pending', () => setState(() => _selectedFilter = 'Pending'), theme),
                    _buildStatCard("Confirmed", "$confirmed", const Color(0xFF10B981), _selectedFilter == 'Confirmed', () => setState(() => _selectedFilter = 'Confirmed'), theme),
                    _buildStatCard("Cancelled", "$cancelled", const Color(0xFFEF4444), _selectedFilter == 'Cancelled', () => setState(() => _selectedFilter = 'Cancelled'), theme),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: finalDocs.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.grey[100], shape: BoxShape.circle),
                              child: Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey[400]),
                            ),
                            const SizedBox(height: 20),
                            Text("No $_selectedFilter bookings for this date.",
                                style: GoogleFonts.poppins(color: Colors.grey, fontSize: 16, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(left: 24, right: 24, bottom: 120), 
                        itemCount: finalDocs.length,
                        itemBuilder: (context, index) {
                          final data = finalDocs[index];
                          final String docId = data['_id'] ?? data['id'] ?? '';
                          final status = data['status'] ?? 'pending';

                          return Dismissible(
                            key: Key(docId),
                            direction: status == 'pending' ? DismissDirection.horizontal : DismissDirection.none, 
                            background: _buildSwipeBackground(const Color(0xFF10B981), Icons.check_circle_rounded, "CONFIRM", Alignment.centerLeft),
                            secondaryBackground: _buildSwipeBackground(const Color(0xFFEF4444), Icons.cancel_rounded, "DECLINE", Alignment.centerRight),
                            onDismissed: (direction) {
                              if (direction == DismissDirection.startToEnd) {
                                _updateBookingStatus(docId, 'confirmed');
                              } else {
                                _updateBookingStatus(docId, 'cancelled');
                              }
                            },
                            confirmDismiss: (direction) async {
                              setState(() => _hiddenBookings.add(docId)); 
                              return true;
                            },
                            child: GestureDetector(
                              onTap: () => _showBookingDetails(data, docId),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!, width: 1.5),
                                    boxShadow: [
                                      if (!isDark)
                                        BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 6))
                                    ]),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                            child: Text(data['customerName'] ?? 'Guest',
                                                style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 18),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis)),
                                        _buildStatusBadge(status),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                                color: thickBlue.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(10)),
                                            child: const Icon(Icons.access_time_filled_rounded, size: 20, color: thickBlue)),
                                        const SizedBox(width: 16),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                                data['bookingTime'] != null
                                                    ? DateFormat('hh:mm a').format(
                                                        data['bookingTime'] is Timestamp 
                                                            ? (data['bookingTime'] as Timestamp).toDate() 
                                                            : DateTime.tryParse(data['bookingTime'].toString()) ?? DateTime.now())
                                                    : 'Time',
                                                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
                                            Text(data['restaurantName'] ?? 'Restaurant',
                                                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                                          ],
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                          decoration: BoxDecoration(
                                              color: isDark ? Colors.grey[800] : thickBlueLight,
                                              borderRadius: BorderRadius.circular(12)),
                                          child: Row(
                                            children: [
                                              Icon(Icons.people_alt_rounded, size: 16, color: isDark ? Colors.grey[400] : thickBlue),
                                              const SizedBox(width: 8),
                                              Text("${data['guestCount'] ?? 2}",
                                                  style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: isDark ? Colors.white : thickBlue)),
                                            ],
                                          ),
                                        )
                                      ],
                                    ),
                                    if (status == 'pending') ...[
                                      const SizedBox(height: 20),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.swipe_rounded, size: 14, color: Colors.grey),
                                          const SizedBox(width: 8),
                                          Text("Swipe to Confirm or Decline",
                                              style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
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

  Widget _buildSwipeBackground(Color color, IconData icon, String text, Alignment alignment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(24)),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 36),
          const SizedBox(height: 8),
          Text(text, style: GoogleFonts.poppins(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String count, Color color, bool isSelected, VoidCallback onTap, ThemeData theme) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        width: 105,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? color : theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? color : Colors.grey.withOpacity(0.15), width: 1.5),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 8))]
              : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(count,
                style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? Colors.white : theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 4),
            Text(title,
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white.withOpacity(0.9) : Colors.grey[600])),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    switch (status.toLowerCase()) {
      case 'confirmed':
        color = const Color(0xFF10B981);
        break;
      case 'pending':
        color = const Color(0xFFF59E0B);
        break;
      case 'cancelled':
        color = const Color(0xFFEF4444);
        break;
      case 'completed':
        color = thickBlue;
        break;
      default:
        color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
      child: Text(status.toUpperCase(),
          style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w800, color: color, letterSpacing: 1.0)),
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

  String _bookingType = 'dine_in'; 
  final _roomNumberCtrl = TextEditingController();

  Future<void> _submitManualBooking() async {
    if (!_formKey.currentState!.validate() || _selectedRestaurantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please fill all required fields and select a restaurant.")));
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

      final restsResponse = await HotelApiService().getRestaurants(widget.hotelId);
      final targetRest = (restsResponse.data ?? []).firstWhere(
        (r) => (r['id'] ?? r['_id']) == _selectedRestaurantId, 
        orElse: () => <String, dynamic>{}
      );

      final int maxCapacity = (targetRest['tableCapacity'] as num?)?.toInt() ?? 0;

      if (_bookingType == 'dine_in' && maxCapacity > 0) {
        final activeBookingsRes = await HotelApiService().getBookings(hotelId: widget.hotelId);
        final allBookings = activeBookingsRes.data ?? [];
        
        final activeBookings = allBookings.where((b) => 
          b['restaurantId'] == _selectedRestaurantId && 
          (b['status'] == 'confirmed' || b['status'] == 'seated')
        ).toList();

        int currentGuestsAtTime = 0;
        for (var data in activeBookings) {
          if (data['bookingTime'] != null &&
              data['bookingType'] != 'room_service') {
            DateTime existingTime;
            if (data['bookingTime'] is Timestamp) {
              existingTime = (data['bookingTime'] as Timestamp).toDate();
            } else {
              existingTime = DateTime.tryParse(data['bookingTime'].toString()) ?? DateTime.now();
            }
            if (existingTime.difference(bookingDateTime).inMinutes.abs() < 90) {
              currentGuestsAtTime += (data['guestCount'] as num?)?.toInt() ?? 2;
            }
          }
        }

        if (currentGuestsAtTime + requestedGuests > maxCapacity) {
          throw Exception("Over capacity! Restaurant max is $maxCapacity. Currently $currentGuestsAtTime booked.");
        }
      }

      final bookingData = {
        'hotelId': widget.hotelId,
        'restaurantId': _selectedRestaurantId,
        'restaurantName': _selectedRestaurantName,
        'customerName': _nameCtrl.text.trim(),
        'customerPhone': _phoneCtrl.text.trim(),
        'guestCount': _bookingType == 'dine_in' ? requestedGuests : 1,
        'bookingType': _bookingType,
        'roomNumber': _bookingType == 'room_service' ? _roomNumberCtrl.text.trim() : '',
        'specialRequests': _notesCtrl.text.trim(),
        'bookingTime': bookingDateTime.toIso8601String(), 
        'status': 'confirmed',
        'source': 'admin_manual'
      };

      await HotelApiService().createBooking(bookingData);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Booking Added Successfully"),
            backgroundColor: Color(0xFF10B981)));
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 24),
            Text("New Walk-in Reservation",
                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
                      future: HotelApiService().getRestaurants(widget.hotelId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const LinearProgressIndicator(color: thickBlue);
                        }
                        final allRests = snapshot.data?.data ?? [];
                        final rests = allRests.where((r) => r['status'] != 'archived').toList();

                        return DropdownButtonFormField<String>(
                          value: _selectedRestaurantId,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: thickBlue),
                          decoration: InputDecoration(
                              labelText: "Select Restaurant *",
                              labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                              filled: true,
                              fillColor: isDark ? Colors.grey[900] : thickBlueLight.withOpacity(0.5),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none)),
                          items: rests.map((restData) => DropdownMenuItem<String>(
                                value: (restData['_id'] ?? restData['id'] ?? '').toString(),
                                child: Text(restData['name'] ?? 'Unnamed', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)))
                              ).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedRestaurantId = val;
                              final matchedRest = rests.firstWhere(
                                (r) => (r['_id'] ?? r['id']) == val,
                                orElse: () => <String, dynamic>{},
                              );
                              _selectedRestaurantName = matchedRest['name'];
                            });
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    TextFormField(
                      controller: _nameCtrl,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                          labelText: "Guest Name *",
                          filled: true,
                          fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                          labelText: "Phone Number",
                          filled: true,
                          fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _guestsCtrl,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                                labelText: "Guests *",
                                filled: true,
                                fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
                            validator: (v) => v!.isEmpty ? "Required" : null,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: () async {
                              final time = await showTimePicker(
                                context: context, 
                                initialTime: _selectedTime,
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.light(primary: thickBlue),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (time != null) setState(() => _selectedTime = time);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                              decoration: BoxDecoration(
                                  color: isDark ? Colors.grey[900] : thickBlueLight.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(16)),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_selectedTime.format(context), style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
                                  const Icon(Icons.access_time_filled_rounded, color: thickBlue),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                          labelText: "Special Notes / Allergies",
                          filled: true,
                          fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),

            Container(
              padding: EdgeInsets.only(left: 32, right: 32, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 32),
              decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 24, offset: const Offset(0, -8))]),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: thickBlue,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: _isLoading ? null : _submitManualBooking,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text("CONFIRM BOOKING",
                          style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 1.0)),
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
  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      await HotelApiService().updateBooking(
        bookingId: orderId,
        hotelId: widget.hotelId,
        updatePayload: {
          'status': newStatus,
          'type': 'food_orders' // Tell the backend this is a food order
        }
      );
    } catch (e) {
      debugPrint("Update error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getBookings(hotelId: widget.hotelId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: thickBlue));
        }

        final allBookings = snapshot.data?.data ?? [];
        final orders = allBookings.where((b) {
          final isPending = (b['status'] ?? '').toString().toLowerCase() == 'pending';
          final isFoodOrder = b['bookingType'] == 'room_service' || b['type'] == 'food_orders' || b['items'] != null;
          return isPending && isFoodOrder;
        }).toList();

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.1),
                    shape: BoxShape.circle
                  ),
                  child: const Icon(Icons.check_circle_rounded, size: 64, color: Color(0xFF10B981)),
                ),
                const SizedBox(height: 24),
                Text("Kitchen is clear!", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: theme.textTheme.bodyLarge?.color)),
                const SizedBox(height: 8),
                Text("Waiting for new room service orders...", style: GoogleFonts.poppins(color: Colors.grey, fontWeight: FontWeight.w500)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final data = orders[index];
            final String orderId = data['_id'] ?? data['id'] ?? '';
            final items = List<Map<String, dynamic>>.from(data['items'] ?? []);

            return Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: thickBlue.withOpacity(0.5), width: 2),
                boxShadow: [BoxShadow(color: thickBlue.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 8))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: thickBlue, borderRadius: BorderRadius.circular(12)),
                        child: Text("NEW ORDER", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.0)),
                      ),
                      Text(
                          data['deliveryLocation'] != null ? "${data['deliveryLocation']}" : "Table Order",
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5)),
                    ],
                  ),
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(color: isDark ? Colors.grey[800] : Colors.grey[200], thickness: 1.5)),

                  ...items.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: isDark ? Colors.grey[800] : thickBlueLight, borderRadius: BorderRadius.circular(8)),
                              child: Text("${item['quantity']}x", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: thickBlue, fontSize: 13)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(child: Text(item['name'] ?? 'Item', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15))),
                            Text("\$${item['price']}", style: GoogleFonts.poppins(color: Colors.grey, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      )),

                  if (data['notes'] != null && data['notes'].toString().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_rounded, color: Color(0xFFEF4444), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text("Note: ${data['notes']}",
                                  style: GoogleFonts.poppins(color: const Color(0xFFEF4444), fontSize: 13, fontWeight: FontWeight.bold))),
                        ],
                      ),
                    )
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Color(0xFFEF4444), width: 2),
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                          onPressed: () => _updateOrderStatus(orderId, 'preparing'),
                          child: Text("REJECT", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: thickBlue,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                          onPressed: () => _updateOrderStatus(orderId, 'preparing'), 
                          child: Text("PREPARE", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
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
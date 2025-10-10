import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

// --- ✅ UPDATED IMPORTS: Using the new unified Add/Edit page ---
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:fl_chart/fl_chart.dart';

// Main Screen
class HotelAdminScreen extends StatefulWidget {
  const HotelAdminScreen({super.key});

  @override
  State<HotelAdminScreen> createState() => _HotelAdminScreenState();
}

class _HotelAdminScreenState extends State<HotelAdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Hotel? _managedHotel;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchManagedHotel();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchManagedHotel() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      if (mounted) setState(() => _error = "You are not logged in.");
      return;
    }

    FirebaseFirestore.instance
        .collection('hotels')
        .where('hotelAdminId', isEqualTo: currentUser.uid)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;

      if (snapshot.docs.isNotEmpty) {
        setState(() {
          _managedHotel = Hotel.fromFirestore(snapshot.docs.first);
          _isLoading = false;
          _error = null;
        });
      } else {
        setState(() {
          _error = "No hotel is assigned to your account.";
          _isLoading = false;
        });
      }
    }).onError((error) {
      if (mounted) {
        setState(() {
          _error = "An error occurred: $error";
          _isLoading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(
          _managedHotel?.name ?? 'Hotel Panel',
          style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        bottom: _isLoading || _error != null
            ? null
            : TabBar(
                controller: _tabController,
                isScrollable: true,
                indicatorColor: primaryColor,
                indicatorWeight: 3,
                labelColor: primaryColor,
                unselectedLabelColor: Colors.grey.shade600,
                labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                tabs: const [
                  Tab(
                      icon: Icon(Icons.info_outline_rounded),
                      text: 'Hotel Info'),
                  Tab(icon: Icon(Icons.king_bed_outlined), text: 'Rooms'),
                  Tab(
                      icon: Icon(Icons.calendar_today_outlined),
                      text: 'Bookings'),
                  Tab(icon: Icon(Icons.analytics_outlined), text: 'Analytics'),
                ],
              ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(_error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.red, fontSize: 16)),
        ),
      );
    }
    if (_managedHotel == null) {
      return Center(
          child: Text("You do not have a hotel to manage.",
              style: GoogleFonts.poppins()));
    }

    return TabBarView(
      controller: _tabController,
      children: [
        HotelInfoTab(hotel: _managedHotel!),
        RoomsTab(hotel: _managedHotel!),
        BookingsTab(hotel: _managedHotel!),
        AnalyticsTab(hotel: _managedHotel!),
      ],
    );
  }
}

// --- 1. HOTEL INFO TAB ---
class HotelInfoTab extends StatelessWidget {
  final Hotel hotel;
  const HotelInfoTab({super.key, required this.hotel});

  @override
  Widget build(BuildContext context) {
    final locationInfo = '${hotel.area}, ${hotel.city}';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CachedNetworkImage(
                    imageUrl: hotel.images.isNotEmpty
                        ? hotel.images.first
                        : 'https://placehold.co/600x400/e2e8f0/e2e8f0',
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withOpacity(0.7),
                          Colors.transparent
                        ],
                        begin: Alignment.bottomCenter,
                        end: Alignment.center,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Text(
                    hotel.name,
                    style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [
                          const Shadow(
                              blurRadius: 10.0,
                              color: Colors.black45,
                              offset: Offset(2.0, 2.0))
                        ]),
                  ),
                ),
                // --- ✅ Modernized "Edit" Button ---
                Positioned(
                    top: 12,
                    right: 12,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.9),
                          foregroundColor: const Color(0xFF1E293B),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20))),
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => EditHotelInfoScreen(hotel: hotel),
                        ));
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    )),
              ],
            ),
            const SizedBox(height: 24),
            _InfoDetailCard(
              icon: Icons.description_outlined,
              title: 'Description',
              content: hotel.description,
            ),
            const SizedBox(height: 12),
            _InfoDetailCard(
              icon: Icons.location_city_outlined,
              title: 'Location',
              content: locationInfo,
            ),
          ],
        ),
      ),
    );
  }
}

// --- 2. ROOMS TAB ---
class RoomsTab extends StatelessWidget {
  final Hotel hotel;
  const RoomsTab({super.key, required this.hotel});

  Future<void> _deleteRoom(BuildContext context, String roomId) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Deletion", style: GoogleFonts.poppins()),
        content: Text(
            "Are you sure you want to delete this room? This cannot be undone.",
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
          .doc(hotel.id)
          .collection('rooms')
          .doc(roomId)
          .delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('hotels')
            .doc(hotel.id)
            .collection('rooms')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
                child: Text('No rooms found. Add one!',
                    style: GoogleFonts.poppins()));
          }

          final rooms = snapshot.data!.docs
              .map((doc) {
                try {
                  return Room.fromFirestore(doc);
                } catch (e) {
                  debugPrint('Error parsing room document ${doc.id}: $e');
                  return null;
                }
              })
              .where((room) => room != null)
              .cast<Room>()
              .toList();

          if (rooms.isEmpty) {
            return Center(
                child: Text('No rooms found. Add one!',
                    style: GoogleFonts.poppins()));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rooms.length,
            itemBuilder: (context, index) {
              final room = rooms[index];
              return _RoomManagementCard(
                room: room,
                onEdit: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => AddEditRoomPage(
                        hotelId: hotel.id,
                        roomId: room.id,
                        hotelName: hotel.name),
                  ));
                },
                onDelete: () => _deleteRoom(context, room.id),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                AddEditRoomPage(hotelId: hotel.id, hotelName: hotel.name),
          ));
        },
        tooltip: 'Add New Room',
        child: const Icon(Icons.add),
      ),
    );
  }
}

// --- 3. BOOKINGS TAB ---
class BookingsTab extends StatefulWidget {
  final Hotel hotel;
  const BookingsTab({super.key, required this.hotel});

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('bookings')
                .where('hotelId', isEqualTo: widget.hotel.id)
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                    child: Text('No bookings found for this hotel.',
                        style: GoogleFonts.poppins()));
              }
              var bookings = snapshot.data!.docs
                  .map((doc) => Booking.fromFirestore(doc))
                  .toList();

              return ListView.builder(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                itemCount: bookings.length,
                itemBuilder: (context, index) {
                  return _BookingManagementCard(booking: bookings[index]);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// --- 4. ANALYTICS TAB (COMPLETELY REDESIGNED) ---
class AnalyticsTab extends StatelessWidget {
  final Hotel hotel;
  const AnalyticsTab({super.key, required this.hotel});

  Future<Map<String, dynamic>> _fetchHotelAnalytics() async {
    final bookingsSnapshot = await FirebaseFirestore.instance
        .collection('bookings')
        .where('hotelId', isEqualTo: hotel.id)
        .get();

    final roomsSnapshot = await FirebaseFirestore.instance
        .collection('hotels')
        .doc(hotel.id)
        .collection('rooms')
        .get();

    final confirmedBookingsDocs = bookingsSnapshot.docs.where((doc) {
      final data = doc.data();
      return data.containsKey('paymentStatus') &&
          data['paymentStatus'] == 'confirmed';
    }).toList();

    final pendingBookings =
        bookingsSnapshot.size - confirmedBookingsDocs.length;

    final totalEarnings = confirmedBookingsDocs.fold<double>(
        0, (sum, doc) => sum + (doc.data()['totalAmount'] ?? 0.0));
    final commission = totalEarnings * 0.10;

    final Map<int, double> monthlyEarnings = {};
    for (var doc in confirmedBookingsDocs) {
      final bookingData = doc.data();
      final createdAt = (bookingData['createdAt'] as Timestamp?)?.toDate();
      final amount = (bookingData['totalAmount'] as num?)?.toDouble() ?? 0.0;
      if (createdAt != null) {
        final month = createdAt.month;
        monthlyEarnings.update(month, (value) => value + amount,
            ifAbsent: () => amount);
      }
    }

    return {
      'totalBookings': bookingsSnapshot.size,
      'confirmedBookings': confirmedBookingsDocs.length,
      'pendingBookings': pendingBookings,
      'totalRooms': roomsSnapshot.size,
      'totalEarnings': totalEarnings,
      'commission': commission,
      'monthlyEarnings': monthlyEarnings,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchHotelAnalytics(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
              child: Text("Error fetching analytics: ${snapshot.error}"));
        }
        if (!snapshot.hasData) {
          return const Center(child: Text("No analytics data available."));
        }
        final data = snapshot.data!;
        final monthlyEarnings = data['monthlyEarnings'] as Map<int, double>;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Performance Overview",
                  style: GoogleFonts.poppins(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.6,
                children: [
                  _ModernStatCard(
                      title: 'Total Earnings',
                      value:
                          '\$${(data['totalEarnings'] as double).toStringAsFixed(0)}',
                      icon: Icons.attach_money,
                      color: Colors.green.shade600),
                  _ModernStatCard(
                      title: 'My Commission',
                      value:
                          '\$${(data['commission'] as double).toStringAsFixed(0)}',
                      icon: Icons.receipt_long,
                      color: Colors.blue.shade600),
                  _ModernStatCard(
                      title: 'Confirmed Bookings',
                      value: data['confirmedBookings'].toString(),
                      icon: Icons.check_circle,
                      color: Colors.teal.shade600),
                  _ModernStatCard(
                      title: 'Pending Bookings',
                      value: data['pendingBookings'].toString(),
                      icon: Icons.hourglass_bottom,
                      color: Colors.orange.shade600),
                ],
              ),
              const SizedBox(height: 24),
              _ChartCard(
                  title: 'Monthly Earnings Growth',
                  child:
                      _EarningsGrowthChart(monthlyEarnings: monthlyEarnings)),
            ],
          ),
        );
      },
    );
  }
}

// --- ✅ Edit Hotel Info Screen (COMPLETELY REDESIGNED) ---
class EditHotelInfoScreen extends StatefulWidget {
  final Hotel hotel;
  const EditHotelInfoScreen({super.key, required this.hotel});

  @override
  State<EditHotelInfoScreen> createState() => _EditHotelInfoScreenState();
}

class _EditHotelInfoScreenState extends State<EditHotelInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _cityController;
  late TextEditingController _areaController;

  List<dynamic> _images = [];
  List<String> _imagesToRemove = [];

  final Map<String, bool> _amenities = {
    'Free WiFi': false,
    'Parking': false,
    'Swimming Pool': false,
    'Restaurant': false,
    'Gym': false,
    'Spa': false,
  };

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.hotel.name);
    _descController = TextEditingController(text: widget.hotel.description);
    _cityController = TextEditingController(text: widget.hotel.city);
    _areaController = TextEditingController(text: widget.hotel.area);
    _images = List.from(widget.hotel.images);

    // --- ✅ FIX: Populate amenities from the structured HotelAmenities object, not rawData ---
    final amenities = widget.hotel.amenities;
    _amenities['Free WiFi'] = amenities.hasWifi;
    _amenities['Parking'] = amenities.hasParking;
    _amenities['Swimming Pool'] = amenities.hasPool;
    _amenities['Restaurant'] = amenities.hasRestaurant;
    _amenities['Gym'] = amenities.hasGym;
    // Note: 'Spa' is not in the provided HotelAmenities model, so it will remain false
    // and be added as a new amenity on save if selected by the user.
  }

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await ImagePicker().pickMultiImage(imageQuality: 85);
    if (pickedFiles.isNotEmpty) setState(() => _images.addAll(pickedFiles));
  }

  void _removeImage(int index) {
    final item = _images[index];
    if (item is String) _imagesToRemove.add(item);
    setState(() => _images.removeAt(index));
  }

  void _setAsThumbnail(int index) {
    if (index == 0) return;
    setState(() {
      final item = _images.removeAt(index);
      _images.insert(0, item);
    });
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      for (final url in _imagesToRemove) {
        if (url.contains('firebasestorage.googleapis.com')) {
          await FirebaseStorage.instance.refFromURL(url).delete();
        }
      }

      List<String> finalImageUrls = [];
      for (final image in _images) {
        if (image is String) {
          finalImageUrls.add(image);
        } else if (image is XFile) {
          final ref = FirebaseStorage.instance
              .ref()
              .child('hotel_images')
              .child(widget.hotel.id)
              .child('${DateTime.now().millisecondsSinceEpoch}_${image.name}');
          await ref.putFile(File(image.path));
          final url = await ref.getDownloadURL();
          finalImageUrls.add(url);
        }
      }

      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotel.id)
          .update({
        'name': _nameController.text.trim(),
        'description': _descController.text.trim(),
        'location.city': _cityController.text.trim(),
        'location.area': _areaController.text.trim(),
        'images': finalImageUrls,
        'amenities': _amenities,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Hotel info updated!'),
            backgroundColor: Colors.green));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error saving: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0, bottom: 8.0),
      child: Text(title,
          style:
              GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text('Edit Hotel Details', style: GoogleFonts.poppins())),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSectionHeader("Basic Information"),
            TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                    labelText: 'Hotel Name', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null),
            const SizedBox(height: 16),
            TextFormField(
                controller: _cityController,
                decoration: const InputDecoration(
                    labelText: 'City', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null),
            const SizedBox(height: 16),
            TextFormField(
                controller: _areaController,
                decoration: const InputDecoration(
                    labelText: 'Area / Neighborhood',
                    border: OutlineInputBorder()),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null),
            const SizedBox(height: 16),
            TextFormField(
                controller: _descController,
                decoration: const InputDecoration(
                    labelText: 'Description', border: OutlineInputBorder()),
                maxLines: 5),
            _buildSectionHeader("Amenities"),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: _amenities.keys.map((key) {
                return FilterChip(
                  label: Text(key),
                  selected: _amenities[key]!,
                  onSelected: (selected) =>
                      setState(() => _amenities[key] = selected),
                  selectedColor:
                      Theme.of(context).primaryColor.withOpacity(0.2),
                  checkmarkColor: Theme.of(context).primaryColor,
                );
              }).toList(),
            ),
            _buildSectionHeader("Manage Photos"),
            Text('The first image is the main thumbnail.',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _images.length + 1,
                itemBuilder: (context, index) {
                  if (index == _images.length) {
                    return GestureDetector(
                      onTap: _pickImages,
                      child: Container(
                        width: 100,
                        height: 100,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.add_a_photo_outlined,
                            color: Colors.grey),
                      ),
                    );
                  }
                  final image = _images[index];

                  return _ImageManagementCard(
                    image: image,
                    isThumbnail: index == 0,
                    onDelete: () => _removeImage(index),
                    onSetThumbnail: () => _setAsThumbnail(index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton.icon(
          onPressed: _isSaving ? null : _saveChanges,
          icon: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_outlined),
          label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
          style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

// --- Modern UI Helper Widgets ---
class _InfoDetailCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String content;
  const _InfoDetailCard(
      {required this.icon, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).primaryColor, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(content,
                      style: GoogleFonts.poppins(
                          color: Colors.grey.shade700, height: 1.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomManagementCard extends StatelessWidget {
  final Room room;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _RoomManagementCard(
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
                imageUrl: room.images.isNotEmpty
                    ? room.images.first
                    : 'https://placehold.co/100x100',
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
                  Text(room.roomTypeName,
                      style: GoogleFonts.poppins(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  Text("Max: ${room.maxOccupancy}",
                      style: GoogleFonts.poppins(color: Colors.grey.shade700)),
                  Text("\$${room.pricePerNight.toStringAsFixed(0)} / night",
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

class _BookingManagementCard extends StatelessWidget {
  final Booking booking;
  const _BookingManagementCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final isConfirmed = booking.paymentStatus == 'confirmed';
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
                  child: Text(booking.roomName,
                      style: GoogleFonts.poppins(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isConfirmed
                        ? Colors.green.withOpacity(0.1)
                        : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isConfirmed ? "Confirmed" : "Pending",
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: isConfirmed
                          ? Colors.green.shade800
                          : Colors.orange.shade800,
                    ),
                  ),
                )
              ],
            ),
            const Divider(height: 20),
            Text("Booked by: ${booking.userName}",
                style: GoogleFonts.poppins()),
            Text(
                "Dates: ${dateFormat.format(booking.checkInDate)} - ${dateFormat.format(booking.checkOutDate)}",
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _ModernStatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: color.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 32, color: color),
            const Spacer(),
            Text(value,
                style: GoogleFonts.poppins(
                    fontSize: 24, fontWeight: FontWeight.bold, color: color),
                textAlign: TextAlign.left),
            Text(title,
                style: GoogleFonts.poppins(color: color.withOpacity(0.9)),
                textAlign: TextAlign.left),
          ],
        ),
      ),
    );
  }
}

class _ImageManagementCard extends StatelessWidget {
  final dynamic image; // String URL or XFile
  final bool isThumbnail;
  final VoidCallback onDelete;
  final VoidCallback onSetThumbnail;

  const _ImageManagementCard({
    required this.image,
    required this.isThumbnail,
    required this.onDelete,
    required this.onSetThumbnail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        image: DecorationImage(
          image: (image is XFile)
              ? FileImage(File(image.path)) as ImageProvider
              : CachedNetworkImageProvider(image as String),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          if (isThumbnail)
            Positioned(
              top: 4,
              left: 4,
              child: Chip(
                  label: const Text('Main'),
                  backgroundColor: Theme.of(context).primaryColor,
                  labelStyle: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact),
            ),
          Positioned(
            top: -10,
            right: -10,
            child: IconButton(
                icon: const Icon(Icons.cancel,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 5, color: Colors.black)]),
                onPressed: onDelete),
          ),
          if (!isThumbnail)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: GestureDetector(
                onTap: onSetThumbnail,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(12)),
                  ),
                  child: const Text('Set Main',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ),
            )
        ],
      ),
    );
  }
}

// --- ✅ New Analytics Chart Widgets ---
class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: GoogleFonts.poppins(
                    fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 20),
            SizedBox(height: 200, child: child),
          ],
        ),
      ),
    );
  }
}

class _EarningsGrowthChart extends StatelessWidget {
  final Map<int, double> monthlyEarnings;
  const _EarningsGrowthChart({required this.monthlyEarnings});

  @override
  Widget build(BuildContext context) {
    final List<FlSpot> spots = List.generate(12, (index) {
      final month = index + 1;
      return FlSpot(month.toDouble(), monthlyEarnings[month] ?? 0);
    });

    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: 1,
              getTitlesWidget: (value, meta) {
                const months = [
                  'J',
                  'F',
                  'M',
                  'A',
                  'M',
                  'J',
                  'J',
                  'A',
                  'S',
                  'O',
                  'N',
                  'D'
                ];
                if (value.toInt() >= 1 && value.toInt() <= 12) {
                  // --- ✅ FIX: Corrected SideTitleWidget to use the new 'meta' parameter ---
                  return SideTitleWidget(
                    meta: meta,
                    space: 8.0,
                    child: Text(months[value.toInt() - 1],
                        style: GoogleFonts.poppins(fontSize: 12)),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Theme.of(context).primaryColor,
            barWidth: 4,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).primaryColor.withOpacity(0.3),
                  Theme.of(context).primaryColor.withOpacity(0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          )
        ],
      ),
    );
  }
}

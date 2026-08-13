import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

// --- IMPORTANT: Ensure this import points to your subscription file ---
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class AddEditHotelScreen extends StatefulWidget {
  final String? hotelId; // If null, we are in "Add Mode"
  final Map<String, dynamic>? hotelData; // Data for "Edit Mode"

  const AddEditHotelScreen({
    super.key,
    this.hotelId,
    this.hotelData,
  });

  @override
  State<AddEditHotelScreen> createState() => _AddEditHotelScreenState();
}

class _AddEditHotelScreenState extends State<AddEditHotelScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- USER STATE ---
  String _userRole = 'user'; // Track role for Admin bypass
  DateTime? _planExpiryDate;
  bool _isLoadingPlan = true;

  // ✅ DYNAMIC GETTER
  bool get _isPro =>
      context.read<SubscriptionProvider>().isPro || _userRole == 'admin';

  // --- CONTROLLERS ---
  final _nameController = TextEditingController();
  final _slugController = TextEditingController();
  bool _slugManuallyEdited = false;
  final _descriptionController = TextEditingController();
  final _roomsCountController = TextEditingController();
  final _pricePerNightController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();

  // Video Controller
  final _videoUrlController = TextEditingController();

  // Contact
  final _phoneCallController = TextEditingController();
  final _phoneWhatsappController = TextEditingController();
  final _phoneManagerController = TextEditingController();
  final _websiteController = TextEditingController();

  // Policies
  final _checkInTimeController = TextEditingController();
  final _checkOutTimeController = TextEditingController();
  final _cancellationPolicyController = TextEditingController();

  // Payment Method Input
  final _paymentInputController = TextEditingController();

  // --- STATE ---
  bool get _isEditing => widget.hotelId != null;

  // Images: separate existing (urls) from new (files)
  List<String> _existingImageUrls = [];
  List<XFile> _newSelectedImages = [];
  final ImagePicker _picker = ImagePicker();

  int _starRating = 3;
  String _selectedHotelType = 'Hotel';
  LatLng? _pickedLocation;

  // Payment Tags List
  List<String> _paymentMethods = [];

  // --- AMENITIES STATE ---
  final Map<String, bool> _selectedAmenities = {};

  // --- DATA LISTS ---
  final List<String> _hotelTypes = [
    'Hotel',
    'Luxury Hotel',
    'Boutique Hotel',
    'Business Hotel',
    'City Hotel',
    'Airport Hotel',
    'Resort',
    'All-Inclusive Resort',
    'Lodge',
    'Safari Lodge',
    'Eco Lodge',
    'Motel',
    'Inn',
    'Hostel',
    'Capsule Hotel',
    'Bed & Breakfast',
    'Extended Stay Hotel'
  ];

  final Map<String, List<String>> _amenitiesCategories = {
    'Connectivity': [
      'Free Wi-Fi (Public Areas)',
      'Paid Wi-Fi',
      'Business Internet'
    ],
    'Food & Beverage': [
      'Restaurant',
      'Multiple Restaurants',
      'Bar / Lounge',
      'Pool Bar',
      'Coffee Shop / Café',
      'Breakfast Service',
      'Free Breakfast',
      'Buffet Breakfast',
      'Halal Food Available',
      'Room Service',
      'Catering Service'
    ],
    'Leisure & Wellness': [
      'Outdoor Swimming Pool',
      'Indoor Swimming Pool',
      'Kids Pool',
      'Spa & Wellness Center',
      'Sauna',
      'Steam Room',
      'Hot Tub / Jacuzzi',
      'Massage Service',
      'Beauty Salon'
    ],
    'Fitness & Sports': [
      'Fitness Center / Gym',
      'Yoga / Fitness Classes',
      'Tennis Court',
      'Football Field',
      'Basketball Court',
      'Golf Course',
      'Games Room'
    ],
    'Family Facilities': [
      'Family-Friendly Property',
      'Kids Club',
      'Playground',
      'Babysitting / Childcare',
      'Child-Safe Facilities'
    ],
    'Business & Events': [
      'Business Center',
      'Meeting Rooms',
      'Conference Hall',
      'Banquet Hall',
      'Event / Wedding Facilities',
      'Co-Working Space'
    ],
    'Transport & Parking': [
      'Free Parking',
      'Paid Parking',
      'Private Parking',
      'Valet Parking',
      'Airport Shuttle',
      'Airport Pickup & Drop-off',
      'Shuttle Service',
      'Car Rental',
      'Taxi Service'
    ],
    'Guest Services': [
      '24-Hour Front Desk',
      'Concierge',
      'Tour Desk',
      'Luggage Storage',
      'Currency Exchange',
      'ATM on Site',
      'Wake-Up Service',
      'Express Check-In',
      'Express Check-Out'
    ],
    'Housekeeping': [
      'Daily Housekeeping',
      'Laundry Service',
      'Dry Cleaning',
      'Ironing Service'
    ],
    'Safety & Security': [
      '24-Hour Security',
      'CCTV in Public Areas',
      'Fire Safety System',
      'Emergency Exits',
      'Key Card Access',
      'Safe / Safety Deposit'
    ],
    'Accessibility': [
      'Wheelchair Accessible',
      'Elevator / Lift',
      'Accessible Public Areas',
      'Accessible Parking'
    ],
    'Pets': ['Pets Allowed', 'Pet-Friendly Property'],
    'Outdoor': [
      'Garden',
      'Terrace',
      'Sun Terrace',
      'Outdoor Seating Area',
      'Beachfront Property',
      'Private Beach Area'
    ],
    'Cultural / Regional': [
      'Prayer Room',
      'Qibla Direction',
      'Halal-Certified Property',
      'Family-Only Areas'
    ],
    'Premium Services': [
      'Executive Lounge',
      'VIP Services',
      'Butler Service',
      'Limousine Service'
    ],
  };

  @override
  void initState() {
    super.initState();
    _fetchUserPlan();
    if (_isEditing) {
      _prefillData();
      _slugManuallyEdited = true; // Prevent overwriting existing slug on edit
    }
    _nameController.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    if (!_slugManuallyEdited) {
      String autoSlug = _nameController.text
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'),
              '-') // Replace spaces/special chars with hyphens
          .replaceAll(
              RegExp(r'^-+|-+$'), ''); // Remove leading/trailing hyphens
      _slugController.text = autoSlug;
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _slugController.dispose();
    super.dispose();
  }

  void _prefillData() {
    final data = widget.hotelData!;

    _nameController.text = data['name'] ?? '';
    _slugController.text = data['slug'] ?? '';
    _descriptionController.text = data['description'] ?? '';
    _roomsCountController.text = (data['roomsCount'] ?? 0).toString();
    _pricePerNightController.text = (data['pricePerNight'] ?? 0).toString();
    _starRating = (data['rating'] ?? 3).toInt();
    if (_hotelTypes.contains(data['type'])) {
      _selectedHotelType = data['type'];
    }

    // Prefill Video URL
    _videoUrlController.text = data['videoUrl'] ?? '';

    // Location
    final loc = data['location'] ?? {};
    _cityController.text = loc['city'] ?? '';
    _areaController.text = loc['area'] ?? '';
    _latController.text = loc['latDisplay'] ?? '';
    _lonController.text = loc['lngDisplay'] ?? '';

    if (loc['coordinates'] != null) {
      GeoPoint gp = loc['coordinates'];
      _pickedLocation = LatLng(gp.latitude, gp.longitude);
    } else if (_latController.text.isNotEmpty &&
        _lonController.text.isNotEmpty) {
      double? lat = double.tryParse(_latController.text);
      double? lng = double.tryParse(_lonController.text);
      if (lat != null && lng != null) {
        _pickedLocation = LatLng(lat, lng);
      }
    }

    // Contact
    final contact = data['contact'] ?? {};
    _phoneCallController.text = contact['phoneCall'] ?? '';
    _phoneWhatsappController.text = contact['phoneWhatsapp'] ?? '';
    _phoneManagerController.text = contact['phoneManager'] ?? '';
    _websiteController.text = contact['website'] ?? '';

    // Policies
    final policies = data['policies'] ?? {};
    _checkInTimeController.text = policies['checkInTime'] ?? '';
    _checkOutTimeController.text = policies['checkOutTime'] ?? '';
    _cancellationPolicyController.text = policies['cancellation'] ?? '';

    if (policies['paymentMethodsList'] != null) {
      _paymentMethods = List<String>.from(policies['paymentMethodsList']);
    }

    // Images
    if (data['images'] != null) {
      _existingImageUrls = List<String>.from(data['images']);
    }

    // Amenities
    if (data['amenities'] != null) {
      Map<String, dynamic> am = data['amenities'];
      am.forEach((key, value) {
        if (value == true) {
          _selectedAmenities[key] = true;
        }
      });
    }
  }

  Future<void> _fetchUserPlan() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        var doc = await FirebaseFirestore.instance
            .collection('hotels')
            .doc(user.uid)
            .get();
        if (!doc.exists) {
          doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
        }

        if (doc.exists) {
          setState(() {
            _userRole = doc.data()?['role'] ?? doc.data()?['type'] ?? 'user';
            _planExpiryDate =
                (doc.data()?['planExpiryDate'] as Timestamp?)?.toDate();
          });
        }
      } catch (e) {
        debugPrint("Error fetching plan: $e");
      }
    }
    setState(() => _isLoadingPlan = false);
  }

  // --- ACTIONS ---

  void _addPaymentMethod() {
    final text = _paymentInputController.text.trim();
    if (text.isNotEmpty && !_paymentMethods.contains(text)) {
      setState(() {
        _paymentMethods.add(text);
        _paymentInputController.clear();
      });
    }
  }

  void _removePaymentMethod(String method) {
    setState(() {
      _paymentMethods.remove(method);
    });
  }

  void _showModernUpgradeDialog(String featureName) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1E1E), Color(0xFF2C2C2C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.amber.withOpacity(0.5), width: 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 20,
                  offset: const Offset(0, 10))
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.workspace_premium,
                    color: Colors.amber, size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                "UNLOCK $featureName",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1.2),
              ),
              const SizedBox(height: 12),
              Text(
                "This feature is exclusive to Hotel Premium partners. Upgrade now to get full access and 5x more bookings.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    fontSize: 14, color: Colors.grey[400], height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SubscriptionScreen(
                                initialIsHotel: true)));
                  },
                  child: Text("UPGRADE TO PREMIUM",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text("Maybe Later",
                    style: GoogleFonts.poppins(color: Colors.grey)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImages() async {
    int currentTotal = _existingImageUrls.length + _newSelectedImages.length;

    // RESTRICTION: Free users max 1 image (Admins bypass this)
    if (!_isPro && currentTotal >= 1) {
      _showModernUpgradeDialog("UNLIMITED PHOTOS");
      return;
    }

    // Compress heavily to save storage and bandwidth
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 60);

    if (pickedFiles.isNotEmpty) {
      if (!_isPro) {
        int remainingSlots = 1 - currentTotal;
        if (remainingSlots > 0) {
          setState(() =>
              _newSelectedImages.addAll(pickedFiles.take(remainingSlots)));
        } else {
          _showModernUpgradeDialog("UNLIMITED PHOTOS");
        }
      } else {
        setState(() => _newSelectedImages.addAll(pickedFiles));
      }
    }
  }

  Future<void> _pickLocationOnMap() async {
    // Map unlocked for ALL users (Free + Pro) to fix ghost listings
    final pickedLocation = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (ctx) => const _MapPickerScreen()),
    );
    if (pickedLocation == null) return;
    setState(() {
      _pickedLocation = pickedLocation;
      _latController.text = pickedLocation.latitude.toStringAsFixed(6);
      _lonController.text = pickedLocation.longitude.toStringAsFixed(6);
    });
  }

  // ✅ FIX: Check plan limits before allowing a new hotel upload
  Future<bool> _checkListingLimit() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;

    // Admin bypass
    if (_userRole == 'admin') return true;

    final subProvider =
        Provider.of<SubscriptionProvider>(context, listen: false);
    final limits = subProvider.limits;

    try {
      final existingHotels = await FirebaseFirestore.instance
          .collection('hotels')
          .where('hotelAdminId', isEqualTo: uid)
          .count()
          .get();

      final currentCount = existingHotels.count ?? 0;

      if (currentCount >= limits.maxActiveListings) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'Hotel limit reached (${limits.maxActiveListings} max for your plan). Upgrade to add more.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ));
        }
        return false;
      }
      return true;
    } catch (e) {
      debugPrint("Limit check error: $e");
      return false; // Fail safe
    }
  }

  Future<void> _saveHotel() async {
    if (!_formKey.currentState!.validate()) return;

    // Check images
    if (_existingImageUrls.isEmpty && _newSelectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one hotel photo."),
          backgroundColor: Colors.red));
      return;
    }

    // STRICT CHECK: Require Coordinates for Everyone
    if (_pickedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text("Location required. Please tap the map to pin your hotel."),
          backgroundColor: Colors.red));
      return;
    }

    if (_paymentMethods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one payment method."),
          backgroundColor: Colors.red));
      return;
    }

    // ✅ ENFORCE ACTIVE LISTING LIMIT BEFORE UPLOADING (ONLY ON NEW HOTELS)
    setState(() => _isLoading = true);
    if (!_isEditing && !await _checkListingLimit()) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not logged in");

      // --- 1. ID GENERATION ---
      final DocumentReference hotelRef = _isEditing
          ? FirebaseFirestore.instance.collection('hotels').doc(widget.hotelId)
          : FirebaseFirestore.instance.collection('hotels').doc();

      // --- 2. PERMISSION RULES ---
      final userDocRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);
      final userSnapshot = await userDocRef.get();
      final userData = userSnapshot.data() ?? {};
      final String role = userData['role'] ?? 'user';

      if (!_isEditing) {
        if (role == 'agent')
          throw Exception("Agents are not allowed to assign or own hotels.");

        if (role == 'hoadmin' && userData['managedHotelId'] != null) {
          throw Exception(
              "You are already assigned to a hotel. You cannot create another.");
        }
      } else {
        // SECURITY FIX: Ensure the user owns this hotel or is a super admin before editing
        if (role != 'admin' && userData['managedHotelId'] != widget.hotelId) {
          throw Exception(
              "Unauthorized: You do not have permission to edit this hotel.");
        }
      }

      // --- 3. UPLOAD NEW IMAGES (Optimized Parallel) ---
      // Start by keeping the existing images
      List<String> finalImageUrls = List.from(_existingImageUrls);

      // ✅ FIX: Sequential image uploading to prevent OOM memory crashes
      for (var imageFile in _newSelectedImages) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('hotel_images')
            .child(hotelRef.id)
            .child('${DateTime.now().toIso8601String()}_${imageFile.name}');

        if (kIsWeb) {
          await storageRef.putData(await imageFile.readAsBytes());
        } else {
          await storageRef.putFile(File(imageFile.path));
        }
        String downloadUrl = await storageRef.getDownloadURL();
        finalImageUrls.add(downloadUrl);
      }

      // --- 4. PREPARE COMMON DATA ---
      final GeoPoint coordinates =
          GeoPoint(_pickedLocation!.latitude, _pickedLocation!.longitude);

      final Map<String, bool> savedAmenities = Map.from(_selectedAmenities)
        ..removeWhere((key, value) => value == false);

      final Map<String, dynamic> hotelData = {
        'name': _nameController.text.trim(),
        'slug': _slugController.text.trim().toLowerCase(),
        'type': _selectedHotelType,
        'description': _descriptionController.text.trim(),
        'pricePerNight':
            int.tryParse(_pricePerNightController.text.trim()) ?? 0,
        'roomsCount': int.tryParse(_roomsCountController.text.trim()) ?? 0,
        'rating': _starRating.toDouble(),
        'images': finalImageUrls,

        // ✅ SUBSCRIPTION DOWNGRADE FIX: Only write plan fields on creation
        if (!_isEditing)
          'planTier': context.read<SubscriptionProvider>().currentTier.name,
        if (!_isEditing) 'planExpiryDate': _planExpiryDate,

        // ✅ SEARCH RANKING FIX: Expose isPro directly to the DB for queries
        'isPro': _isPro,

        // NEW: Video URL
        'videoUrl': _videoUrlController.text.trim(),
        'hasVideo': _videoUrlController.text
            .trim()
            .isNotEmpty, // ✅ Ensures Reels finds it!

        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'coordinates': coordinates, // Never null now
          'latDisplay': _latController.text,
          'lngDisplay': _lonController.text,
        },

        'amenities': _isPro ? savedAmenities : {},

        'contact': {
          'phoneCall': _phoneCallController.text.trim(),
          'phoneWhatsapp': _phoneWhatsappController.text.trim(),
          'phoneManager': _phoneManagerController.text.trim(),
          'website': _websiteController.text.trim(),
        },

        'policies': {
          'checkInTime': _checkInTimeController.text.trim(),
          'checkOutTime': _checkOutTimeController.text.trim(),
          'cancellation': _cancellationPolicyController.text.trim(),
          'paymentMethods': _paymentMethods.join(', '),
          'paymentMethodsList': _paymentMethods,
        },
      };

      // --- 5. SAVE OR UPDATE ---
      if (_isEditing) {
        await hotelRef.update(hotelData);
      } else {
        final String? assignedOwnerId = (role == 'admin') ? null : user.uid;

        hotelData.addAll({
          'createdAt': Timestamp.now(),
          'ownerId': assignedOwnerId,
          'hotelAdminId': assignedOwnerId,
          'featured': false,
          'agentVerified': _isPro, // ✅ FIX: Use dynamic Pro status
        });

        await hotelRef.set(hotelData);

        if (role != 'admin') {
          Map<String, dynamic> userUpdates = {
            'managedHotelId': hotelRef.id,
            'isHotelOwner': true,
          };
          if (role != 'hoadmin') {
            userUpdates['role'] = 'hoadmin';
          }
          await userDocRef.update(userUpdates);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_isEditing
                ? 'Hotel updated successfully!'
                : 'Hotel added successfully!'),
            backgroundColor: Colors.green));
        Navigator.of(context).pop();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SubscriptionProvider>(); // ✅ SYNC UI GLOBALLY
    final String title = _isEditing ? "Edit Your Hotel" : "List Your Hotel";
    final String btnLabel = _isEditing ? "UPDATE HOTEL" : "PUBLISH HOTEL";

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(title,
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600, color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoadingPlan
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20.0),
                children: [
                  _buildModernSection(
                    title: "Basic Information",
                    icon: Icons.hotel,
                    children: [
                      _buildTextField(_nameController, "Hotel Name *"),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _slugController, "URL Slug (e.g. my-hotel-name) *",
                          icon: Icons.link, onChanged: (val) {
                        _slugManuallyEdited =
                            true; // Stop auto-generation if user types manually
                      }),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<String>(
                        value: _selectedHotelType,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Hotel Type *"),
                        items: _hotelTypes
                            .map((t) =>
                                DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _selectedHotelType = val!),
                      ),
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                              child: _buildTextField(
                                  _pricePerNightController, "Price/Night (\$)*",
                                  isNumber: true)),
                          const SizedBox(width: 15),
                          Expanded(
                              child: _buildTextField(
                                  _roomsCountController, "Total Rooms *",
                                  isNumber: true)),
                        ],
                      ),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<int>(
                        value: _starRating,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Star Rating"),
                        items: [1, 2, 3, 4, 5]
                            .map((s) => DropdownMenuItem(
                                value: s,
                                child: Row(children: [
                                  Text("$s "),
                                  Icon(Icons.star,
                                      size: 16, color: Colors.amber)
                                ])))
                            .toList(),
                        onChanged: (val) => setState(() => _starRating = val!),
                      ),
                    ],
                  ),
                  _buildModernSection(
                    title: "Description",
                    icon: Icons.description,
                    children: [
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        maxLength: _isPro ? null : 150,
                        style: GoogleFonts.poppins(),
                        decoration:
                            _inputDecoration("About the hotel *").copyWith(
                          helperText: _isPro
                              ? "Unlimited Description"
                              : "Free Plan: Max 150 characters",
                          helperStyle: GoogleFonts.poppins(
                              color: _isPro ? Colors.green : Colors.red,
                              fontSize: 12),
                        ),
                        validator: (v) => v!.isEmpty ? "Required" : null,
                      ),
                      if (!_isPro)
                        _buildLockedBanner(
                            "Upgrade to write unlimited descriptions",
                            "UNLIMITED TEXT"),
                    ],
                  ),
                  _buildModernSection(
                    title: "Location",
                    icon: Icons.location_on,
                    children: [
                      // --- PHASE 2: Smart Location Selector ---
                      GestureDetector(
                        onTap: () async {
                          final result =
                              await LocationSelectorSheet.show(context);
                          if (result != null) {
                            setState(() {
                              _cityController.text = result.city ?? '';
                              _areaController.text = result.district ?? '';
                            });
                          }
                        },
                        child: AbsorbPointer(
                          child: _buildTextField(_cityController,
                              "Tap to Select City & District *",
                              icon: Icons.location_city),
                        ),
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _areaController, "Specific Address / Street *",
                          icon: Icons.map),
                      // --- END PHASE 2 ---
                      const SizedBox(height: 15),

                      // --- FREEMIUM WARNING BANNER ---
                      if (!_isPro)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline,
                                  color: Colors.orange, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  "Note: Your map location will remain hidden from the public. Upgrade to Premium to show your exact location to customers.",
                                  style: GoogleFonts.poppins(
                                    color: Colors.orange.shade900,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      GestureDetector(
                        onTap: _pickLocationOnMap,
                        child: Container(
                          height: 160,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: _pickedLocation == null
                                    ? Colors.grey[300]!
                                    : Colors.green),
                          ),
                          // FIX: Removed Lock & shows Green Check if selected
                          child: Center(
                              child: _pickedLocation != null
                                  ? Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.check_circle,
                                            size: 50, color: Colors.green),
                                        Text("Location Pinned",
                                            style: GoogleFonts.poppins(
                                                color: Colors.green,
                                                fontWeight: FontWeight.bold))
                                      ],
                                    )
                                  : Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.map,
                                            size: 50, color: Colors.grey[400]),
                                        Text("Tap to pin location *",
                                            style: GoogleFonts.poppins(
                                                color: Colors.grey[600]))
                                      ],
                                    )),
                        ),
                      ),
                    ],
                  ),
                  _buildModernSection(
                    title: "Contact Info",
                    icon: Icons.phone,
                    children: [
                      _buildTextField(
                          _phoneCallController, "Hotel Call Phone *",
                          icon: Icons.phone, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _phoneWhatsappController, "WhatsApp Number *",
                          icon: Icons.message, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _phoneManagerController, "Manager Phone *",
                          icon: Icons.person, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _websiteController, "Website / Email (Optional)",
                          icon: Icons.language),
                    ],
                  ),
                  _buildModernSection(
                    title: "Hotel Gallery & Video",
                    icon: Icons.photo_library,
                    children: [
                      if (_existingImageUrls.isNotEmpty ||
                          _newSelectedImages.isNotEmpty)
                        SizedBox(
                          height: 110,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              ..._existingImageUrls
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10.0),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.network(entry.value,
                                              width: 110,
                                              height: 110,
                                              fit: BoxFit.cover)),
                                      Positioned(
                                          top: -5,
                                          right: -5,
                                          child: GestureDetector(
                                              onTap: () => setState(() =>
                                                  _existingImageUrls
                                                      .removeAt(entry.key)),
                                              child: const CircleAvatar(
                                                  backgroundColor: Colors.white,
                                                  radius: 12,
                                                  child: Icon(Icons.close,
                                                      color: Colors.red,
                                                      size: 16)))),
                                    ],
                                  ),
                                );
                              }),
                              ..._newSelectedImages
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10.0),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.file(
                                              File(entry.value.path),
                                              width: 110,
                                              height: 110,
                                              fit: BoxFit.cover)),
                                      Positioned(
                                          top: -5,
                                          right: -5,
                                          child: GestureDetector(
                                              onTap: () => setState(() =>
                                                  _newSelectedImages
                                                      .removeAt(entry.key)),
                                              child: const CircleAvatar(
                                                  backgroundColor: Colors.white,
                                                  radius: 12,
                                                  child: Icon(Icons.close,
                                                      color: Colors.red,
                                                      size: 16)))),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      const SizedBox(height: 15),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              side: BorderSide(
                                  color: _isPro ? Colors.blue : Colors.grey)),
                          onPressed: _pickImages,
                          icon: Icon(
                              _isPro ? Icons.add_photo_alternate : Icons.lock,
                              color: _isPro ? Colors.blue : Colors.grey),
                          label: Text(
                              _isPro
                                  ? "Upload Photos"
                                  : "Gallery Locked (Max 1)",
                              style:
                                  GoogleFonts.poppins(color: Colors.black87)),
                        ),
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(_videoUrlController,
                          "Video URL (YouTube/Vimeo) - Optional",
                          icon: Icons.video_library),
                    ],
                  ),
                  _buildModernSection(
                    title: "Amenities & Facilities",
                    icon: Icons.pool,
                    children: [
                      if (!_isPro)
                        GestureDetector(
                          onTap: () =>
                              _showModernUpgradeDialog("ALL FACILITIES"),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 15),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: const Color(0xFFFFF8E1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: Colors.amber.withOpacity(0.5))),
                            child: Row(
                              children: [
                                const Icon(Icons.lock, color: Colors.amber),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Text(
                                        "Amenities are locked. Upgrade to showcase your pool, gym, and wifi.",
                                        style:
                                            GoogleFonts.poppins(fontSize: 12))),
                                Text("UNLOCK",
                                    style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.amber[800])),
                              ],
                            ),
                          ),
                        ),
                      IgnorePointer(
                        ignoring: !_isPro,
                        child: Opacity(
                          opacity: _isPro ? 1.0 : 0.5,
                          child: Column(
                            children: _amenitiesCategories.entries.map((entry) {
                              return ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                title: Text(entry.key,
                                    style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14)),
                                children: entry.value.map((amenity) {
                                  return CheckboxListTile(
                                    title: Text(amenity,
                                        style:
                                            GoogleFonts.poppins(fontSize: 13)),
                                    value: _selectedAmenities[amenity] ?? false,
                                    onChanged: (val) => setState(() =>
                                        _selectedAmenities[amenity] = val!),
                                    dense: true,
                                    activeColor: Colors.blue,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                  );
                                }).toList(),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _buildModernSection(
                    title: "Policies & Payment",
                    icon: Icons.policy,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: _buildTextField(
                                  _checkInTimeController, "Check-in Time *")),
                          const SizedBox(width: 15),
                          Expanded(
                              child: _buildTextField(
                                  _checkOutTimeController, "Check-out Time *")),
                        ],
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(_cancellationPolicyController,
                          "Cancellation Policy *"),
                      const SizedBox(height: 20),
                      Text("Payment Methods Accepted *",
                          style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700])),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _paymentMethods.map((method) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: Colors.blue.withOpacity(0.3))),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(method,
                                    style: GoogleFonts.poppins(
                                        color: Colors.blue[800], fontSize: 13)),
                                const SizedBox(width: 4),
                                GestureDetector(
                                    onTap: () => _removePaymentMethod(method),
                                    child: Icon(Icons.close,
                                        size: 16, color: Colors.blue[800])),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                              child: TextFormField(
                                  controller: _paymentInputController,
                                  style: GoogleFonts.poppins(),
                                  decoration:
                                      _inputDecoration("Add Method (e.g. Zaad)")
                                          .copyWith(
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 12)))),
                          const SizedBox(width: 10),
                          Container(
                            decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(12)),
                            child: IconButton(
                                icon:
                                    const Icon(Icons.add, color: Colors.white),
                                onPressed: _addPaymentMethod),
                          )
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 5),
                      onPressed: _isLoading ? null : _saveHotel,
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(btnLabel,
                              style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1)),
                    ),
                  ),
                  const SizedBox(height: 50),
                ],
              ),
            ),
    );
  }

  // --- UI HELPERS ---

  Widget _buildModernSection(
      {required String title,
      required IconData icon,
      required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: Colors.blue[800], size: 20)),
              const SizedBox(width: 12),
              Text(title,
                  style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
            ],
          ),
          const SizedBox(height: 20),
          ...children
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 13),
      filled: true,
      fillColor: Colors.grey[50],
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[200]!)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.blue, width: 1.5)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label,
      {bool isNumber = false,
      bool isPhone = false,
      IconData? icon,
      void Function(String)? onChanged}) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: isNumber
          ? TextInputType.number
          : (isPhone ? TextInputType.phone : TextInputType.text),
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: _inputDecoration(label).copyWith(
          prefixIcon: icon != null
              ? Icon(icon, color: Colors.grey[400], size: 18)
              : null),
      validator: (v) {
        if (label.contains('*') && (v == null || v.isEmpty)) return "Required";
        if (isNumber &&
            v != null &&
            v.isNotEmpty &&
            num.tryParse(v.trim()) == null) {
          return "Invalid number";
        }
        return null;
      },
    );
  }

  Widget _buildLockedBanner(String text, String feature) {
    return GestureDetector(
      onTap: () => _showModernUpgradeDialog(feature),
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.withOpacity(0.2))),
        child: Row(
          children: [
            const Icon(Icons.lock_outline, size: 14, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text,
                    style: GoogleFonts.poppins(
                        color: Colors.red[800],
                        fontSize: 12,
                        fontWeight: FontWeight.w500))),
            const Icon(Icons.arrow_forward_ios, size: 10, color: Colors.red),
          ],
        ),
      ),
    );
  }
}

// --- MAP PICKER HELPER ---
class _MapPickerScreen extends StatefulWidget {
  const _MapPickerScreen();
  @override
  State<_MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<_MapPickerScreen> {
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
      if (permission == LocationPermission.denied)
        permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) return;
      Position position = await Geolocator.getCurrentPosition();
      _mapController?.animateCamera(CameraUpdate.newLatLng(
          LatLng(position.latitude, position.longitude)));
    } catch (e) {
      debugPrint("Location Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                "Location permission is required to pin your hotel on the map."),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pin Location',
            style: GoogleFonts.poppins(color: Colors.black)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        actions: [
          if (_pickedLocation != null)
            IconButton(
                icon: const Icon(Icons.check, color: Colors.blue),
                onPressed: () => Navigator.of(context).pop(_pickedLocation)),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition:
            const CameraPosition(target: _initialPosition, zoom: 14.0),
        onMapCreated: (controller) => _mapController = controller,
        onTap: (pos) => setState(() => _pickedLocation = pos),
        markers: _pickedLocation == null
            ? {}
            : {
                Marker(
                    markerId: const MarkerId('m1'), position: _pickedLocation!)
              },
      ),
      floatingActionButton: FloatingActionButton(
          backgroundColor: Colors.white,
          onPressed: _getCurrentLocation,
          child: const Icon(Icons.my_location, color: Colors.black)),
    );
  }
}

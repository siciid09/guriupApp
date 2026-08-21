import 'dart:io';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart'; // ✅ ADDED: Required to check if app is running on Web
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

// --- IMPORTANT: Ensure this import points to the file you provided ---
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'subscription_provider.dart';

class AddHotelPage extends StatefulWidget {
  final String? hotelId; // ✅ ADDED: Accept optional hotel ID for Edit Mode
  const AddHotelPage({super.key, this.hotelId});

  @override
  State<AddHotelPage> createState() => _AddHotelPageState();
}

class _AddHotelPageState extends State<AddHotelPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- USER PLAN STATE ---
  String _userRole = 'user'; // ✅ Track role for Admin bypass
  DateTime? _planExpiryDate;
  bool _isLoadingPlan = true;

  // ✅ DYNAMIC GETTER: Instantly reads the current true state
  bool get _isPro =>
      context.read<SubscriptionProvider>().isPro || _userRole == 'admin';

  // --- CONTROLLERS ---
  final _nameController = TextEditingController();
  final _slugController = TextEditingController();
  bool _slugManuallyEdited = false;
  final _descriptionController = TextEditingController();
  final _shortDescriptionController = TextEditingController(); // NEW
  final _roomsCountController = TextEditingController();
  final _pricePerNightController = TextEditingController();
  final _countryController = TextEditingController(text: 'Somalia'); // NEW
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _addressController = TextEditingController(); // NEW
  final _landmarkController = TextEditingController(); // NEW
  final _latController = TextEditingController();
  final _lonController = TextEditingController();

  // Video Link
  final _videoUrlController = TextEditingController();

  // Contact & Settings
  final _phoneCallController = TextEditingController();
  final _reservationsPhoneController = TextEditingController(); // NEW
  final _phoneWhatsappController = TextEditingController();
  final _phoneManagerController = TextEditingController();
  final _emailController = TextEditingController(); // NEW
  final _websiteController = TextEditingController();
  final _receptionOpensController = TextEditingController(); // NEW
  final _receptionClosesController = TextEditingController(); // NEW
  final _accessibilityNotesController = TextEditingController(); // NEW

  // Policies & Payments
  final _additionalRulesController = TextEditingController(); // NEW
  final _freeCancellationDaysController = TextEditingController(); // NEW
  final _cancellationChargeController = TextEditingController(); // NEW
  final _noShowChargeController = TextEditingController(); // NEW
  final _cancellationDetailsController = TextEditingController(); // NEW
  final _depositAmountController = TextEditingController(); // NEW
  final _paymentInputController = TextEditingController();

  // --- DROPDOWN STATES (WEB ALIGNMENT) ---
  String _currency = 'USD';
  String _visibility = 'Published';
  String _instantBooking = 'Enabled';
  String _receptionAvailability = '24-hour reception';
  String _checkInTime = '02:00 PM';
  String _checkOutTime = '11:00 AM';
  String _earlyCheckIn = 'Available';
  String _lateCheckOut = 'Available';
  String _smokingPolicy = 'Non-smoking';
  String _petsPolicy = 'Pets not allowed';
  String _childrenPolicy = 'Children welcome';
  String _idRequirement = 'Government-issued ID required';
  String _defaultCancellationPolicy = 'Flexible';
  String _depositRequired = 'No';
  String _depositType = 'Percentage';

  // --- MULTI-SELECT LISTS ---
  List<String> _contactPreferences = ['Phone', 'WhatsApp'];
  List<String> _languages = ['English', 'Somali'];
  List<String> _highlights = [];

  // --- STATE ---
  List<XFile> _selectedImages = [];
  List<String> _existingImages = []; // ✅ ADDED: To track images already in cloud
  bool _isFetchingHotel = false;     // ✅ ADDED: Edit mode loading state
  final ImagePicker _picker = ImagePicker();
  int _starRating = 3;
  String _selectedHotelType = 'Hotel';
  LatLng? _pickedLocation;

  // Payment Tags List
  final List<String> _paymentMethods = [];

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
    _nameController.addListener(_onNameChanged);
    if (widget.hotelId != null) {
      _fetchHotelData();
    }
  }

  // ✅ ADDED: Logic to populate form if we are editing an existing hotel
  Future<void> _fetchHotelData() async {
    setState(() => _isFetchingHotel = true);
    try {
      final response = await HotelApiService().getHotelById(widget.hotelId!);
      if (response.isSuccess && response.data != null) {
        final data = response.data!;
        setState(() {
          _nameController.text = data['name'] ?? '';
          _slugController.text = data['slug'] ?? '';
          _slugManuallyEdited = true;
          _selectedHotelType = data['type'] ?? 'Hotel';
          _descriptionController.text = data['description'] ?? '';
          _shortDescriptionController.text = data['shortDescription'] ?? '';
          _currency = data['currency'] ?? 'USD';
          _pricePerNightController.text = (data['pricePerNight'] ?? '').toString();
          _roomsCountController.text = (data['roomsCount'] ?? '').toString();
          _starRating = (data['rating'] ?? 3).toInt();
          _videoUrlController.text = data['videoUrl'] ?? '';
          
          if (data['images'] != null) {
            _existingImages = List<String>.from(data['images']);
          }

          if (data['location'] != null) {
            _countryController.text = data['location']['country'] ?? 'Somalia';
            _cityController.text = data['location']['city'] ?? '';
            _areaController.text = data['location']['area'] ?? '';
            _addressController.text = data['location']['address'] ?? '';
            _landmarkController.text = data['location']['landmark'] ?? '';
            _latController.text = data['location']['latDisplay'] ?? '';
            _lonController.text = data['location']['lngDisplay'] ?? '';
            if (_latController.text.isNotEmpty && _lonController.text.isNotEmpty) {
              _pickedLocation = LatLng(double.parse(_latController.text), double.parse(_lonController.text));
            }
          }
          
          if (data['contact'] != null) {
            _phoneCallController.text = data['contact']['phoneCall'] ?? '';
            _reservationsPhoneController.text = data['contact']['reservationsPhone'] ?? '';
            _phoneWhatsappController.text = data['contact']['phoneWhatsapp'] ?? '';
            _phoneManagerController.text = data['contact']['phoneManager'] ?? '';
            _emailController.text = data['contact']['email'] ?? '';
            _websiteController.text = data['contact']['website'] ?? '';
            if (data['contact']['contactPreferences'] != null) {
              _contactPreferences = List<String>.from(data['contact']['contactPreferences']);
            }
            _receptionAvailability = data['contact']['receptionAvailability'] ?? '24-hour reception';
            _receptionOpensController.text = data['contact']['receptionOpens'] ?? '';
            _receptionClosesController.text = data['contact']['receptionCloses'] ?? '';
          }
          
          if (data['policies'] != null) {
            _checkInTime = data['policies']['checkInTime'] ?? '02:00 PM';
            _checkOutTime = data['policies']['checkOutTime'] ?? '11:00 AM';
            _earlyCheckIn = data['policies']['earlyCheckIn'] ?? 'Available';
            _lateCheckOut = data['policies']['lateCheckOut'] ?? 'Available';
            _smokingPolicy = data['policies']['smokingPolicy'] ?? 'Non-smoking';
            _petsPolicy = data['policies']['petsPolicy'] ?? 'Pets not allowed';
            _childrenPolicy = data['policies']['children'] ?? 'Children welcome';
            _idRequirement = data['policies']['idRequirement'] ?? 'Government-issued ID required';
            _additionalRulesController.text = data['policies']['additionalRules'] ?? '';
          }
          
          if (data['cancellation'] != null) {
            _defaultCancellationPolicy = data['cancellation']['defaultPolicy'] ?? 'Flexible';
            _freeCancellationDaysController.text = (data['cancellation']['freeCancellationDays'] ?? '').toString();
            _cancellationChargeController.text = (data['cancellation']['cancellationCharge'] ?? '').toString();
            _noShowChargeController.text = (data['cancellation']['noShowCharge'] ?? '').toString();
            _cancellationDetailsController.text = data['cancellation']['cancellationDetails'] ?? '';
          }

          if (data['payments'] != null) {
            if (data['payments']['acceptedMethods'] != null) {
              _paymentMethods.clear();
              _paymentMethods.addAll(List<String>.from(data['payments']['acceptedMethods']));
            }
            _depositRequired = data['payments']['depositRequired'] ?? 'No';
            _depositType = data['payments']['depositType'] ?? 'Percentage';
            _depositAmountController.text = (data['payments']['depositAmount'] ?? '').toString();
          }
          
          if (data['guestInfo'] != null) {
            if (data['guestInfo']['languages'] != null) {
              _languages = List<String>.from(data['guestInfo']['languages']);
            }
            if (data['guestInfo']['highlights'] != null) {
              _highlights = List<String>.from(data['guestInfo']['highlights']);
            }
          }

          if (data['settings'] != null) {
            _visibility = data['settings']['visibility'] ?? 'Published';
            _instantBooking = data['settings']['instantBooking'] ?? 'Enabled';
          }
          
          if (data['accessibility'] != null) {
            _accessibilityNotesController.text = data['accessibility']['notes'] ?? '';
          }

          if (data['amenities'] != null) {
            (data['amenities'] as Map<String, dynamic>).forEach((key, value) {
              if (value == true) _selectedAmenities[key] = true;
            });
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching hotel data: $e");
    } finally {
      setState(() => _isFetchingHotel = false);
    }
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

  Future<void> _fetchUserPlan() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        var data = await ApiService.getUserProfile(user.uid);

        if (data != null) {
          setState(() {
            _userRole = data['role'] ?? data['type'] ?? 'user';
            if (data['planExpiryDate'] != null) {
              if (data['planExpiryDate'] is Timestamp) {
                _planExpiryDate = (data['planExpiryDate'] as Timestamp).toDate();
              } else if (data['planExpiryDate'] is String) {
                _planExpiryDate = DateTime.tryParse(data['planExpiryDate']);
              }
            }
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

  // --- MODERN MARKETING POPUP ---
  void _showModernUpgradeDialog(String featureName) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.transparent, // For custom container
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
                    // --- KEY FIX: Pass initialIsHotel: true to jump to Hotel Tab ---
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SubscriptionScreen(
                                initialIsHotel: true)));
                  },
                  child: Text(
                    "UPGRADE TO PREMIUM",
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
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

  // ✅ ADDED: Cloud image permanent deletion
  Future<void> _deleteExistingImage(String url, int index) async {
    try {
      setState(() => _existingImages.removeAt(index));
      if (url.contains('firebasestorage.googleapis.com')) {
        final ref = FirebaseStorage.instance.refFromURL(url);
        await ref.delete();
      }
    } catch (e) {
      debugPrint("Error deleting image from Firebase: $e");
    }
  }

  Future<void> _pickImages() async {
    // ✅ Uses Global SubscriptionProvider to prevent hacking
    final subProvider =
        Provider.of<SubscriptionProvider>(context, listen: false);
    int maxAllowed =
        _userRole == 'admin' ? 50 : subProvider.limits.maxImagesPerListing;
    // Calculate slots including existing cloud images
    int remainingSlots = maxAllowed - (_selectedImages.length + _existingImages.length);

    if (remainingSlots <= 0) {
      _showModernUpgradeDialog("$maxAllowed PHOTO LIMIT REACHED");
      return;
    }

    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 85);

    if (pickedFiles.isNotEmpty) {
      setState(() {
        if (_selectedImages.length + pickedFiles.length <= maxAllowed) {
          _selectedImages.addAll(pickedFiles);
        } else {
          _selectedImages.addAll(pickedFiles.take(remainingSlots));
        }
      });
    }
  }

  Future<void> _pickLocationOnMap() async {
    // FREEMIUM ALLOWED: Free users can pick, but it warns them in the UI.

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
      // Fetch hotels assigned to this user via API
      final response = await HotelApiService().getHotels(adminId: uid);
      final currentCount = response.isSuccess && response.data != null ? response.data!.length : 0;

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

  Future<void> _addHotel() async {
    if (!_formKey.currentState!.validate()) return;

    // ✅ ADDED: Strict Image Validation (Must have at least one new or existing image)
    if (_selectedImages.isEmpty && _existingImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one photo to your gallery."),
          backgroundColor: Colors.red));
      return;
    }

    if (_paymentMethods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one payment method."),
          backgroundColor: Colors.red));
      return;
    }

    // ✅ ENFORCE ACTIVE LISTING LIMIT BEFORE UPLOADING (Bypass if editing)
    setState(() => _isLoading = true);
    if (widget.hotelId == null && !await _checkListingLimit()) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not logged in");

      // --- 1. ROLE AND PERMISSION LOGIC ---
      final userData = await ApiService.getUserProfile(user.uid) ?? {};
      final String role = userData['role'] ?? 'user';

      // Logic Rule: Agent check
      if (role == 'reagent') {
        throw Exception("agents are not allowed to assign or own hotels.");
      }

      // Logic Rule: HoAdmin check (already assigned?)
      if (role == 'hoadmin') {
        if (widget.hotelId == null && userData['managedHotelId'] != null) {
          throw Exception(
              "You are already assigned to a hotel. You cannot create another.");
        }
      }

      final String newHotelId = const Uuid().v4();

      // --- 2. UPLOAD IMAGES (Optimized Parallel Upload) ---
      final String targetHotelId = widget.hotelId ?? newHotelId;
      
      final List<String> newImageUrls = await Future.wait(
        _selectedImages.map((imageFile) async {
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('hotel_images')
              .child(targetHotelId)
              .child('${DateTime.now().toIso8601String()}_${imageFile.name}');

          // ✅ WEB-SAFE FIX: Use readAsBytes instead of dart:io File
          await storageRef.putData(await imageFile.readAsBytes());
          // Return URL to the Future.wait list
          return await storageRef.getDownloadURL();
        }),
      );
      
      final List<String> finalImageUrls = [..._existingImages, ...newImageUrls];

      // --- 3. PREPARE COORDINATES (✅ UNLOCKED FOR EVERYONE) ---
      final GeoPoint? coordinates = (_pickedLocation != null)
          ? GeoPoint(_pickedLocation!.latitude, _pickedLocation!.longitude)
          : null;

      // --- 4. FILTER AMENITIES ---
      final Map<String, bool> savedAmenities = Map.from(_selectedAmenities)
        ..removeWhere((key, value) => value == false);

      // --- 5. DETERMINE OWNER ID (Based on Role Logic) ---
      // If Admin: No owner assigned (null).
      // If HoAdmin or User: Assigned to themselves.
      final String? assignedOwnerId = (role == 'admin') ? null : user.uid;

      // --- 6. PREPARE PAYLOAD FOR API ---
      if (!mounted) return;
      final subProvider = Provider.of<SubscriptionProvider>(context, listen: false);

      final Map<String, dynamic> payload = {
        'name': _nameController.text.trim(),
        'slug': _slugController.text.trim().toLowerCase(),
        'type': _selectedHotelType,
        'description': _descriptionController.text.trim(),
        'shortDescription': _shortDescriptionController.text.trim(),
        'currency': _currency,
        'pricePerNight': int.tryParse(_pricePerNightController.text.trim()) ?? 0,
        'roomsCount': int.tryParse(_roomsCountController.text.trim()) ?? 0,
        'rating': _starRating.toDouble(),
        'images': finalImageUrls, // ✅ Combined old & new images
        'videoUrl': _isPro ? _videoUrlController.text.trim() : null,
        'hasVideo': _isPro && _videoUrlController.text.trim().isNotEmpty,
        'featured': false,
        'planTier': context.read<SubscriptionProvider>().currentTier.name,
        'planExpiryDate': _planExpiryDate?.toIso8601String(),
        'isPro': _isPro,
        'isVerified': subProvider.limits.hasVerifiedBadge,
        'location': {
          'country': _countryController.text.trim(),
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'address': _addressController.text.trim(),
          'landmark': _landmarkController.text.trim(),
          'latDisplay': _latController.text,
          'lngDisplay': _lonController.text,
          'gpsCoordinates': (_latController.text.isNotEmpty && _lonController.text.isNotEmpty) ? '${_latController.text}, ${_lonController.text}' : null,
        },
        'contact': {
          'phoneCall': _phoneCallController.text.trim(),
          'reservationsPhone': _reservationsPhoneController.text.trim(),
          'phoneWhatsapp': _phoneWhatsappController.text.trim(),
          'phoneManager': _phoneManagerController.text.trim(),
          'email': _emailController.text.trim(),
          'website': _websiteController.text.trim(),
          'contactPreferences': _contactPreferences,
          'receptionAvailability': _receptionAvailability,
          'receptionOpens': _receptionOpensController.text.trim(),
          'receptionCloses': _receptionClosesController.text.trim(),
        },
        'policies': {
          'checkInTime': _checkInTime,
          'checkOutTime': _checkOutTime,
          'earlyCheckIn': _earlyCheckIn,
          'lateCheckOut': _lateCheckOut,
          'smokingPolicy': _smokingPolicy,
          'petsPolicy': _petsPolicy,
          'children': _childrenPolicy,
          'idRequirement': _idRequirement,
          'additionalRules': _additionalRulesController.text.trim(),
        },
        'cancellation': {
          'defaultPolicy': _defaultCancellationPolicy,
          'freeCancellationDays': _freeCancellationDaysController.text.trim(),
          'cancellationCharge': _cancellationChargeController.text.trim(),
          'noShowCharge': _noShowChargeController.text.trim(),
          'cancellationDetails': _cancellationDetailsController.text.trim(),
        },
        'payments': {
          'acceptedMethods': _paymentMethods,
          'depositRequired': _depositRequired,
          'depositType': _depositType,
          'depositAmount': _depositAmountController.text.trim(),
        },
        'guestInfo': {
          'languages': _languages,
          'highlights': _highlights,
        },
        'accessibility': {
          'notes': _accessibilityNotesController.text.trim(),
        },
        'settings': {
          'visibility': _visibility,
          'instantBooking': _instantBooking,
        },
        'amenities': _isPro ? savedAmenities : {},
      };

      // ✅ Send via HotelApiService (Create or Update based on mode)
      final response = widget.hotelId != null 
          ? await HotelApiService().updateHotel(widget.hotelId!, payload)
          : await HotelApiService().createHotel(payload);

      if (!response.isSuccess) {
        throw Exception(response.message);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(widget.hotelId != null ? 'Hotel updated successfully!' : 'Hotel added successfully!'),
            backgroundColor: Colors.green));
        Navigator.of(context).pop();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Failed to add hotel: $e"),
          backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SubscriptionProvider>(); // ✅ SYNC UI GLOBALLY

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(widget.hotelId != null ? "Edit Your Hotel" : "List Your Hotel",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600, color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoadingPlan || _isFetchingHotel
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                // ✅ SMART SAFEBAR FIX: Adds the exact height of the device navigation bar to the bottom padding
                padding: EdgeInsets.fromLTRB(20.0, 20.0, 20.0,
                    20.0 + MediaQuery.of(context).padding.bottom),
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
                      _buildTextField(_shortDescriptionController, "Short Description (Preview)", icon: Icons.short_text),
                      const SizedBox(height: 15),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        maxLength: _isPro ? null : 150,
                        style: GoogleFonts.poppins(),
                        decoration:
                            _inputDecoration("Full Property Description *").copyWith(
                          helperText: _isPro
                              ? "Unlimited Description"
                              : "Free Plan: Max 150 characters",
                          helperStyle: GoogleFonts.poppins(
                              color: _isPro ? Colors.green : Colors.red,
                              fontSize: 12),
                        ),
                        validator: (v) => v!.isEmpty ? "Required" : null,
                      ),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<String>(
                        value: _currency,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Currency *"),
                        items: [
                          'USD', 'SOS', 'SLSH', 'KES', 'ETB', 'DJF', 'AED', 'SAR', 'QAR', 'TRY',
                          'EUR', 'GBP', 'CAD', 'AUD', 'SEK', 'NOK', 'DKK', 'CHF', 'EGP', 'UGX',
                          'TZS', 'RWF', 'SDG', 'SSP', 'ZAR', 'NGN', 'GHS', 'KWD', 'OMR', 'CNY'
                        ]
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) => setState(() => _currency = val!),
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
                      _buildTextField(_countryController, "Country *", icon: Icons.flag),
                      const SizedBox(height: 15),
                      _buildTextField(_addressController, "Street Address", icon: Icons.map),
                      const SizedBox(height: 15),
                      _buildTextField(_landmarkController, "Landmark (Optional)", icon: Icons.account_balance),
                      // --- END PHASE 2 ---
                      const SizedBox(height: 15),

                      GestureDetector(
                        onTap: _pickLocationOnMap,
                        child: Container(
                          height: 160,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (_pickedLocation != null)
                                const Icon(Icons.check_circle,
                                    size: 50, color: Colors.green)
                              else
                                Icon(Icons.map,
                                    size: 50, color: Colors.grey[400]),
                            ],
                          ),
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
                          _reservationsPhoneController, "Reservations Phone",
                          icon: Icons.phone_in_talk, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _phoneWhatsappController, "WhatsApp Number *",
                          icon: Icons.message, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(
                          _phoneManagerController, "Manager Phone",
                          icon: Icons.person, isPhone: true),
                      const SizedBox(height: 15),
                      _buildTextField(_emailController, "Official Email *", icon: Icons.email),
                      const SizedBox(height: 15),
                      _buildTextField(_websiteController, "Website URL", icon: Icons.language),
                      const SizedBox(height: 15),
                      Text("Guest Contact Preferences", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['Phone', 'WhatsApp', 'Email'].map((method) {
                          return FilterChip(
                            label: Text(method),
                            selected: _contactPreferences.contains(method),
                            onSelected: (bool selected) {
                              setState(() {
                                if (selected) _contactPreferences.add(method);
                                else _contactPreferences.remove(method);
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<String>(
                        value: _receptionAvailability,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Reception Availability"),
                        items: ['24-hour reception', 'Limited hours']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) => setState(() => _receptionAvailability = val!),
                      ),
                      if (_receptionAvailability == 'Limited hours') ...[
                        const SizedBox(height: 15),
                        Row(
                          children: [
                            Expanded(child: _buildTextField(_receptionOpensController, "Opens At (e.g. 08:00 AM)")),
                            const SizedBox(width: 15),
                            Expanded(child: _buildTextField(_receptionClosesController, "Closes At (e.g. 10:00 PM)")),
                          ],
                        ),
                      ]
                    ],
                  ),

                  _buildModernSection(
                    title: "Hotel Gallery",
                    icon: Icons.photo_library,
                    children: [
                      if (_existingImages.isNotEmpty || _selectedImages.isNotEmpty)
                        SizedBox(
                          height: 110,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              // 1. Existing Cloud Images (Edit Mode)
                              ..._existingImages.asMap().entries.map((entry) {
                                int index = entry.key;
                                String url = entry.value;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10.0),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(url, width: 110, height: 110, fit: BoxFit.cover),
                                      ),
                                      Positioned(
                                        top: -5, right: -5,
                                        child: GestureDetector(
                                          onTap: () => _deleteExistingImage(url, index),
                                          child: const CircleAvatar(backgroundColor: Colors.white, radius: 12, child: Icon(Icons.close, color: Colors.red, size: 16)),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              
                              // 2. Newly Picked Local Images
                              ..._selectedImages.asMap().entries.map((entry) {
                                int index = entry.key;
                                XFile file = entry.value;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10.0),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: kIsWeb 
                                            ? Image.network(file.path, width: 110, height: 110, fit: BoxFit.cover)
                                            : Image.file(File(file.path), width: 110, height: 110, fit: BoxFit.cover),
                                      ),
                                      Positioned(
                                        top: -5, right: -5,
                                        child: GestureDetector(
                                          onTap: () => setState(() => _selectedImages.removeAt(index)),
                                          child: const CircleAvatar(backgroundColor: Colors.white, radius: 12, child: Icon(Icons.close, color: Colors.red, size: 16)),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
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
                                  : (_selectedImages.isEmpty
                                      ? "Upload 1 Photo (Max)"
                                      : "Gallery Locked (Max 1)"),
                              style:
                                  GoogleFonts.poppins(color: Colors.black87)),
                        ),
                      ),
                    ],
                  ),

                  // --- AMENITIES LOCKED SECTION ---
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
                                color: const Color(0xFFFFF8E1), // Light Amber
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
                    title: "Policies & Cancellation",
                    icon: Icons.policy,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _checkInTime,
                        decoration: _inputDecoration("Check-in Time *"),
                        items: ['12:00 PM', '01:00 PM', '02:00 PM', '03:00 PM', 'Flexible'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _checkInTime = val!),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _checkOutTime,
                        decoration: _inputDecoration("Check-out Time *"),
                        items: ['10:00 AM', '11:00 AM', '12:00 PM', 'Flexible'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _checkOutTime = val!),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _smokingPolicy,
                        decoration: _inputDecoration("Smoking Policy *"),
                        items: ['Non-smoking', 'Smoking allowed', 'Designated smoking areas'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _smokingPolicy = val!),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: DropdownButtonFormField<String>(
                            value: _earlyCheckIn,
                            decoration: _inputDecoration("Early Check-In"),
                            items: ['Available', 'On request', 'Not available'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (val) => setState(() => _earlyCheckIn = val!),
                          )),
                          const SizedBox(width: 15),
                          Expanded(child: DropdownButtonFormField<String>(
                            value: _lateCheckOut,
                            decoration: _inputDecoration("Late Check-Out"),
                            items: ['Available', 'On request', 'Not available'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (val) => setState(() => _lateCheckOut = val!),
                          )),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _petsPolicy,
                        decoration: _inputDecoration("Pets Policy"),
                        items: ['Pets not allowed', 'Pets allowed', 'Pets allowed with charges', 'Service animals only'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _petsPolicy = val!),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: DropdownButtonFormField<String>(
                            value: _childrenPolicy,
                            decoration: _inputDecoration("Children"),
                            items: ['Children welcome', 'Adults only (18+)'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (val) => setState(() => _childrenPolicy = val!),
                          )),
                          const SizedBox(width: 15),
                          Expanded(child: DropdownButtonFormField<String>(
                            value: _idRequirement,
                            decoration: _inputDecoration("ID Requirement"),
                            items: ['Government-issued ID required', 'Passport required for foreigners', 'No ID required'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (val) => setState(() => _idRequirement = val!),
                          )),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _additionalRulesController,
                        maxLines: 3,
                        style: GoogleFonts.poppins(),
                        decoration: _inputDecoration("Additional Property Rules")
                            .copyWith(hintText: "Add any important rules guests should know..."),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _defaultCancellationPolicy,
                        decoration: _inputDecoration("Default Cancellation Policy *"),
                        items: ['Flexible', 'Moderate', 'Strict', 'Non-refundable', 'Custom'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _defaultCancellationPolicy = val!),
                      ),
                      const SizedBox(height: 10),
                      
                      if (_defaultCancellationPolicy == 'Custom') ...[
                        _buildTextField(_freeCancellationDaysController, "Free cancellation until (Days)", isNumber: true),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _buildTextField(_cancellationChargeController, "Cancel Charge (%)", isNumber: true)),
                            const SizedBox(width: 15),
                            Expanded(child: _buildTextField(_noShowChargeController, "No-Show Charge (%)", isNumber: true)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildTextField(_cancellationDetailsController, "Custom Cancellation Details"),
                        const SizedBox(height: 10),
                      ],

                      DropdownButtonFormField<String>(
                        value: _depositRequired,
                        decoration: _inputDecoration("Deposit Required?"),
                        items: ['No', 'Yes'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) => setState(() => _depositRequired = val!),
                      ),
                      const SizedBox(height: 10),

                      if (_depositRequired == 'Yes') ...[
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _depositType,
                                decoration: _inputDecoration("Deposit Type"),
                                items: ['Percentage', 'Fixed amount'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                                onChanged: (val) => setState(() => _depositType = val!),
                              ),
                            ),
                            const SizedBox(width: 15),
                            Expanded(child: _buildTextField(_depositAmountController, "Deposit Amount", isNumber: true)),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 20),

                      // --- MODERN PAYMENT METHOD TAGS ---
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
                                      size: 16, color: Colors.blue[800]),
                                )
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
                                                  vertical: 12)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(12)),
                            child: IconButton(
                              icon: const Icon(Icons.add, color: Colors.white),
                              onPressed: _addPaymentMethod,
                            ),
                          )
                        ],
                      ),
                    ],
                  ),

                  _buildModernSection(
                    title: "Guest-Facing Information",
                    icon: Icons.info,
                    children: [
                      Text("Languages Spoken by Staff", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['English', 'Arabic', 'Somali', 'French', 'Swahili'].map((lang) {
                          return FilterChip(
                            label: Text(lang),
                            selected: _languages.contains(lang),
                            onSelected: (bool selected) {
                              setState(() {
                                if (selected) _languages.add(lang);
                                else _languages.remove(lang);
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      Text("Property Highlights (Up to 3)", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['Great location', 'Family-friendly', 'Business-friendly', 'Airport access', 'Beach access', 'City center', 'Excellent dining', 'Quiet property'].map((highlight) {
                          final isSelected = _highlights.contains(highlight);
                          return FilterChip(
                            label: Text(highlight),
                            selected: isSelected,
                            onSelected: (bool selected) {
                              setState(() {
                                if (selected && _highlights.length < 3) _highlights.add(highlight);
                                else if (!selected) _highlights.remove(highlight);
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),

                  _buildModernSection(
                    title: "Settings & Accessibility",
                    icon: Icons.settings,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _visibility,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Property Visibility"),
                        items: ['Published', 'Draft', 'Temporarily hidden']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) => setState(() => _visibility = val!),
                      ),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<String>(
                        value: _instantBooking,
                        style: GoogleFonts.poppins(color: Colors.black),
                        decoration: _inputDecoration("Instant Booking"),
                        items: ['Enabled', 'Requires Approval']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) => setState(() => _instantBooking = val!),
                      ),
                      const SizedBox(height: 15),
                      TextFormField(
                        controller: _accessibilityNotesController,
                        maxLines: 3,
                        style: GoogleFonts.poppins(),
                        decoration: _inputDecoration("Accessibility Notes & Info")
                            .copyWith(prefixIcon: const Icon(Icons.accessible, color: Colors.grey)),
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
                        elevation: 5,
                      ),
                      onPressed: _isLoading ? null : _addHotel,
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(widget.hotelId != null ? "SAVE CHANGES" : "PUBLISH HOTEL",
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
                child: Icon(icon, color: Colors.blue[800], size: 20),
              ),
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
        prefixIcon:
            icon != null ? Icon(icon, color: Colors.grey[400], size: 18) : null,
      ),
      validator: (v) => v!.isEmpty ? "Required" : null,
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
    context.watch<SubscriptionProvider>(); // ✅ SYNC UI GLOBALLY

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
          heroTag: 'map_picker_location_fab', // ✅ DEEP FIX: Prevents Hero tag collision crash
          backgroundColor: Colors.white,
          onPressed: _getCurrentLocation,
          child: const Icon(Icons.my_location, color: Colors.black)),
    );
  }
}

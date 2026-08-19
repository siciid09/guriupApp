import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';

// --- IMPORTANT: Ensure this points to your subscription screen ---
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class AddEditRestaurantPage extends StatefulWidget {
  final String? hotelId;
  final String? hotelName;
  final String? restaurantId;
  final String parentPlanTier;
  final DateTime? parentPlanExpiryDate;

  const AddEditRestaurantPage({
    super.key,
    this.hotelId,
    this.hotelName,
    this.restaurantId,
    this.parentPlanTier = 'free',
    this.parentPlanExpiryDate,
  });

  bool get isEditMode => restaurantId != null;

  @override
  State<AddEditRestaurantPage> createState() => _AddEditRestaurantPageState();
}

class _AddEditRestaurantPageState extends State<AddEditRestaurantPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isInitLoading = true;

  // --- USER & FREEMIUM STATE ---
  String? _currentUserRole;
  String? _assignedHotelId;
  String? _assignedHotelName;
  String _userPlan = 'free';

  // ✅ FIX: Unified multi-tier gatekeeper using real-time SubscriptionProvider
  bool get _isPro => context.read<SubscriptionProvider>().isPro;

  // --- FORM CONTROLLERS ---
  String? _selectedHotelId;
  
  // 1. Identity
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _restaurantType = 'Restaurant';
  List<String> _cuisines = ['International'];

  // 2. Guest-Facing Info
  String _priceLevel = '\$\$';
  String _internalLocation = 'Rooftop';
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _roomExtensionController = TextEditingController();

  // 3. Who Can Use This Restaurant?
  Map<String, dynamic> _hotelGuests = {'dineIn': true, 'roomService': true, 'chargeToRoom': true};
  Map<String, dynamic> _outsideGuests = {'allowed': true, 'walkIns': true, 'reservations': true, 'takeaway': true, 'onlineOrdering': false};

  // 4. Restaurant Hours
  Map<String, dynamic> _operatingHours = {}; 
  final _specialHoursController = TextEditingController(text: 'Friday: Dinner begins at 6:00 PM.');
  final _guestHoursNoteController = TextEditingController(text: 'Breakfast is served daily from 6:30 AM to 10:30 AM.');

  // 5. Dining Services
  List<String> _mealServices = ['Breakfast', 'Lunch', 'Dinner'];
  List<String> _diningOptions = ['Indoor dining', 'Outdoor dining'];
  List<String> _foodOptions = ['Halal', 'Vegetarian'];

  // 6. Reservations
  bool _reservationsEnabled = true;
  Map<String, dynamic> _reservationRules = {
    'maxPartySize': 10,
    'requirement': 'Recommended',
    'walkInsAccepted': true,
    'noticeMinutes': 30,
    'maxAdvanceDays': 30
  };

  // 7. Room Service
  bool _roomServiceEnabled = true;
  Map<String, dynamic> _roomServiceDetails = {
    'hoursType': 'Same as restaurant',
    'customHoursText': '',
    'contact': '',
    'guestOrdering': {'orderFromGuriUp': true, 'chargeToRoom': true, 'paySeparately': false},
    'notes': 'Orders placed after 10:30 PM are unavailable.'
  };

  // 8. Ordering & Payments
  List<String> _orderingMethods = ['Dine-in', 'Room Service', 'Takeaway'];
  List<String> _acceptedPayments = ['Cash', 'Card', 'Mobile Money', 'Charge to Hotel Room'];
  bool _chargeToRoomEnabled = true;

  // 9. Facilities
  List<String> _facilities = ['Free Wi-Fi', 'Air conditioning', 'Restrooms', 'Outdoor seating'];

  // 10. Media
  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = []; // Gallery Images
  final List<String> _imagesToRemove = [];
  String _coverImage = '';
  final _menuPdfUrlController = TextEditingController();
  final _menuExternalUrlController = TextEditingController();

  // 11. Public Listing
  String _status = 'Published';
  final _temporaryClosureReasonController = TextEditingController();
  Map<String, dynamic> _publicDiscovery = {
    'showOnGuriUp': true, 
    'allowPublicOrdering': true, 
    'allowPublicReservations': true
  };

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    try {
      // 1. Try to use the hotelId passed from the previous screen
      if (widget.hotelId != null) {
        _selectedHotelId = widget.hotelId;
        _assignedHotelId = widget.hotelId;
        
        if (widget.hotelName != null) {
          _assignedHotelName = widget.hotelName;
        } else {
          await _fetchAssignedHotelName();
        }
      } else {
        // 2. FALLBACK: If hotelId is null, automatically find the hotel this admin owns
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final hotelRes = await HotelApiService().getHotels(adminId: user.uid);
          if (hotelRes.isSuccess && hotelRes.data != null && hotelRes.data!.isNotEmpty) {
            final hData = hotelRes.data![0];
            _selectedHotelId = hData['id'] ?? hData['_id'];
            _assignedHotelId = _selectedHotelId;
            _assignedHotelName = hData['name'];
          }
        }
      }
    } catch (e) {
      debugPrint("Error initializing restaurant form: $e");
    }

    if (mounted) {
      setState(() {
        _currentUserRole = 'hoadmin'; 
        _userPlan = widget.parentPlanTier; 
        _assignedHotelName ??= "My Hotel"; // Fallback name
      });
    }

    // 3. Load restaurant data if editing, or kill the loading state
    if (widget.isEditMode) {
      await _loadRestaurantData();
    } else {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  Future<void> _fetchAssignedHotelName() async {
    if (_assignedHotelId == null) return;
    try {
      final response = await HotelApiService().getHotelById(_assignedHotelId!);
      if (response.isSuccess && response.data != null) {
        if (mounted) setState(() => _assignedHotelName = response.data!['name']);
      }
    } catch (e) {
      debugPrint("Error fetching hotel name: $e");
    }
  }

  Future<void> _loadRestaurantData() async {
    if (_selectedHotelId == null && widget.hotelId != null)
      _selectedHotelId = widget.hotelId;
    if (_selectedHotelId == null || widget.restaurantId == null) {
      setState(() => _isInitLoading = false);
      return;
    }

    try {
      final response = await HotelApiService().getRestaurants(_selectedHotelId!);
      if (response.isSuccess && response.data != null && mounted) {
        final restaurants = response.data!;
        final data = restaurants.firstWhere(
          (r) => (r['_id'] ?? r['id']) == widget.restaurantId,
          orElse: () => <String, dynamic>{},
        );
        
        if (data.isNotEmpty) {
          _nameController.text = data['name'] ?? '';
          _descriptionController.text = data['description'] ?? '';
          _restaurantType = data['restaurantType'] ?? 'Restaurant';
          _cuisines = List<String>.from(data['cuisines'] ?? ['International']);

          _priceLevel = data['priceLevel'] ?? '\$\$';
          _internalLocation = data['internalLocation'] ?? 'Rooftop';
          _phoneController.text = data['phone'] ?? '';
          _whatsappController.text = data['whatsapp'] ?? '';
          _roomExtensionController.text = data['roomExtension'] ?? '';

          _hotelGuests = Map<String, dynamic>.from(data['hotelGuests'] ?? _hotelGuests);
          _outsideGuests = Map<String, dynamic>.from(data['outsideGuests'] ?? _outsideGuests);

          _operatingHours = Map<String, dynamic>.from(data['operatingHours'] ?? {});
          _specialHoursController.text = data['specialHours'] ?? '';
          _guestHoursNoteController.text = data['guestHoursNote'] ?? '';

          _mealServices = List<String>.from(data['mealServices'] ?? []);
          _diningOptions = List<String>.from(data['diningOptions'] ?? []);
          _foodOptions = List<String>.from(data['foodOptions'] ?? []);

          _reservationsEnabled = data['reservationsEnabled'] ?? true;
          _reservationRules = Map<String, dynamic>.from(data['reservationRules'] ?? _reservationRules);

          _roomServiceEnabled = data['roomServiceEnabled'] ?? true;
          _roomServiceDetails = Map<String, dynamic>.from(data['roomServiceDetails'] ?? _roomServiceDetails);

          _orderingMethods = List<String>.from(data['orderingMethods'] ?? []);
          _acceptedPayments = List<String>.from(data['acceptedPayments'] ?? []);
          _chargeToRoomEnabled = data['chargeToRoomEnabled'] ?? true;

          _facilities = List<String>.from(data['facilities'] ?? []);

          _coverImage = data['coverImage'] ?? '';
          if (data['galleryImages'] is List) {
            _images = (data['galleryImages'] as List)
                .where((item) => item is String && item.isNotEmpty)
                .toList();
          }
          _menuPdfUrlController.text = data['menuPdfUrl'] ?? '';
          _menuExternalUrlController.text = data['menuExternalUrl'] ?? '';

          _status = data['status'] ?? 'Published';
          _temporaryClosureReasonController.text = data['temporaryClosureReason'] ?? '';
          _publicDiscovery = Map<String, dynamic>.from(data['publicDiscovery'] ?? _publicDiscovery);
        }
      }
    } catch (e) {
      debugPrint("Error loading restaurant: $e");
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  // --- ACTIONS ---

  void _addCustomTag() {
    final customTagCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Add Facility/Feature",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: customTagCtrl,
          decoration: const InputDecoration(hintText: "e.g. Valet Parking"),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              final newTag = customTagCtrl.text.trim();
              if (newTag.isNotEmpty) {
                setState(() {
                  if (!_facilities.contains(newTag)) {
                    _facilities.add(newTag);
                  }
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text("Add"),
          )
        ],
      ),
    );
  }

  Future<void> _pickImages() async {
    // ✅ DYNAMIC LIMITS: Read from plans.dart
    final limits = context.read<SubscriptionProvider>().limits;
    int remainingSlots = limits.maxImagesPerListing - _images.length;

    if (remainingSlots <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              "Image limit reached (${limits.maxImagesPerListing} max). Upgrade for more photos.")));
      return;
    }

    // FIX: Bounded dimensions to prevent massive 10MB 4K image uploads
    final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 80, maxWidth: 1080, maxHeight: 1080);

    if (pickedFiles.isNotEmpty) {
      setState(() {
        if (_images.length + pickedFiles.length <= limits.maxImagesPerListing) {
          _images.addAll(pickedFiles);
        } else {
          _images.addAll(pickedFiles.take(remainingSlots));
        }
      });
    }
  }

  void _removeImage(int index) {
    final image = _images[index];
    if (image is String) _imagesToRemove.add(image);
    setState(() => _images.removeAt(index));
  }

  Future<void> _deleteRestaurant() async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Delete Restaurant?"),
              content: const Text(
                  "This action cannot be undone. All menus and bookings will be lost."),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text("Cancel")),
                ElevatedButton(
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text("Delete",
                        style: TextStyle(color: Colors.white))),
              ],
            ));

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        final response = await HotelApiService().deleteRestaurant(widget.restaurantId!, _selectedHotelId!);
        if (!response.isSuccess) throw Exception(response.message);

        if (mounted) {
          Navigator.pop(context); // Go back to dashboard
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Restaurant deleted"),
              backgroundColor: Colors.green));
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          // ✅ FIX: Alert the user instead of silently failing
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text("Failed to delete: $e"),
              backgroundColor: Colors.red));
        }
      }
    }
  }

  Future<void> _saveRestaurant() async {
    if (!_formKey.currentState!.validate()) return;

    // FIX: The Ghost Hotel Database Corrupter. Prevent saving to unassigned_hotel.
    if (_selectedHotelId == null || _selectedHotelId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text("System Error: No Hotel ID assigned. Cannot save data."),
          backgroundColor: Colors.red));
      return;
    }

    // ✅ STRICT ENFORCEMENT 1: Block bandwidth burn before upload starts
    final limits = context.read<SubscriptionProvider>().limits;
    if (_images.length > limits.maxImagesPerListing) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              "Image limit exceeded. Your plan allows ${limits.maxImagesPerListing} images."),
          backgroundColor: Colors.red));
      return;
    }

    // ✅ STRICT ENFORCEMENT 2: Restaurant Listing Limit Check
    if (!widget.isEditMode) {
      final restResponse = await HotelApiService().getRestaurants(_selectedHotelId!);
      final restCount = restResponse.isSuccess && restResponse.data != null ? restResponse.data!.length : 0;
      if (restCount >= limits.maxActiveListings) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                "Listing Limit Reached (${limits.maxActiveListings} Max)."),
            backgroundColor: Colors.red));
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      final String imageFolderId = widget.isEditMode ? widget.restaurantId! : const Uuid().v4();

      List<String> finalImageUrls = [];
      List<Reference> newlyUploadedRefs = [];

      // 1. Clean up removed images
      for (final url in _imagesToRemove) {
        if (url.contains('firebasestorage.googleapis.com')) {
          try {
            await FirebaseStorage.instance.refFromURL(url).delete();
          } catch (_) {}
        }
      }

      // 2. Separate existing URLs from new files
      finalImageUrls.addAll(_images.whereType<String>());
      final newFiles = _images.whereType<XFile>().toList();

      try {
        for (var file in newFiles) {
          // FIX: Used UUID to prevent Race Condition overwrites
          final uniqueFilename = const Uuid().v4();
          final ref = FirebaseStorage.instance
              .ref()
              .child('restaurant_images')
              .child(_selectedHotelId!)
              .child(imageFolderId)
              .child('$uniqueFilename.jpg');

          // FIX: Sequential Support Web Image Uploads via bytes
          if (kIsWeb) {
            await ref.putData(await file.readAsBytes(),
                SettableMetadata(contentType: 'image/jpeg'));
          } else {
            await ref.putFile(File(file.path));
          }
          newlyUploadedRefs.add(ref);
          String downloadUrl = await ref.getDownloadURL();
          finalImageUrls.add(downloadUrl);
        }
      } catch (e) {
        for (var ref in newlyUploadedRefs) {
          try {
            await ref.delete();
          } catch (_) {}
        }
        throw Exception(
            "Image upload failed. Changes aborted to prevent orphaned files.");
      }

      final restaurantData = {
        'hotelId': _selectedHotelId,
        'hotelName': _assignedHotelName ?? widget.hotelName ?? '', // Retained metadata
        'planTier': widget.parentPlanTier, // Retained metadata
        'planExpiryDate': widget.parentPlanExpiryDate, // Retained metadata

        // 1. Identity
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'restaurantType': _restaurantType,
        'cuisines': _cuisines,

        // 2. Guest-Facing Info
        'priceLevel': _priceLevel,
        'internalLocation': _internalLocation,
        'phone': _phoneController.text.trim(),
        'whatsapp': _whatsappController.text.trim(),
        'roomExtension': _roomExtensionController.text.trim(),

        // 3. Who Can Use This Restaurant?
        'hotelGuests': _hotelGuests,
        'outsideGuests': _outsideGuests,

        // 4. Restaurant Hours
        'operatingHours': _operatingHours,
        'specialHours': _specialHoursController.text.trim(),
        'guestHoursNote': _guestHoursNoteController.text.trim(),

        // 5. Dining Services
        'mealServices': _mealServices,
        'diningOptions': _diningOptions,
        'foodOptions': _foodOptions,

        // 6. Reservations
        'reservationsEnabled': _reservationsEnabled,
        'reservationRules': _reservationRules,

        // 7. Room Service
        'roomServiceEnabled': _roomServiceEnabled,
        'roomServiceDetails': _roomServiceDetails,

        // 8. Ordering & Payments
        'orderingMethods': _orderingMethods,
        'acceptedPayments': _acceptedPayments,
        'chargeToRoomEnabled': _chargeToRoomEnabled,

        // 9. Facilities
        'facilities': _facilities,

        // 10. Media
        'coverImage': _coverImage, // Ensure you map your first uploaded file to this if needed
        'galleryImages': finalImageUrls,
        'menuPdfUrl': _menuPdfUrlController.text.trim(),
        'menuExternalUrl': _menuExternalUrlController.text.trim(),

        // 11. Public Listing
        'status': _status,
        'temporaryClosureReason': _temporaryClosureReasonController.text.trim(),
        'publicDiscovery': _publicDiscovery,
      };

      ApiResponse response;
      if (!widget.isEditMode) {
        response = await HotelApiService().createRestaurant(_selectedHotelId!, restaurantData);
      } else {
        response = await HotelApiService().updateRestaurant(widget.restaurantId!, _selectedHotelId!, restaurantData);
      }

      if (!response.isSuccess) {
        throw Exception(response.message);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Restaurant saved as ${_status.toUpperCase()}"),
            backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    context.watch<SubscriptionProvider>(); // ✅ SYNC UI IN REAL-TIME
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isInitLoading) {
      return Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: theme.primaryColor)));
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(widget.isEditMode ? "Edit Restaurant" : "Add Restaurant",
            style: GoogleFonts.poppins(
                color: theme.textTheme.bodyLarge?.color,
                fontWeight: FontWeight.w600)),
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.iconTheme.color),
        actions: [
          // Status Dropdown replacing Bottom Sheet
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: DropdownButton<String>(
                value: _status,
                underline: const SizedBox(),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.blue),
                items: ['active', 'draft', 'hidden']
                    .map((e) => DropdownMenuItem(
                        value: e,
                        child: Text(e.toUpperCase(),
                            style: const TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.bold))))
                    .toList(),
                onChanged: (v) => setState(() => _status = v!),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isPro) ...[
                // Pro Upsell Banner (Passive, non-blocking)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber)),
                  child: Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(
                              "Upgrade to Pro to unlock unlimited photos and premium features.",
                              style: GoogleFonts.poppins(fontSize: 12))),
                    ],
                  ),
                ),
              ],

              _buildSectionTitle("Basic Details", Icons.restaurant),
              _buildModernCard([
                _buildTextField(_nameController, "Restaurant Name *"),
                const SizedBox(height: 12),
                _buildTextField(_descriptionController, "Description *",
                    maxLines: 3),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _cuisines.isNotEmpty ? _cuisines.first : 'International',
                        decoration: InputDecoration(labelText: 'Cuisine *', filled: true, fillColor: isDark ? Colors.grey[900] : Colors.grey[50], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                        items: ['Somali', 'African', 'Arabic', 'International', 'Italian', 'Indian', 'Asian', 'Seafood', 'Steakhouse', 'Fast Food', 'Café / Bakery', 'Vegetarian', 'Other'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (v) => setState(() => _cuisines = [v!]),
                      )
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _restaurantType,
                        decoration: InputDecoration(labelText: 'Type *', filled: true, fillColor: isDark ? Colors.grey[900] : Colors.grey[50], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                        items: ['Restaurant', 'Fine Dining', 'Casual Dining', 'Café', 'Bar & Lounge', 'Buffet', 'Rooftop Restaurant', 'Poolside Restaurant', 'Specialty Restaurant', 'Steakhouse', 'Seafood Restaurant', 'Other'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (v) => setState(() => _restaurantType = v!),
                      )
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Price Level",
                        style: GoogleFonts.poppins(fontSize: 14)),
                    DropdownButton<String>(
                      value: _priceLevel,
                      items: ['\$', '\$\$', '\$\$\$', '\$\$\$\$']
                          .map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e,
                                  style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold))))
                          .toList(),
                      onChanged: (v) => setState(() => _priceLevel = v!),
                    ),
                  ],
                ),
              ]),
              const SizedBox(height: 20),

              _buildSectionTitle("Location & Contact", Icons.location_on),
              _buildModernCard([
                DropdownButtonFormField<String>(
                  value: _internalLocation,
                  decoration: InputDecoration(labelText: 'Location / Floor *', filled: true, fillColor: isDark ? Colors.grey[900] : Colors.grey[50], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                  items: ['Lobby', 'Ground Floor', 'First Floor', 'Rooftop', 'Poolside', 'Garden', 'Beachfront', 'Basement', 'Other type'].map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                  onChanged: (v) => setState(() => _internalLocation = v!),
                ),
                const SizedBox(height: 12),
                _buildTextField(_roomExtensionController,
                    "Room Phone Extension (e.g. Dial 401)",
                    isNumber: true),
                const Divider(height: 32),

                SwitchListTile(
                  title: Text("Open to Public",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text("Non-guests can dine here.",
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey)),
                  value: _outsideGuests['allowed'] ?? true,
                  activeColor: Colors.blue,
                  onChanged: (v) => setState(() => _outsideGuests['allowed'] = v),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_outsideGuests['allowed'] == true) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildTextField(
                              _phoneController, "Public Phone",
                              isNumber: true)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _buildTextField(
                              _whatsappController, "WhatsApp",
                              isNumber: true)),
                    ],
                  ),
                ]
              ]),
              const SizedBox(height: 20),

              _buildSectionTitle("Dining & Services", Icons.room_service),
              _buildModernCard([
                _buildTextField(_guestHoursNoteController,
                    "Guest Hours Note (e.g. 08:00 AM - 11:00 PM)"),
                const SizedBox(height: 12),
                _buildTextField(_specialHoursController,
                    "Special Hours (e.g. Closed on Fridays)"),
                const Divider(height: 32),
                SwitchListTile(
                  title: Text("Offers Room Service",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  value: _roomServiceEnabled,
                  activeColor: Colors.orange,
                  onChanged: (v) => setState(() => _roomServiceEnabled = v),
                  contentPadding: EdgeInsets.zero,
                ),
                const Divider(height: 32),
                SwitchListTile(
                  title: Text("Enable Reservations",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  value: _reservationsEnabled,
                  activeColor: Colors.green,
                  onChanged: (v) => setState(() => _reservationsEnabled = v),
                  contentPadding: EdgeInsets.zero,
                ),
              ]),
              const SizedBox(height: 20),

              _buildSectionTitle("Visuals", Icons.photo_library),
              _buildMediaCard(),
              const SizedBox(height: 20),

              _buildSectionTitle("Facilities & Features", Icons.local_offer),
              _buildModernCard([
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Select facilities",
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.grey)),
                    TextButton.icon(
                        onPressed: _addCustomTag,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text("Add Facility"))
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: ['Free Wi-Fi', 'Air conditioning', 'Wheelchair accessible', 'Parking', "Children's seating", 'High chairs', 'Restrooms', 'Outdoor seating', 'Private dining', 'Live entertainment', ..._facilities.where((f) => !['Free Wi-Fi', 'Air conditioning', 'Wheelchair accessible', 'Parking', "Children's seating", 'High chairs', 'Restrooms', 'Outdoor seating', 'Private dining', 'Live entertainment'].contains(f))].map((tag) {
                    final isSelected = _facilities.contains(tag);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _facilities.remove(tag);
                          } else {
                            _facilities.add(tag);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.primaryColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: isSelected
                                  ? theme.primaryColor
                                  : Colors.grey[400]!),
                        ),
                        child: Text(tag,
                            style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: isSelected
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white
                                        : Colors.black87))),
                      ),
                    );
                  }).toList(),
                )
              ]),

              const SizedBox(height: 40),

              // SAVE BUTTON
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.of(context).viewInsets.bottom + 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      onPressed: _isLoading ? null : _saveRestaurant,
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 3))
                          : Text("SAVE CHANGES",
                              style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2)),
                    ),
                  ),
                ),
              ),

              // DELETE BUTTON (Only shown in Edit Mode)
              if (widget.isEditMode) ...[
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(
                      onPressed: _isLoading ? null : _deleteRestaurant,
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      label: Text("Delete Restaurant",
                          style: GoogleFonts.poppins(
                              color: Colors.red, fontWeight: FontWeight.bold))),
                ),
                const SizedBox(height: 40),
              ]
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaCard() {
    return _buildModernCard([
      if (_images.isNotEmpty)
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _images.length,
            itemBuilder: (ctx, i) {
              final image = _images[i];
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: Stack(children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: image is XFile
                          // FIX: Flutter Web compatibility for local image previews
                          ? (kIsWeb
                              ? Image.network(image.path,
                                  width: 100, height: 100, fit: BoxFit.cover)
                              : Image.file(File(image.path),
                                  width: 100, height: 100, fit: BoxFit.cover))
                          : CachedNetworkImage(
                              imageUrl: image,
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover)),
                  Positioned(
                      top: 0,
                      right: 0,
                      child: GestureDetector(
                          onTap: () => _removeImage(i),
                          child: const CircleAvatar(
                              backgroundColor: Colors.white,
                              radius: 10,
                              child: Icon(Icons.close,
                                  size: 14, color: Colors.red))))
                ]),
              );
            },
          ),
        ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _pickImages,
        icon: const Icon(Icons.add_photo_alternate),
        label: Text(_isPro ? "Add Photos (Unlimited)" : "Add Photos (Max 1)"),
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 45)),
      ),
    ]);
  }

  Widget _buildModernCard(List<Widget> children) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.transparent),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
          ]),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(children: [
        Icon(icon, size: 18, color: theme.primaryColor),
        const SizedBox(width: 8),
        Text(title,
            style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: theme.textTheme.bodyLarge?.color))
      ]),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label,
      {bool isNumber = false, int maxLines = 1}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return TextFormField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: maxLines,
      style: GoogleFonts.poppins(
          fontSize: 14, color: theme.textTheme.bodyLarge?.color),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
        filled: true,
        fillColor: isDark ? Colors.grey[900] : Colors.grey[50],
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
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
}

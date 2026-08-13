import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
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
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _cuisineController = TextEditingController();
  final _typeController = TextEditingController(); // e.g. Cafe, Fine Dining
  String _priceLevel = '\$\$';
  String _status = 'active'; // REPLACED Bottom Sheet with Dropdown

  // Hotel Context Fields
  final _internalLocationController = TextEditingController();
  final _roomExtensionController = TextEditingController();
  bool _isPublic = true; // Can non-guests eat here?

  // Operating Hours
  final _hoursController = TextEditingController(text: "08:00 AM - 11:00 PM");
  final _hoursNoteController = TextEditingController();

  // Room Service & Booking
  bool _offersRoomService = false;
  final _roomServiceHoursController = TextEditingController();
  bool _requiresBooking = false;
  final _tableCapacityController = TextEditingController(text: "0");

  // Public Contact (Hidden if not public)
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();

  // Media
  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = [];
  final List<String> _imagesToRemove = [];

  // Tags (Consolidated to 12 Super Important Hotel Tags)
  final List<String> _availableTags = [
    'Family Friendly',
    'Halal',
    'Vegan Options',
    'Outdoor Seating',
    'Live Music',
    'Valet Parking',
    'Scenic View',
    'Wheelchair Accessible',
    'Fine Dining',
    'Buffet Available',
    'Adults Only',
    'Pet Friendly'
  ];
  final Set<String> _selectedTags = {};

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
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
          final data = doc.data()!;
          setState(() {
            _currentUserRole = data['role'] ?? 'user';
            _userPlan = data['planTier'] ?? 'free';
            _assignedHotelId = data['managedHotelId'];

            if (_currentUserRole == 'hoadmin' && _assignedHotelId != null) {
              _selectedHotelId = _assignedHotelId;
              _fetchAssignedHotelName();
            } else if (widget.hotelId != null) {
              _selectedHotelId = widget.hotelId;
            }
          });
        }
      } catch (e) {
        debugPrint("Error fetching user data: $e");
      }
    }

    if (widget.isEditMode) {
      await _loadRestaurantData();
    } else {
      setState(() => _isInitLoading = false);
    }
  }

  Future<void> _fetchAssignedHotelName() async {
    if (_assignedHotelId == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_assignedHotelId)
          .get();
      if (doc.exists) setState(() => _assignedHotelName = doc.data()?['name']);
    } catch (e) {
      debugPrint("Error hotel name: $e");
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
      final doc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('restaurants')
          .doc(widget.restaurantId)
          .get();

      if (doc.exists && mounted) {
        final data = (doc.data() as Map<String, dynamic>?) ?? {};
        _nameController.text = data['name'] ?? '';
        _descriptionController.text = data['description'] ?? '';
        _cuisineController.text = data['cuisineType'] ?? '';
        _typeController.text = data['restaurantType'] ?? '';
        _priceLevel = data['priceLevel'] ?? '\$\$';
        _status = data['status'] ?? 'active';
        _isPublic = data['isPublic'] ?? true;

        // Hotel Context Load
        _internalLocationController.text = data['internalLocation'] ?? '';
        _roomExtensionController.text = data['roomExtension'] ?? '';
        _offersRoomService = data['offersRoomService'] ?? false;
        _roomServiceHoursController.text = data['roomServiceHours'] ?? '';
        _requiresBooking = data['requiresBooking'] ?? false;
        _tableCapacityController.text = (data['tableCapacity'] ?? 0).toString();

        // FIX: Data Loss Bug. Look for generic standardHours, fallback to old 'monday' map if migrating
        if (data['standardHours'] != null) {
          _hoursController.text = data['standardHours'];
        } else if (data['operatingHours'] is Map) {
          _hoursController.text = data['operatingHours']['monday'] ?? '';
        }
        _hoursNoteController.text = data['hoursNote'] ?? '';

        if (data['contact'] is Map) {
          _phoneController.text = data['contact']['phone'] ?? '';
          _whatsappController.text = data['contact']['whatsapp'] ?? '';
        }

        if (data['tags'] is List) {
          for (var tag in (data['tags'] as List)) {
            _selectedTags.add(tag.toString());
            // Add custom tags to available pool if they aren't there
            if (!_availableTags.contains(tag.toString())) {
              _availableTags.add(tag.toString());
            }
          }
        }

        if (data['images'] is List) {
          _images = (data['images'] as List)
              .where((item) => item is String && item.isNotEmpty)
              .toList();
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
        title: Text("Add Custom Tag",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: customTagCtrl,
          decoration: const InputDecoration(hintText: "e.g. Seafood Specialty"),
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
                  if (!_availableTags.contains(newTag))
                    _availableTags.add(newTag);
                  _selectedTags.add(newTag);
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text("Add Tag"),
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
        await FirebaseFirestore.instance
            .collection('hotels')
            .doc(_selectedHotelId)
            .collection('restaurants')
            .doc(widget.restaurantId)
            .delete();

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
      final restSnapshot = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('restaurants')
          .count()
          .get();
      if (restSnapshot.count! >= limits.maxActiveListings) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                "Listing Limit Reached (${limits.maxActiveListings} Max)."),
            backgroundColor: Colors.red));
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      final hotelRef =
          FirebaseFirestore.instance.collection('hotels').doc(_selectedHotelId);
      final collection = hotelRef.collection('restaurants');
      final restaurantRef = widget.isEditMode
          ? collection.doc(widget.restaurantId)
          : collection.doc();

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
              .child(restaurantRef.id)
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
        'hotelName': _assignedHotelName ?? widget.hotelName ?? '',
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'cuisineType': _cuisineController.text.trim(),
        'restaurantType': _typeController.text.trim(),
        'priceLevel': _priceLevel,
        'status': _status,
        'isPublic': _isPublic,
        'internalLocation': _internalLocationController.text.trim(),
        'roomExtension': _roomExtensionController.text.trim(),
        'offersRoomService': _offersRoomService,
        'roomServiceHours': _roomServiceHoursController.text.trim(),
        'requiresBooking': _requiresBooking,
        'tableCapacity':
            int.tryParse(_tableCapacityController.text.trim()) ?? 0,
        'standardHours':
            _hoursController.text.trim(), // FIX: Generic standard hours
        'hoursNote': _hoursNoteController.text.trim(),
        'images': finalImageUrls,
        'tags': _selectedTags.toList(),
        'contact': {
          'phone': _isPublic ? _phoneController.text.trim() : '',
          'whatsapp': _isPublic ? _whatsappController.text.trim() : '',
        },
        'planTier': widget.parentPlanTier,
        'planExpiryDate': widget.parentPlanExpiryDate,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (!widget.isEditMode) {
        restaurantData['createdAt'] = FieldValue.serverTimestamp();
        await restaurantRef.set(restaurantData);
      } else {
        await restaurantRef.update(restaurantData);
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
                        child: _buildTextField(
                            _cuisineController, "Cuisine (e.g. Italian) *")),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTextField(
                            _typeController, "Type (e.g. Cafe) *")),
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
                _buildTextField(_internalLocationController,
                    "Hotel Floor / Location (e.g. Rooftop, Tower B)"),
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
                  value: _isPublic,
                  activeColor: Colors.blue,
                  onChanged: (v) => setState(() => _isPublic = v),
                  contentPadding: EdgeInsets.zero,
                ),
                // FIX: Hide public contact info if it's a private hotel restaurant
                if (_isPublic) ...[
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
                _buildTextField(_hoursController,
                    "Standard Hours (e.g. 08:00 AM - 11:00 PM)"),
                const SizedBox(height: 12),
                _buildTextField(_hoursNoteController,
                    "Hours Note (e.g. Closed on Fridays)"),
                const Divider(height: 32),
                SwitchListTile(
                  title: Text("Offers Room Service",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  value: _offersRoomService,
                  activeColor: Colors.orange,
                  onChanged: (v) => setState(() => _offersRoomService = v),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_offersRoomService) ...[
                  const SizedBox(height: 8),
                  _buildTextField(_roomServiceHoursController,
                      "Room Service Hours (e.g. 24/7 or same as above)"),
                ],
                const Divider(height: 32),
                SwitchListTile(
                  title: Text("Requires Booking",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  value: _requiresBooking,
                  activeColor: Colors.green,
                  onChanged: (v) => setState(() => _requiresBooking = v),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_requiresBooking) ...[
                  const SizedBox(height: 8),
                  _buildTextField(_tableCapacityController,
                      "Max Seating Capacity (e.g. 50)",
                      isNumber: true),
                ]
              ]),
              const SizedBox(height: 20),

              _buildSectionTitle("Visuals", Icons.photo_library),
              _buildMediaCard(),
              const SizedBox(height: 20),

              _buildSectionTitle("Tags & Features", Icons.local_offer),
              _buildModernCard([
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Select all that apply",
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.grey)),
                    TextButton.icon(
                        onPressed: _addCustomTag,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text("Custom Tag"))
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _availableTags.map((tag) {
                    final isSelected = _selectedTags.contains(tag);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedTags.remove(tag);
                          } else {
                            _selectedTags.add(tag);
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

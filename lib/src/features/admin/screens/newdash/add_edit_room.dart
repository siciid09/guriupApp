import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// --- IMPORTANT: Ensure this import points to your subscription file ---
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:provider/provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:uuid/uuid.dart';

class AddEditRoomPage extends StatefulWidget {
  final String? hotelId;
  final String? hotelName;
  final String? roomId;
  final String parentPlanTier;
  final DateTime? parentPlanExpiryDate;

  const AddEditRoomPage({
    super.key,
    this.hotelId,
    this.hotelName,
    this.roomId,
    this.parentPlanTier = 'free',
    this.parentPlanExpiryDate,
  });

  bool get isEditMode => roomId != null;

  @override
  State<AddEditRoomPage> createState() => _AddEditRoomPageState();
}

class _AddEditRoomPageState extends State<AddEditRoomPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isInitLoading = true;

  // --- NEW: Status State ---
  String _status = 'published';

  // --- USER STATE ---
  String? _currentUserRole;
  String? _assignedHotelId;
  String? _assignedHotelName;
  String _userPlan = 'free';

  // --- FORM STATE ---
  String? _selectedHotelId;

  final _roomTypeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _bedTypeController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _taxesController = TextEditingController();
  final _numRoomsController = TextEditingController();
  final _minStayController = TextEditingController();
  final _cancellationPolicyController = TextEditingController();
  String _smokingPolicy = 'Non-Smoking';
  final _videoUrlController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = [];
  final List<String> _imagesToRemove = [];

  final Map<String, List<String>> _amenityCategories = {
    'Basics': [
      'Free Wi-Fi',
      'Air Conditioning',
      'Private Bathroom',
      'TV',
      'Towels'
    ],
    'Comfort': [
      'Balcony',
      'Sea View',
      'City View',
      'Soundproofing',
      'Blackout Curtains'
    ],
    'Appliances': [
      'Mini Fridge',
      'Coffee Maker',
      'Hairdryer',
      'Ironing Facilities'
    ],
    'Premium': [
      'Jacuzzi',
      'Private Pool',
      'Smart Room Controls',
      'Work Desk',
      'Safe'
    ],
    'Access': ['Wheelchair Accessible', 'Elevator Access', 'Ground Floor'],
  };

  final Map<String, bool> _selectedFeatures = {};
  final List<String> _proCategories = ['Premium', 'Appliances'];
  bool _isFeatured = false;

  bool get _isPro => PlanConfig.isPro(PlanConfig.parseTier(_userPlan));

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  @override
  void dispose() {
    _roomTypeController.dispose();
    _descriptionController.dispose();
    _maxOccupancyController.dispose();
    _roomSizeController.dispose();
    _bedTypeController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _taxesController.dispose();
    _numRoomsController.dispose();
    _minStayController.dispose();
    _cancellationPolicyController.dispose();
    _videoUrlController.dispose();
    super.dispose();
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
      debugPrint("Error initializing room form: $e");
    }

    if (mounted) {
      setState(() {
        _currentUserRole = 'hoadmin'; 
        _userPlan = widget.parentPlanTier; 
        _assignedHotelName ??= "My Hotel"; // 🔥 FIX: Forces text to update so it never says 'Loading...'
      });
    }

    // 3. Load room data if editing, or kill the loading state
    if (widget.isEditMode) {
      await _loadRoomData();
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
  Future<void> _loadRoomData() async {
    if (_selectedHotelId == null && widget.hotelId != null)
      _selectedHotelId = widget.hotelId;
    if (_selectedHotelId == null || widget.roomId == null) {
      setState(() => _isInitLoading = false);
      return;
    }

    try {
      final response = await HotelApiService().getRoomById(widget.roomId!);

      if (response.isSuccess && response.data != null && mounted) {
        final data = response.data!;
        _roomTypeController.text = data['roomTypeName'] ?? '';
        _descriptionController.text = data['description'] ?? '';
        _maxOccupancyController.text = (data['maxOccupancy'] ?? '').toString();
        _roomSizeController.text = (data['roomSize'] ?? '').toString();
        _bedTypeController.text = data['bedType'] ?? '';
        _priceController.text = (data['pricePerNight'] ?? data['basePrice'] ?? 0.0).toString();
        _discountPriceController.text = data['discountPrice'] != null
            ? data['discountPrice'].toString()
            : '';
        _taxesController.text = data['taxes'] ?? '';
        _numRoomsController.text = (data['numberOfRooms'] ?? 1).toString();
        _minStayController.text = (data['minStay'] ?? 1).toString();
        _status = data['status'] ?? data['inventoryStatus'] ?? 'published';

        if (data['policies'] is Map) {
          final policies = data['policies'] as Map<String, dynamic>;
          _smokingPolicy = policies['smoking'] ?? 'Non-Smoking';
          _cancellationPolicyController.text = policies['cancellation'] ?? '';
        } else if (data['smokingPolicy'] != null) {
          _smokingPolicy = data['smokingPolicy'];
        }

        if (data['features'] is Map) {
          final fetchedFeatures = data['features'] as Map<String, dynamic>;
          fetchedFeatures.forEach((key, value) {
            if (value == true) _selectedFeatures[key] = true;
          });
        } else if (data['amenities'] is List) {
          for (var a in (data['amenities'] as List)) {
            _selectedFeatures[a.toString()] = true;
          }
        }

        if (data['images'] is List) {
          _images = (data['images'] as List)
              .where((item) => item is String && item.isNotEmpty)
              .toList();
        }

        _videoUrlController.text = data['videoUrl'] ?? '';
        _isFeatured = data['isFeatured'] ?? false;
      }
    } catch (e) {
      debugPrint("Error loading room: $e");
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  // --- The Modern Status Popup ---
  void _showStatusSelection() {
    if (!_formKey.currentState!.validate()) return;
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please add at least 1 photo.")));
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 24),
            Text("Publishing Options",
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black)),
            const SizedBox(height: 8),
            Text("Choose how you want to save this room.",
                style: GoogleFonts.poppins(color: Colors.grey)),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.cancel, color: Colors.grey),
                    label: const Text("Cancel",
                        style: TextStyle(color: Colors.grey)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Colors.grey),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _saveRoom(status: 'published');
                    },
                    icon: const Icon(Icons.check_circle),
                    label: const Text("Confirm & Publish"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _saveRoom({required String status}) async {
    setState(() => _isLoading = true);
    try {
      final limits =
          PlanConfig.getLimits(PlanConfig.parseTier(widget.parentPlanTier));

      // ✅ STRICT ENFORCEMENT 1: Room Listing Limits
      if (!widget.isEditMode) {
        final roomsResponse = await HotelApiService().getRooms(_selectedHotelId!);
        final roomsCount = roomsResponse.isSuccess && roomsResponse.data != null ? roomsResponse.data!.length : 0;
        if (roomsCount >= limits.maxActiveListings) {
          setState(() => _isLoading = false);
          _showUpgradeDialog(
              "Room Limit Reached (${limits.maxActiveListings} Max)");
          return;
        }
      }

      // ✅ STRICT ENFORCEMENT 2: Image Upload Limits (Bandwidth Protection)
      if (_images.length > limits.maxImagesPerListing) {
        setState(() => _isLoading = false);
        _showUpgradeDialog(
            "Image Limit Exceeded (${limits.maxImagesPerListing} Max)");
        return;
      }

      final String imageFolderId = widget.isEditMode ? widget.roomId! : const Uuid().v4();
      final List<String> imageUrls = await _uploadAndManageImages(imageFolderId);

      Map<String, bool> finalFeatures = {};
      _selectedFeatures.forEach((key, val) {
        if (val) finalFeatures[key] = true;
      });

      final roomData = {
        'roomTypeName': _roomTypeController.text.trim(),
        'description': _descriptionController.text.trim(),
        'maxOccupancy': _maxOccupancyController.text.trim(),
        'roomSize': _roomSizeController.text.trim(),
        'bedType': _bedTypeController.text.trim(),
        'pricePerNight': double.tryParse(_priceController.text) ?? 0.0,
        'discountPrice': _discountPriceController.text.isNotEmpty
            ? double.tryParse(_discountPriceController.text)
            : null,
        'taxes': _taxesController.text.trim(),
        'minStay': int.tryParse(_minStayController.text) ?? 1,
        'policies': {
          'smoking': _smokingPolicy,
          'cancellation': _cancellationPolicyController.text.trim()
        },
        'features': finalFeatures,
        'images': imageUrls,
        'status': status,
        'videoUrl': _isPro ? _videoUrlController.text.trim() : null,
        'isFeatured': _isPro && _isFeatured,
        'planTier': widget.parentPlanTier,
        'planExpiryDate': widget.parentPlanExpiryDate,
      };

      ApiResponse response;
      if (!widget.isEditMode) {
        response = await HotelApiService().createRoom(_selectedHotelId!, roomData);
      } else {
        response = await HotelApiService().updateRoom(widget.roomId!, _selectedHotelId!, roomData);
      }

      if (!response.isSuccess) {
        throw Exception(response.message);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Room successfully saved as $status"),
            backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImages() async {
    // ✅ DYNAMIC LIMITS: Read from plans.dart
    final limits =
        PlanConfig.getLimits(PlanConfig.parseTier(widget.parentPlanTier));
    int remainingSlots = limits.maxImagesPerListing - _images.length;

    if (remainingSlots <= 0) {
      _showUpgradeDialog(
          "Unlimited Photos (Limit Reached: ${limits.maxImagesPerListing})");
      return;
    }

    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 80);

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

  Future<List<String>> _uploadAndManageImages(String roomId) async {
    for (final url in _imagesToRemove) {
      if (url.contains('firebasestorage.googleapis.com')) {
        try {
          await FirebaseStorage.instance.refFromURL(url).delete();
        } catch (e) {}
      }
    }

    List<String> finalImageUrls = [];
    finalImageUrls.addAll(_images.whereType<String>());
    final newFiles = _images.whereType<XFile>().toList();

    // ✅ FIX: Sequential, Web-Safe image uploading to prevent OOM
    for (var file in newFiles) {
      final ref = FirebaseStorage.instance
          .ref()
          .child('room_images')
          .child(_selectedHotelId!)
          .child(roomId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${file.name}');

      if (kIsWeb) {
        await ref.putData(await file.readAsBytes());
      } else {
        await ref.putFile(File(file.path));
      }
      String downloadUrl = await ref.getDownloadURL();
      finalImageUrls.add(downloadUrl);
    }

    return finalImageUrls;
  }

  void _showUpgradeDialog(String feature) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                  colors: [Color(0xFF1A1A2E), Color(0xFF16213E)])),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 50),
              const SizedBox(height: 16),
              Text("Unlock $feature",
                  style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(
                  "Free users are limited to 3 rooms and 1 photo per room. Upgrade to Pro for unlimited access.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(color: Colors.grey[400])),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              const SubscriptionScreen(initialIsHotel: true)));
                },
                child: const Text("Upgrade Now"),
              ),
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Maybe Later",
                      style: TextStyle(color: Colors.grey))),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(widget.isEditMode ? "Edit Room" : "Add Room",
            style: GoogleFonts.poppins(
                color: Colors.black, fontWeight: FontWeight.w600)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHotelInfoSection(),
              const SizedBox(height: 20),
              _buildSectionTitle("Basic Details", Icons.bed),
              _buildModernCard([
                _buildTextField(_roomTypeController,
                    "Room Name or Number (e.g. Room 101) *"),
                const SizedBox(height: 12),
                _buildTextField(_descriptionController, "Description *",
                    maxLines: 3),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _buildTextField(
                            _maxOccupancyController, "Max Guests *",
                            isNumber: true)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTextField(_roomSizeController, "Size (m²)",
                            isNumber: true)),
                  ],
                ),
                const SizedBox(height: 12),
                _buildTextField(_bedTypeController, "Bed Type"),
              ]),
              const SizedBox(height: 20),
              _buildSectionTitle("Pricing & Inventory", Icons.attach_money),
              _buildModernCard([
                Row(
                  children: [
                    Expanded(
                        child: _buildTextField(
                            _priceController, "Price/Night (\$)*",
                            isNumber: true)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTextField(
                            _discountPriceController, "Discount Price",
                            isNumber: true)),
                  ],
                ),
                const SizedBox(height: 12),
                _buildTextField(_minStayController, "Min Stay (Days)",
                    isNumber: true),
              ]),
              const SizedBox(height: 20),
              _buildSectionTitle("Visuals", Icons.photo_library),
              _buildMediaCard(),
              const SizedBox(height: 20),
              _buildSectionTitle("Amenities", Icons.pool),
              ..._amenityCategories.entries.map((entry) {
                final category = entry.key;
                final features = entry.value;
                final isLocked = !_isPro && _proCategories.contains(category);
                return _buildModernCard([
                  Row(children: [
                    Text(category,
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    if (isLocked) ...[
                      const Spacer(),
                      const Icon(Icons.lock, size: 14, color: Colors.amber)
                    ]
                  ]),
                  const Divider(),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: features.map((feature) {
                      final isSelected = _selectedFeatures[feature] ?? false;
                      return GestureDetector(
                        onTap: () {
                          if (isLocked) {
                            _showUpgradeDialog(category);
                            return;
                          }
                          setState(() {
                            _selectedFeatures[feature] = !isSelected;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.blue
                                : (isLocked ? Colors.grey[100] : Colors.white),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: isSelected
                                    ? Colors.blue
                                    : Colors.grey[300]!),
                          ),
                          child: Text(feature,
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: isSelected
                                      ? Colors.white
                                      : (isLocked
                                          ? Colors.grey
                                          : Colors.black87))),
                        ),
                      );
                    }).toList(),
                  )
                ]);
              }),
              const SizedBox(height: 20),
              _buildSectionTitle("Policies", Icons.policy),
              _buildModernCard([
                DropdownButtonFormField<String>(
                  value: _smokingPolicy,
                  decoration: _inputDeco("Smoking Policy"),
                  items: ['Non-Smoking', 'Smoking Allowed', 'Balcony Only']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) => setState(() => _smokingPolicy = val!),
                ),
                const SizedBox(height: 12),
                _buildTextField(
                    _cancellationPolicyController, "Cancellation Policy"),
              ]),
              const SizedBox(height: 40),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.of(context).viewInsets.bottom + 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      onPressed: _isLoading ? null : _showStatusSelection,
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              widget.isEditMode
                                  ? "CONTINUE TO SAVE"
                                  : "CONTINUE TO PUBLISH",
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHotelInfoSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.blue[50], borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.domain, color: Colors.blue),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.isEditMode ? "Editing Room In:" : "Adding Room To:",
              style:
                  GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600])),
          Text(_assignedHotelName ?? widget.hotelName ?? "Unknown Hotel",
              style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue[900])),
        ])
      ]),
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
                          ? Image.file(File(image.path),
                              width: 100, height: 100, fit: BoxFit.cover)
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
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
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
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(children: [
        Icon(icon, size: 18, color: Colors.blue[800]),
        const SizedBox(width: 8),
        Text(title,
            style:
                GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600))
      ]),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label,
      {bool isNumber = false, int maxLines = 1}) {
    return TextFormField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: maxLines,
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: _inputDeco(label),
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

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.grey[50],
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}

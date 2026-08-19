import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:http/http.dart' as http;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/features/admin/screens/newdash/premium_lock_widget.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- IMPORTS ---
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/common/widgets/map_picker_screen.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/admin/screens/tenantassign.dart';

class AddPropertyScreen extends StatefulWidget {
  /// If [property] is null, it operates in Add Mode.
  /// If provided, it switches to Edit Mode.
  final Property? property;

  const AddPropertyScreen({super.key, this.property});

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  bool get _isEditMode => widget.property != null;

  // --- STATES ---
  bool _isLoadingData = true;
  bool _isSaving = false;
  String _userPlan = 'free';
  DateTime? _planExpiryDate;
  bool _isLocked = false;

  // --- TENANT ASSIGNMENT ---
  String? _assignedTenantId;
  Map<String, dynamic>? _assignedTenantData;

  // --- CONTROLLERS ---
  late TextEditingController _titleController;
  late TextEditingController _slugController;
  bool _slugManuallyEdited = false;
  late TextEditingController _descriptionController;
  late TextEditingController _priceController;
  late TextEditingController _discountPriceController;
  late TextEditingController _keywordsController;
  late TextEditingController _cityController;
  late TextEditingController _areaController;
  late TextEditingController _gpsController;
  late TextEditingController _sizeController;
  late TextEditingController _videoUrlController;

  late TextEditingController _bedroomsController;
  late TextEditingController _bathroomsController;
  late TextEditingController _floorLevelController;
  late TextEditingController _seatingCapacityController;
  late TextEditingController _shopCountController;
  late TextEditingController _floorCountController;
  late TextEditingController _workspaceAreaController;

  // --- VARIABLES ---
  late String _selectedType;
  late String _saleType;
  late bool _isForSale;
  late bool _isFeatured;
  late bool _hasDiscount;
  late bool _isArchived;
  LatLng? _selectedLocation;

  // --- BOOLEANS ---
  bool _isFurnished = false;
  bool _hasBalcony = false;
  bool _hasGarden = false;
  bool _hasPool = false;
  bool _isSingleFloor = false;
  bool _hasPorch = false;
  bool _hasKitchenette = false;
  bool _hasGate = false;
  bool _waterAvailable = false;
  bool _hasParking = false;
  bool _kitchenIncluded = false;
  bool _openPlan = false;
  bool _hasLaundry = false;
  bool _hasMeetingRoom = false;
  bool _hasInternet = false;
  bool _hasFence = false;
  bool _hasShopfront = false;
  bool _hasStorage = false;
  bool _hasRestroom = false;
  bool _hasAirConditioning = false;
  bool _hasFoodCourt = false;
  bool _hasSecurity = false;
  bool _hasElevators = false;
  bool _hasStage = false;

  String _roadAccess = 'Paved';

  // --- MEDIA ---
  final ImagePicker _picker = ImagePicker();
  List<String> _existingImages = [];
  List<String> _imagesToDelete = [];
  List<XFile> _newImages = [];

  final List<String> _propertyTypes = [
    'House',
    'Apartment',
    'Villa',
    'Bungalow',
    'Studio',
    'Office',
    'Business',
    'Mall',
    'Building',
    'Land',
    'Hall'
  ];

  bool get _isResidential =>
      ['House', 'Apartment', 'Villa', 'Bungalow'].contains(_selectedType);
  bool get _isStudio => _selectedType == 'Studio';
  bool get _isCommercial =>
      ['Office', 'Business', 'Mall', 'Building'].contains(_selectedType);
  bool get _isLand => _selectedType == 'Land';
  bool get _isHall => _selectedType == 'Hall';
  // ✅ FIX: Enforce Expiry Date security check
  bool get _isPro {
    if (_planExpiryDate != null && DateTime.now().isAfter(_planExpiryDate!))
      return false;
    return PlanConfig.isPro(PlanConfig.parseTier(_userPlan));
  }

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _onTitleChanged() {
    if (!_slugManuallyEdited) {
      String autoSlug = _titleController.text
          .toLowerCase()
          .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');

      if (autoSlug != _slugController.text) {
        _slugController.text = autoSlug;
      }
    }
  }

  void _initializeData() {
    final p = widget.property;

    // Controllers Initialization
    _titleController = TextEditingController(text: p?.title ?? '');
    _titleController.addListener(_onTitleChanged);

    String initialSlug = p != null
        ? p.title
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
            .replaceAll(RegExp(r'^-+|-+$'), '')
        : '';

    _slugController = TextEditingController(text: initialSlug);
    if (p != null) _slugManuallyEdited = true;

    _descriptionController = TextEditingController(text: p?.description ?? '');
    _priceController =
        TextEditingController(text: p != null ? p.price.toString() : '');
    _discountPriceController = TextEditingController(
        text: p != null ? p.discountPrice.toString() : '');
    _keywordsController =
        TextEditingController(text: p?.keywords.join(', ') ?? '');
    _cityController = TextEditingController(text: p?.location['city'] ?? '');
    _areaController = TextEditingController(text: p?.location['area'] ?? '');
    _gpsController =
        TextEditingController(text: p?.location['gpsCoordinates'] ?? '');
    _videoUrlController = TextEditingController(text: p?.videoUrl ?? '');

    Map<String, dynamic> f = p?.features ?? {};

    _sizeController = TextEditingController(text: (f['size'] ?? '').toString());
    _bedroomsController =
        TextEditingController(text: (f['bedrooms'] ?? '').toString());
    _bathroomsController =
        TextEditingController(text: (f['bathrooms'] ?? '').toString());
    _floorLevelController =
        TextEditingController(text: (f['floorLevel'] ?? '').toString());
    _seatingCapacityController =
        TextEditingController(text: (f['seatingCapacity'] ?? '').toString());
    _shopCountController =
        TextEditingController(text: (f['shopCount'] ?? '').toString());
    _floorCountController =
        TextEditingController(text: (f['floorCount'] ?? '').toString());
    _workspaceAreaController =
        TextEditingController(text: (f['workspaceArea'] ?? '').toString());

    _selectedType =
        _propertyTypes.contains(p?.type) ? p!.type : _propertyTypes.first;
    _isForSale = p?.isForSale ?? false;
    _saleType = _isForSale ? 'Sale' : 'Rent';
    _isFeatured = p?.featured ?? false;
    _hasDiscount = p?.hasDiscount ?? false;
    _isArchived = p?.isArchived ?? false;

    if (p != null) {
      _existingImages = List.from(p.images);
      if (p.location['lat'] != null && p.location['lng'] != null) {
        _selectedLocation = LatLng(p.location['lat'], p.location['lng']);
      }
    }

    _roadAccess = f['roadAccess'] ?? 'Paved';
    _isFurnished = f['isFurnished'] ?? false;
    _hasBalcony = f['hasBalcony'] ?? false;
    _hasGarden = f['hasGarden'] ?? false;
    _hasPool = f['hasPool'] ?? false;
    _isSingleFloor = f['isSingleFloor'] ?? false;
    _hasPorch = f['hasPorch'] ?? false;
    _hasKitchenette = f['hasKitchenette'] ?? false;
    _hasGate = f['hasGate'] ?? false;
    _waterAvailable = f['waterAvailable'] ?? false;
    _hasParking = f['hasParking'] ?? false;
    _kitchenIncluded = f['kitchenIncluded'] ?? false;
    _openPlan = f['openPlan'] ?? false;
    _hasLaundry = f['hasLaundry'] ?? false;
    _hasMeetingRoom = f['hasMeetingRoom'] ?? false;
    _hasInternet = f['hasInternet'] ?? false;
    _hasFence = f['hasFence'] ?? false;
    _hasShopfront = f['hasShopfront'] ?? false;
    _hasStorage = f['hasStorage'] ?? false;
    _hasRestroom = f['hasRestroom'] ?? false;
    _hasAirConditioning = f['hasAirConditioning'] ?? false;
    _hasFoodCourt = f['hasFoodCourt'] ?? false;
    _hasSecurity = f['hasSecurity'] ?? false;
    _hasElevators = f['hasElevators'] ?? false;
    _hasStage = f['hasStage'] ?? false;

    _fetchUserPlanAndCheckLock();
  }

  Future<void> _fetchUserPlanAndCheckLock() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    String plan = 'free';
    DateTime? expiryDate;

    if (uid != null) {
      try {
        var agentData = await ApiService.getAgent(uid);
        if (agentData == null) {
          agentData = await ApiService.getUserProfile(uid);
        }

        if (agentData != null) {
          plan = agentData['planTier'] ?? 'free';
          if (agentData['planExpiryDate'] != null) {
            expiryDate = DateTime.tryParse(agentData['planExpiryDate'].toString());
          }
        }
      } catch (e) {
        debugPrint("Error fetching plan: $e");
      }
    }

    bool shouldLock = false;
    // ✅ FIX: Replaced hardcoded strings with centralized parser
    if (_isEditMode && !PlanConfig.isPro(PlanConfig.parseTier(plan))) {
      final createdAt = widget.property!.createdAt.toDate();
      final difference = DateTime.now().difference(createdAt).inHours;
      if (difference > 24) shouldLock = true;
    }

    if (mounted) {
      setState(() {
        _userPlan = plan;
        _planExpiryDate = expiryDate;
        _isLoadingData = false;
        _isLocked = shouldLock;
      });

      if (shouldLock) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _showLockedMarketingDialog());
      }
    }
  }

  void _showLockedMarketingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          Navigator.of(ctx).pop();
          Navigator.of(context).pop();
        },
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10))
                ]),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: const Icon(Icons.timer_off_outlined,
                      color: Colors.red, size: 50),
                ),
                const SizedBox(height: 20),
                Text(
                  "EDITING EXPIRED",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Text(
                  "Free accounts can only edit listings for 24 hours after posting. Upgrade to Pro to edit anytime and remove all limits!",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, color: Colors.grey[600]),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pop(context);
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SubscriptionScreen()));
                    },
                    child: Text("UPGRADE NOW",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pop(context);
                  },
                  child: Text("Go Back",
                      style: GoogleFonts.plusJakartaSans(
                          color: Colors.grey, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _slugController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _keywordsController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _gpsController.dispose();
    _sizeController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _floorLevelController.dispose();
    _seatingCapacityController.dispose();
    _shopCountController.dispose();
    _floorCountController.dispose();
    _workspaceAreaController.dispose();
    _videoUrlController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLocked) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
            elevation: 0,
            backgroundColor: Colors.white,
            automaticallyImplyLeading: false),
        body: const Center(
            child: CircularProgressIndicator(color: Color(0xFF2563EB))),
      );
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: _isLoadingData
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF2563EB)))
            : Form(
                key: _formKey,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverAppBar(
                      expandedHeight: 120,
                      pinned: true,
                      backgroundColor: Colors.transparent,
                      flexibleSpace: ClipRRect(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: FlexibleSpaceBar(
                            titlePadding:
                                const EdgeInsets.only(left: 16, bottom: 16),
                            title: Text(
                              _isEditMode ? "Edit Property" : "Add Property",
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                color: Colors.black87,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                      iconTheme: const IconThemeData(color: Colors.black87),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.all(20),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _buildSectionLabel("Core Information"),
                          _buildBasicInfoSection(),
                          const SizedBox(height: 32),
                          _buildSectionLabel("Location Mapping"),
                          _buildLocationSection(),
                          const SizedBox(height: 32),
                          if (!_isForSale) ...[
                            _buildSectionLabel("Tenant Access"),
                            TenantAssignerWidget(
                              isPro: _isPro,
                              selectedTenantId: _assignedTenantId,
                              selectedTenantData: _assignedTenantData,
                              onTenantAssigned: (id, data) => setState(() {
                                _assignedTenantId = id;
                                _assignedTenantData = data;
                              }),
                            ),
                            const SizedBox(height: 32),
                          ],
                          _buildSectionLabel("Media & Tours"),
                          _buildMediaSection(),
                          const SizedBox(height: 32),
                          _buildSectionLabel("Specifications"),
                          _buildDynamicDetailsSection(),
                          const SizedBox(height: 32),
                          _buildSectionLabel("Features & Amenities"),
                          _buildDynamicFeaturesSection(),
                          const SizedBox(height: 32),
                          _buildSectionLabel("Advanced Settings"),
                          _buildSettingsSection(),
                          const SizedBox(height: 48),
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                shadowColor:
                                    const Color(0xFF2563EB).withOpacity(0.5),
                                elevation: 8,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: _isSaving ? null : _submitProperty,
                              child: _isSaving
                                  ? const SizedBox(
                                      height: 24,
                                      width: 24,
                                      child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5))
                                  : Text(
                                      _isEditMode
                                          ? "SAVE CHANGES"
                                          : "PUBLISH LISTING",
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          letterSpacing: 1.2),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 40),
                        ]),
                      ),
                    )
                  ],
                ),
              ),
      ),
    );
  }

  // ===========================================================================
  // UI SECTIONS (MODERNIZED)
  // ===========================================================================

  Widget _buildBasicInfoSection() {
    return _ModernCard(
      child: Column(
        children: [
          _ModernTextField(
              controller: _titleController,
              label: "Property Title",
              icon: Icons.title_rounded,
              validator: (v) => v!.isEmpty ? "Required" : null),
          const SizedBox(height: 16),
          _ModernTextField(
              controller: _slugController,
              label: "URL Slug",
              icon: Icons.link_rounded,
              onChanged: (_) => _slugManuallyEdited = true,
              validator: (v) => v!.isEmpty ? "Required" : null),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ModernDropdown(
                  value: _saleType,
                  label: "Type",
                  icon: Icons.sell_rounded,
                  items: const ['Rent', 'Sale'],
                  onChanged: (val) => setState(() {
                    _saleType = val!;
                    _isForSale = val == 'Sale';
                  }),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ModernTextField(
                    controller: _priceController,
                    label: "Price (\$)",
                    icon: Icons.attach_money_rounded,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.isEmpty) return "Required";
                      if (num.tryParse(v.trim()) == null)
                        return "Invalid number";
                      return null;
                    }),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ModernDropdown(
            value: _selectedType,
            label: "Category",
            icon: Icons.home_work_rounded,
            items: _propertyTypes,
            onChanged: (val) => setState(() => _selectedType = val!),
          ),
          const SizedBox(height: 16),
          _ModernTextField(
            controller: _descriptionController,
            label: "Description",
            icon: Icons.notes_rounded,
            maxLines: 4,
            maxLength: _isPro ? 5000 : 100,
            helperText: _isPro
                ? "Unlimited character limit."
                : "Free Plan: Max 100 characters.",
            validator: (v) {
              if (v == null || v.isEmpty) return "Required";
              if (!_isPro && v.length > 100) return "Upgrade to write more.";
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSection() {
    return _ModernCard(
      child: Column(
        children: [
          GestureDetector(
            onTap: () async {
              final result = await LocationSelectorSheet.show(context);
              if (result != null) {
                setState(() {
                  _cityController.text = result.city ?? '';
                  _areaController.text = result.district ?? '';
                });
              }
            },
            child: AbsorbPointer(
              child: _ModernTextField(
                  controller: _cityController,
                  label: "Tap to Select City",
                  icon: Icons.location_city_rounded),
            ),
          ),
          const SizedBox(height: 16),
          _ModernTextField(
              controller: _areaController,
              label: "Specific Address / Street",
              icon: Icons.map_rounded),
          const SizedBox(height: 16),
          if (!_isPro)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withOpacity(0.3))),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Colors.orange, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(
                          "Exact maps hidden from public on Free Plan. Upgrade to show coordinates.",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Colors.orange[800],
                              fontWeight: FontWeight.w600))),
                ],
              ),
            ),
          TextFormField(
            controller: _gpsController,
            readOnly: true,
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: "GPS Coordinates",
              prefixIcon:
                  const Icon(Icons.pin_drop_rounded, color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFFF1F5F9),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
              suffixIcon: IconButton(
                  icon: const Icon(Icons.map_rounded, color: Color(0xFF2563EB)),
                  onPressed: _pickLocation),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaSection() {
    final limits = PlanConfig.getLimits(PlanConfig.parseTier(_userPlan));
    bool canAddMoreImages = _isPro ||
        (_existingImages.length + _newImages.length) <
            limits.maxImagesPerListing;

    return _ModernCard(
      child: Column(
        children: [
          if (_existingImages.isNotEmpty || _newImages.isNotEmpty)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10),
              itemCount: _existingImages.length + _newImages.length,
              itemBuilder: (ctx, index) {
                if (index < _existingImages.length) {
                  final url = _existingImages[index];
                  return _buildImageTile(
                      child: CachedNetworkImage(
                          imageUrl: url,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity),
                      onDelete: () => setState(() {
                            _imagesToDelete.add(url);
                            _existingImages.removeAt(index);
                          }));
                } else {
                  final fileIndex = index - _existingImages.length;
                  final file = _newImages[fileIndex];
                  return _buildImageTile(
                      child: Image.file(File(file.path),
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity),
                      onDelete: () =>
                          setState(() => _newImages.removeAt(fileIndex)));
                }
              },
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: canAddMoreImages
                  ? _pickImages
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SubscriptionScreen())),
              icon: Icon(
                  canAddMoreImages
                      ? Icons.add_photo_alternate_rounded
                      : Icons.lock_rounded,
                  color:
                      canAddMoreImages ? const Color(0xFF2563EB) : Colors.grey),
              label: Text(
                  canAddMoreImages
                      ? "Add Photos"
                      : "Limit Reached. Upgrade Pro",
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                      color: canAddMoreImages
                          ? const Color(0xFF2563EB)
                          : Colors.grey)),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                side: BorderSide(
                    color: canAddMoreImages
                        ? const Color(0xFF2563EB).withOpacity(0.3)
                        : Colors.grey[300]!),
              ),
            ),
          ),
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Divider(height: 1)),
          if (_isPro)
            _ModernTextField(
                controller: _videoUrlController,
                label: "Video Tour URL (Optional)",
                icon: Icons.video_library_rounded)
          else
            PremiumLockWidget(
              isLocked: true,
              lockLabel: "Upgrade to embed YouTube/TikTok tours.",
              child: _ModernTextField(
                  controller: TextEditingController(),
                  label: "Video URL (Locked)",
                  icon: Icons.lock_rounded,
                  enabled: false),
            )
        ],
      ),
    );
  }

  Widget _buildImageTile(
      {required Widget child, required VoidCallback onDelete}) {
    return Stack(
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
        Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: onDelete,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded,
                    size: 14, color: Colors.white),
              ),
            )),
      ],
    );
  }

  Widget _buildDynamicDetailsSection() {
    return _ModernCard(
      child: Column(
        children: [
          _ModernTextField(
              controller: _sizeController,
              label: _isLand ? "Land Size (m²)" : "Size (m² / sq ft)",
              icon: Icons.square_foot_rounded,
              keyboardType: TextInputType.number),
          const SizedBox(height: 16),
          if (_isResidential || _isStudio) ...[
            Row(
              children: [
                Expanded(
                    child: _ModernTextField(
                        controller: _bedroomsController,
                        label: _isStudio ? "Beds (0-1)" : "Bedrooms",
                        icon: Icons.bed_rounded,
                        keyboardType: TextInputType.number)),
                const SizedBox(width: 16),
                Expanded(
                    child: _ModernTextField(
                        controller: _bathroomsController,
                        label: "Bathrooms",
                        icon: Icons.bathtub_rounded,
                        keyboardType: TextInputType.number)),
              ],
            ),
            const SizedBox(height: 16),
            _ModernTextField(
                controller: _floorLevelController,
                label: "Floor Level",
                icon: Icons.layers_rounded,
                keyboardType: TextInputType.number),
          ],
          if (_isCommercial) ...[
            _ModernTextField(
                controller: _workspaceAreaController,
                label: "Workspace Area (m²)",
                icon: Icons.work_rounded,
                keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                    child: _ModernTextField(
                        controller: _floorCountController,
                        label: "Total Floors",
                        icon: Icons.apartment_rounded,
                        keyboardType: TextInputType.number)),
                const SizedBox(width: 16),
                Expanded(
                    child: _ModernTextField(
                        controller: _shopCountController,
                        label: "Shop Count",
                        icon: Icons.store_rounded,
                        keyboardType: TextInputType.number)),
              ],
            ),
            const SizedBox(height: 16),
            _ModernDropdown(
                value: _roadAccess,
                label: "Road Access",
                icon: Icons.add_road_rounded,
                items: const ['Paved', 'Gravel', 'Dirt'],
                onChanged: (val) => setState(() => _roadAccess = val!)),
          ],
          if (_isLand)
            _ModernDropdown(
                value: _roadAccess,
                label: "Road Access",
                icon: Icons.add_road_rounded,
                items: const ['Paved', 'Gravel', 'Dirt'],
                onChanged: (val) => setState(() => _roadAccess = val!)),
          if (_isHall)
            _ModernTextField(
                controller: _seatingCapacityController,
                label: "Seating Capacity",
                icon: Icons.event_seat_rounded,
                keyboardType: TextInputType.number),
        ],
      ),
    );
  }

  Widget _buildDynamicFeaturesSection() {
    final limits = PlanConfig.getLimits(PlanConfig.parseTier(_userPlan));

    Widget content = Wrap(
      spacing: 10,
      runSpacing: 12,
      children: [
        if (_isResidential) ...[
          _buildChip("Furnished", _isFurnished, (v) => _isFurnished = v),
          _buildChip("Balcony", _hasBalcony, (v) => _hasBalcony = v),
          _buildChip("Garden", _hasGarden, (v) => _hasGarden = v),
          _buildChip("Pool", _hasPool, (v) => _hasPool = v),
          _buildChip("Single Floor", _isSingleFloor, (v) => _isSingleFloor = v),
          _buildChip("Porch", _hasPorch, (v) => _hasPorch = v),
          _buildChip(
              "Kitchenette", _hasKitchenette, (v) => _hasKitchenette = v),
          _buildChip("Gate", _hasGate, (v) => _hasGate = v),
          _buildChip("Water", _waterAvailable, (v) => _waterAvailable = v),
          _buildChip("Parking", _hasParking, (v) => _hasParking = v),
        ],
        if (_isStudio) ...[
          _buildChip("Furnished", _isFurnished, (v) => _isFurnished = v),
          _buildChip("Kitchen", _kitchenIncluded, (v) => _kitchenIncluded = v),
          _buildChip("Open Plan", _openPlan, (v) => _openPlan = v),
          _buildChip("Balcony", _hasBalcony, (v) => _hasBalcony = v),
          _buildChip("AC", _hasAirConditioning, (v) => _hasAirConditioning = v),
          _buildChip("WiFi", _hasInternet, (v) => _hasInternet = v),
          _buildChip("Water", _waterAvailable, (v) => _waterAvailable = v),
          _buildChip("Security", _hasGate, (v) => _hasGate = v),
          _buildChip("Elevator", _hasElevators, (v) => _hasElevators = v),
          _buildChip("Laundry", _hasLaundry, (v) => _hasLaundry = v),
          _buildChip("Parking", _hasParking, (v) => _hasParking = v),
        ],
        if (_isCommercial) ...[
          _buildChip(
              "Meeting Room", _hasMeetingRoom, (v) => _hasMeetingRoom = v),
          _buildChip("Internet", _hasInternet, (v) => _hasInternet = v),
          _buildChip("Parking", _hasParking, (v) => _hasParking = v),
          _buildChip("Fence", _hasFence, (v) => _hasFence = v),
          _buildChip("Shopfront", _hasShopfront, (v) => _hasShopfront = v),
          _buildChip("Storage", _hasStorage, (v) => _hasStorage = v),
          _buildChip("Restroom", _hasRestroom, (v) => _hasRestroom = v),
          _buildChip("AC", _hasAirConditioning, (v) => _hasAirConditioning = v),
          _buildChip("Food Court", _hasFoodCourt, (v) => _hasFoodCourt = v),
          _buildChip("Security", _hasSecurity, (v) => _hasSecurity = v),
          _buildChip("Elevators", _hasElevators, (v) => _hasElevators = v),
        ],
        if (_isLand) ...[
          _buildChip("Fence", _hasFence, (v) => _hasFence = v),
          _buildChip("Water", _waterAvailable, (v) => _waterAvailable = v),
        ],
        if (_isHall) ...[
          _buildChip("Stage", _hasStage, (v) => _hasStage = v),
          _buildChip("AC", _hasAirConditioning, (v) => _hasAirConditioning = v),
          _buildChip("Parking", _hasParking, (v) => _hasParking = v),
          _buildChip("Restroom", _hasRestroom, (v) => _hasRestroom = v),
        ]
      ],
    );

    return _ModernCard(
      child: PremiumLockWidget(
        isLocked: !limits.canUsePremiumAmenities,
        lockLabel: "Upgrade to add premium amenities.",
        child: SizedBox(width: double.infinity, child: content),
      ),
    );
  }

  Widget _buildChip(String label, bool isSelected, Function(bool) onSelected) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) => setState(() => onSelected(val)),
      selectedColor: const Color(0xFF2563EB).withOpacity(0.15),
      checkmarkColor: const Color(0xFF2563EB),
      backgroundColor: Colors.grey[100],
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
              color:
                  isSelected ? const Color(0xFF2563EB) : Colors.transparent)),
      labelStyle: GoogleFonts.plusJakartaSans(
          color: isSelected ? const Color(0xFF2563EB) : Colors.grey[700],
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          fontSize: 13),
    );
  }

  Widget _buildSettingsSection() {
    return _ModernCard(
      child: Column(
        children: [
          if (_isPro)
            _ModernTextField(
                controller: _keywordsController,
                label: "SEO Keywords (comma separated)",
                icon: Icons.tag_rounded)
          else
            _ModernTextField(
                controller: TextEditingController(),
                label: "SEO Keywords (Locked)",
                icon: Icons.lock_rounded,
                enabled: false),
          const SizedBox(height: 16),
          if (_isPro) ...[
            _ModernSwitchTile("Enable Discount", Icons.local_offer_rounded,
                _hasDiscount, (v) => setState(() => _hasDiscount = v)),
            if (_hasDiscount)
              Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _ModernTextField(
                      controller: _discountPriceController,
                      label: "Discount Price",
                      keyboardType: TextInputType.number,
                      icon: Icons.price_change_rounded,
                      validator: (v) {
                        if (v != null &&
                            v.isNotEmpty &&
                            num.tryParse(v.trim()) == null) {
                          return "Invalid number";
                        }
                        return null;
                      })),
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
            _ModernSwitchTile("Feature on Homepage", Icons.star_rounded,
                _isFeatured, (v) => setState(() => _isFeatured = v)),
            _ModernSwitchTile("Archive Listing", Icons.archive_rounded,
                _isArchived, (v) => setState(() => _isArchived = v)),
          ] else ...[
            _ModernSwitchTile(
                "Enable Discount (Pro)", Icons.lock_rounded, false, null),
            _ModernSwitchTile(
                "Feature on Homepage (Pro)", Icons.lock_rounded, false, null),
            _ModernSwitchTile(
                "Archive Listing (Pro)", Icons.lock_rounded, false, null),
          ]
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Colors.grey[600],
            letterSpacing: 1.2),
      ),
    );
  }

  // ===========================================================================
  // DATA OPERATIONS
  // ===========================================================================

  Future<void> _pickImages() async {
    final limits = PlanConfig.getLimits(PlanConfig.parseTier(_userPlan));
    int remainingSlots = limits.maxImagesPerListing -
        (_existingImages.length + _newImages.length);

    if (remainingSlots <= 0) return;

    final List<XFile> picked =
        await _picker.pickMultiImage(imageQuality: 70, limit: remainingSlots);
    if (picked.isNotEmpty) {
      setState(() {
        _newImages.addAll(picked.length <= remainingSlots
            ? picked
            : picked.take(remainingSlots));
      });
    }
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const MapPickerScreen()));
    if (result != null && result is LatLng) {
      setState(() {
        _selectedLocation = result;
        _gpsController.text = "${result.latitude}, ${result.longitude}";
      });
    }
  }

  Future<bool> _checkListingLimit() async {
    if (_isEditMode) return true; // Limit only applies to creation

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;

    final limits = PlanConfig.getLimits(PlanConfig.parseTier(_userPlan));
    try {
      final properties = await ApiService.getProperties(agentId: uid, limit: 1000);
      final activeListingsCount = properties.where((p) => !p.isArchived).length;
      if (activeListingsCount >= limits.maxActiveListings) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Listing limit reached. Upgrade to add more.'),
              backgroundColor: Colors.red));
        return false;
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> _submitProperty() async {
    if (!_formKey.currentState!.validate()) return;
    if (_existingImages.isEmpty && _newImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please add at least one image.")));
      return;
    }

    // --- FIX 1: LOCAL COOLDOWN CHECK (ANTI-SPAM) ---
    final prefs = await SharedPreferences.getInstance();
    final lastPostTime = prefs.getInt('last_post_time') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;

    if (!_isEditMode && (now - lastPostTime < 300000)) {
      // 300,000 ms = 5 minutes
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "Anti-Spam: Please wait 5 minutes before posting another property."),
          backgroundColor: Colors.orange));
      return;
    }

    // --- FIX 2: BACKEND IMAGE LIMIT FAILSAFE ---
    final limits = PlanConfig.getLimits(PlanConfig.parseTier(_userPlan));
    if ((_existingImages.length + _newImages.length) >
        limits.maxImagesPerListing) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              "Image limit exceeded. Max allowed is ${limits.maxImagesPerListing}."),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isSaving = true);
    if (!await _checkListingLimit()) {
      setState(() => _isSaving = false);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not authenticated");

      // 1. Image Upload / Cleanup Processing
      List<String> finalImageUrls = List.from(_existingImages);
      for (var xfile in _newImages) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_images')
            .child(
                'img_${DateTime.now().millisecondsSinceEpoch}_${xfile.name}');

        // ✅ FIX: Web-Safe upload implementation
        if (kIsWeb) {
          await ref.putData(await xfile.readAsBytes());
        } else {
          await ref.putFile(File(xfile.path));
        }
        finalImageUrls.add(await ref.getDownloadURL());
      }
      for (String url in _imagesToDelete) {
        try {
          await FirebaseStorage.instance.refFromURL(url).delete();
        } catch (_) {}
      }

      String? videoUrl = _videoUrlController.text.trim();
      if (videoUrl.isEmpty || !_isPro) videoUrl = null;

      final keywords = _keywordsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .toList();

      final Map<String, dynamic> featuresMap = {
        'size': num.tryParse(_sizeController.text) ?? 0,
        'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
        'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
        'floorLevel': int.tryParse(_floorLevelController.text) ?? 0,
        'isFurnished': _isPro ? _isFurnished : false,
        'hasBalcony': _isPro ? _hasBalcony : false,
        'hasGarden': _isPro ? _hasGarden : false,
        'hasPool': _isPro ? _hasPool : false,
        'isSingleFloor': _isPro ? _isSingleFloor : false,
        'hasPorch': _isPro ? _hasPorch : false,
        'hasKitchenette': _isPro ? _hasKitchenette : false,
        'hasGate': _isPro ? _hasGate : false,
        'waterAvailable': _isPro ? _waterAvailable : false,
        'hasParking': _isPro ? _hasParking : false,
        'kitchenIncluded': _isPro ? _kitchenIncluded : false,
        'openPlan': _isPro ? _openPlan : false,
        'hasLaundry': _isPro ? _hasLaundry : false,
        'workspaceArea': num.tryParse(_workspaceAreaController.text) ?? 0,
        'floorCount': int.tryParse(_floorCountController.text) ?? 0,
        'shopCount': int.tryParse(_shopCountController.text) ?? 0,
        'roadAccess': _roadAccess,
        'hasMeetingRoom': _isPro ? _hasMeetingRoom : false,
        'hasInternet': _isPro ? _hasInternet : false,
        'hasFence': _isPro ? _hasFence : false,
        'hasShopfront': _isPro ? _hasShopfront : false,
        'hasStorage': _isPro ? _hasStorage : false,
        'hasRestroom': _isPro ? _hasRestroom : false,
        'hasAirConditioning': _isPro ? _hasAirConditioning : false,
        'hasFoodCourt': _isPro ? _hasFoodCourt : false,
        'hasSecurity': _isPro ? _hasSecurity : false,
        'hasElevators': _isPro ? _hasElevators : false,
        'seatingCapacity': int.tryParse(_seatingCapacityController.text) ?? 0,
        'hasStage': _isPro ? _hasStage : false,
      };

      final propertyData = {
        'title': _titleController.text.trim(),
        'slug': _slugController.text.trim().toLowerCase(),
        'type': _selectedType,
        'status': 'available',
        'isForSale': _isForSale,
        'description': _descriptionController.text.trim(),
        'price': num.tryParse(_priceController.text) ?? 0,
        'agentVerified': _isPro,
        'images': finalImageUrls,
        'videoUrl': videoUrl,
        'hasVideo': videoUrl != null && videoUrl.isNotEmpty,
        'searchKeywords': _isPro ? keywords : [],
        'isArchived': _isPro ? _isArchived : false,
        'featured': _isPro ? _isFeatured : false,
        'hasDiscount': _isPro ? _hasDiscount : false,
        'discountPrice': (_isPro && _hasDiscount)
            ? (num.tryParse(_discountPriceController.text) ?? 0)
            : 0,
        'planTier': _userPlan,
        'planExpiryDate': _planExpiryDate,
        'tenantId': (!_isForSale) ? _assignedTenantId : null,
        'tenantName': (!_isForSale && _assignedTenantData != null)
            ? _assignedTenantData!['name']
            : null,
        'tenantPhone': (!_isForSale && _assignedTenantData != null)
            ? _assignedTenantData!['phone']
            : null,
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'gpsCoordinates': _gpsController.text.trim(),
          'lat': _selectedLocation?.latitude ??
              (widget.property != null
                  ? widget.property!.location['lat']
                  : null),
          'lng': _selectedLocation?.longitude ??
              (widget.property != null
                  ? widget.property!.location['lng']
                  : null),
        },
        'features': featuresMap,
        'updatedAt': DateTime.now().toIso8601String(),
      };

      // --- FIX 3: ORPHANED STORAGE DATA LEAK (ROLLBACK MECHANISM) ---
      try {
        if (_isEditMode) {
          final success = await ApiService.updatePropertyFields(widget.property!.id, propertyData);
          if (!success) throw Exception("API Update Failed");
        } else {
          propertyData['createdAt'] = DateTime.now().toIso8601String();
          propertyData['agentId'] = user.uid;
          propertyData['agentName'] =
              (user.displayName?.trim().isNotEmpty == true)
                  ? user.displayName
                  : (user.email?.split('@').first ?? 'Agent');
          
          // 👈 FIXED: Pass 'true' to force a fresh token and prevent the "Unauthorized" backend error
          final idToken = await user.getIdToken(true);
          final response = await http.post(
            Uri.parse('${ApiService.baseUrl}/properties'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode(propertyData),
          );
          if (response.statusCode != 200 && response.statusCode != 201) {
            // Unmasks the real Supabase/PostgreSQL error sent from your Next.js API
            throw Exception("API Error: ${response.body}");
          }
        }
      } catch (firestoreError) {
        // If Database fails, loop through and delete the newly uploaded ghost images
        for (String url in finalImageUrls) {
          if (!_existingImages.contains(url)) {
            try {
              await FirebaseStorage.instance.refFromURL(url).delete();
            } catch (_) {}
          }
        }
        throw firestoreError; // Throw back to the main catch block below to show UI error
      }

      // --- SAVE COOLDOWN ON SUCCESS ---
      if (!_isEditMode) {
        await prefs.setInt(
            'last_post_time', DateTime.now().millisecondsSinceEpoch);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_isEditMode
              ? "Property Updated!"
              : "Property Posted Successfully!"),
          backgroundColor: Colors.green));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      setState(() => _isSaving = false);
    }
  }
}

// ===========================================================================
// REUSABLE MODERN DESIGN COMPONENTS
// ===========================================================================

class _ModernCard extends StatelessWidget {
  final Widget child;
  const _ModernCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 20,
              offset: const Offset(0, 8))
        ],
        border: Border.all(color: Colors.grey.withOpacity(0.05)),
      ),
      child: child,
    );
  }
}

class _ModernTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final int? maxLines;
  final int? maxLength;
  final String? helperText;
  final bool enabled;
  final void Function(String)? onChanged;
  final String? Function(String?)? validator;

  const _ModernTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.helperText,
    this.enabled = true,
    this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      validator: validator,
      style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600,
          color: enabled ? Colors.black87 : Colors.grey[500]),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.plusJakartaSans(color: Colors.grey[600]),
        helperText: helperText,
        prefixIcon: Icon(icon,
            size: 22, color: enabled ? Colors.grey[500] : Colors.grey[400]),
        filled: true,
        fillColor: enabled ? const Color(0xFFF1F5F9) : Colors.grey[100],
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}

class _ModernDropdown extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final List<String> items;
  final void Function(String?) onChanged;

  const _ModernDropdown(
      {required this.value,
      required this.label,
      required this.icon,
      required this.items,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: items.contains(value) ? value : items.first,
      dropdownColor: Colors.white,
      style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w600, color: Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.plusJakartaSans(color: Colors.grey[600]),
        prefixIcon: Icon(icon, size: 22, color: Colors.grey[500]),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
      items:
          items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
    );
  }
}

class _ModernSwitchTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool value;
  final void Function(bool)? onChanged;

  const _ModernSwitchTile(this.title, this.icon, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: onChanged != null
                ? const Color(0xFF2563EB).withOpacity(0.1)
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon,
            size: 20,
            color: onChanged != null ? const Color(0xFF2563EB) : Colors.grey),
      ),
      title: Text(title,
          style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w600,
              color: onChanged != null ? Colors.black87 : Colors.grey)),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: const Color(0xFF2563EB),
        inactiveTrackColor: Colors.grey[200],
      ),
    );
  }
}

// lib/src/features/restaurants/screens/add_edit_menu_item_page.dart

import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';

// Adjust these imports to match your project paths
import 'package:guriup/src/core/services/hotel_api_service.dart';

// ==========================================
// MODELS FOR ADDONS & CHOICES
// ==========================================
class MenuAddon {
  String id;
  String name;
  double price;

  MenuAddon({required this.id, required this.name, required this.price});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'price': price};
  factory MenuAddon.fromMap(Map<String, dynamic> map) => MenuAddon(
    id: map['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
    name: map['name'] ?? '',
    price: (map['price'] as num?)?.toDouble() ?? 0.0,
  );
}

class MenuChoiceGroup {
  String id;
  String groupName;
  List<String> options;

  MenuChoiceGroup({required this.id, required this.groupName, required this.options});

  Map<String, dynamic> toMap() => {'id': id, 'groupName': groupName, 'options': options};
  factory MenuChoiceGroup.fromMap(Map<String, dynamic> map) => MenuChoiceGroup(
    id: map['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
    groupName: map['groupName'] ?? '',
    options: List<String>.from(map['options'] ?? ['']),
  );
}

// ==========================================
// MAIN ADD / EDIT MENU ITEM PAGE
// ==========================================
class AddEditMenuItemPage extends StatefulWidget {
  final String hotelId;
  final String? restaurantId;
  final String? itemId;
  final Map<String, dynamic>? existingData;

  const AddEditMenuItemPage({
    super.key,
    required this.hotelId,
    this.restaurantId,
    this.itemId,
    this.existingData,
  });

  bool get isEditMode => itemId != null;

  @override
  State<AddEditMenuItemPage> createState() => _AddEditMenuItemPageState();
}

class _AddEditMenuItemPageState extends State<AddEditMenuItemPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isInitLoading = true;
  bool _showPreviewOnMobile = false;

  // Theme Colors
  final Color primaryBlue = const Color(0xFF0065EB);
  final Color primaryBlueLight = const Color(0xFFE8F1FE);
  final Color bgLight = const Color(0xFFF4F7FB);
  final Color cardBorder = const Color(0xFFE2E8F0);
  final Color textDark = const Color(0xFF0F172A);
  final Color textMuted = const Color(0xFF64748B);

  // Available Restaurants Dropdown
  List<Map<String, dynamic>> _restaurants = [];
  String? _selectedRestaurantId;

  // ==========================================
  // 1. MENU ASSIGNMENT
  // ==========================================
  final List<String> _menuSections = [
    'Breakfast', 'Lunch', 'Dinner', 'Drinks', 'Desserts', 
    'Kids Menu', 'Room Service', 'Specials', 'Main Menu'
  ];
  final List<String> _categories = [
    'Starters', 'Main Course', 'Seafood', 'Meat', 'Chicken', 
    'Pasta', 'Rice', 'Pizza', 'Burgers', 'Salad', 'Dessert', 
    'Drinks', 'Coffee', 'Other'
  ];

  String _menuSection = 'Main Menu';
  String _category = 'Main Course';

  // ==========================================
  // 2. ITEM INFORMATION
  // ==========================================
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _comparePriceCtrl = TextEditingController();
  String _currency = 'USD';

  // ==========================================
  // 3. PREPARATION
  // ==========================================
  final _prepTimeCtrl = TextEditingController(text: '20');
  final List<String> _schedules = ['All day', 'Breakfast', 'Lunch', 'Dinner', 'Custom hours'];
  String _availabilitySchedule = 'All day';
  bool _isAvailable = true;

  // ==========================================
  // 4. ORDERING OPTIONS
  // ==========================================
  final List<String> _orderingOptionsList = ['Dine-in', 'Room Service', 'Takeaway', 'Public Orders'];
  List<String> _availableFor = ['Dine-in', 'Room Service', 'Takeaway', 'Public Orders'];
  bool _roomServiceSamePrice = true;
  final _rsPriceCtrl = TextEditingController();
  final _minOrderCtrl = TextEditingController();

  // ==========================================
  // 5. FOOD INFORMATION
  // ==========================================
  final List<String> _dietaryOptionsList = ['Vegetarian', 'Vegan', 'Halal', 'Gluten-free', 'Dairy-free', 'Nut-free'];
  final List<String> _allergensList = ['Milk', 'Eggs', 'Fish', 'Shellfish', 'Peanuts', 'Tree nuts', 'Wheat / Gluten', 'Soy', 'Other'];
  final List<String> _spiceLevels = ['Not spicy', 'Mild', 'Medium', 'Hot', 'Very hot'];
  final List<String> _portions = ['Small', 'Regular', 'Large', 'Family'];

  List<String> _dietaryInfo = [];
  List<String> _allergens = [];
  String _spiceLevel = 'Not spicy';
  String _portion = 'Regular';

  // ==========================================
  // 6. CUSTOMIZATION (ADD-ONS & CHOICES)
  // ==========================================
  bool _allowCustomization = false;
  List<MenuAddon> _addons = [];
  List<MenuChoiceGroup> _requiredChoices = [];

  // ==========================================
  // 7. KITCHEN INFORMATION
  // ==========================================
  final List<String> _kitchenCategories = ['Main Kitchen', 'Bar', 'Bakery', 'Grill', 'Dessert Station'];
  String _kitchenCategory = 'Main Kitchen';
  final _prepNotesCtrl = TextEditingController();

  // ==========================================
  // 8. ITEM PHOTO
  // ==========================================
  final ImagePicker _picker = ImagePicker();
  String _mainImageUrl = '';
  List<String> _additionalPhotos = [];

  // ==========================================
  // 9. VISIBILITY
  // ==========================================
  String _status = 'Available';
  bool _isFeatured = false;

  @override
  void initState() {
    super.initState();
    _fetchInitialData();
  }

  Future<void> _fetchInitialData() async {
    try {
      final res = await HotelApiService().getRestaurants(widget.hotelId);
      if (res.isSuccess && res.data != null && mounted) {
        setState(() {
          _restaurants = res.data!;
          if (_restaurants.isNotEmpty) {
            _selectedRestaurantId = widget.restaurantId ?? (_restaurants[0]['_id'] ?? _restaurants[0]['id']);
          }
        });
      }

      if (widget.existingData != null) {
        _populateFields(widget.existingData!);
      } else if (widget.itemId != null && _selectedRestaurantId != null) {
        final itemsRes = await HotelApiService().getMenuItems(
          hotelId: widget.hotelId,
          restaurantId: _selectedRestaurantId!,
        );
        if (itemsRes.isSuccess && itemsRes.data != null && mounted) {
          final found = itemsRes.data!.firstWhere(
            (i) => (i['_id'] ?? i['id']) == widget.itemId,
            orElse: () => <String, dynamic>{},
          );
          if (found.isNotEmpty) _populateFields(found);
        }
      }
    } catch (e) {
      debugPrint("Error initializing menu form: $e");
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  void _populateFields(Map<String, dynamic> data) {
    _selectedRestaurantId = data['restaurantId'] ?? _selectedRestaurantId;
    _menuSection = data['menuSection'] ?? 'Main Menu';
    _category = data['category'] ?? 'Main Course';

    _nameCtrl.text = data['name'] ?? '';
    _descCtrl.text = data['description'] ?? '';
    _priceCtrl.text = data['price']?.toString() ?? '';
    _comparePriceCtrl.text = data['comparePrice']?.toString() ?? '';
    _currency = data['currency'] ?? 'USD';

    _prepTimeCtrl.text = data['prepTimeMinutes']?.toString() ?? '20';
    _availabilitySchedule = data['availabilitySchedule'] ?? 'All day';
    _isAvailable = data['isAvailable'] ?? true;

    _availableFor = List<String>.from(data['availableFor'] ?? _availableFor);
    _roomServiceSamePrice = data['roomServiceSamePrice'] ?? true;
    _rsPriceCtrl.text = data['roomServicePrice']?.toString() ?? '';
    _minOrderCtrl.text = data['minimumOrder']?.toString() ?? '';

    _dietaryInfo = List<String>.from(data['dietaryInfo'] ?? []);
    _allergens = List<String>.from(data['allergens'] ?? []);
    _spiceLevel = data['spiceLevel'] ?? 'Not spicy';
    _portion = data['portion'] ?? 'Regular';

    _allowCustomization = data['allowCustomization'] ?? false;
    if (data['addons'] != null) {
      _addons = (data['addons'] as List).map((a) => MenuAddon.fromMap(a)).toList();
    }
    if (data['requiredChoices'] != null) {
      _requiredChoices = (data['requiredChoices'] as List).map((c) => MenuChoiceGroup.fromMap(c)).toList();
    }

    _kitchenCategory = data['kitchenCategory'] ?? 'Main Kitchen';
    _prepNotesCtrl.text = data['prepNotes'] ?? '';

    _mainImageUrl = data['imageUrl'] ?? '';
    if (data['additionalPhotos'] != null) {
      _additionalPhotos = List<String>.from(data['additionalPhotos']);
    }

    _status = data['status'] ?? 'Available';
    _isFeatured = data['isFeatured'] ?? false;
  }

  // ==========================================
  // SAVE / SUBMIT
  // ==========================================
  Future<void> _saveMenuItem({bool asDraft = false}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRestaurantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a valid restaurant."), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final payload = {
        'restaurantId': _selectedRestaurantId,
        'hotelId': widget.hotelId,
        'menuSection': _menuSection,
        'category': _category,
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price': double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
        'comparePrice': double.tryParse(_comparePriceCtrl.text.trim()) ?? '',
        'currency': _currency,
        'prepTimeMinutes': int.tryParse(_prepTimeCtrl.text.trim()) ?? 20,
        'availabilitySchedule': _availabilitySchedule,
        'isAvailable': asDraft ? false : _isAvailable,
        'availableFor': _availableFor,
        'roomServiceSamePrice': _roomServiceSamePrice,
        'roomServicePrice': double.tryParse(_rsPriceCtrl.text.trim()) ?? '',
        'minimumOrder': int.tryParse(_minOrderCtrl.text.trim()) ?? '',
        'dietaryInfo': _dietaryInfo,
        'allergens': _allergens,
        'spiceLevel': _spiceLevel,
        'portion': _portion,
        'allowCustomization': _allowCustomization,
        'addons': _addons.map((a) => a.toMap()).toList(),
        'requiredChoices': _requiredChoices.map((c) => c.toMap()).toList(),
        'kitchenCategory': _kitchenCategory,
        'prepNotes': _prepNotesCtrl.text.trim(),
        'imageUrl': _mainImageUrl,
        'additionalPhotos': _additionalPhotos,
        'status': asDraft ? 'Hidden' : _status,
        'isFeatured': _isFeatured,
      };

      ApiResponse res;
      if (widget.isEditMode) {
        res = await HotelApiService().updateMenuItem(
          itemId: widget.itemId!,
          hotelId: widget.hotelId,
          restaurantId: _selectedRestaurantId!,
          updatePayload: payload,
        );
      } else {
        res = await HotelApiService().createMenuItem(
          hotelId: widget.hotelId,
          restaurantId: _selectedRestaurantId!,
          menuItemPayload: payload,
        );
      }

      if (res.isSuccess && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(asDraft ? "Draft saved successfully!" : "Menu item saved successfully!"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        throw Exception(res.message);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // UI BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    if (_isInitLoading) {
      return Scaffold(
        backgroundColor: bgLight,
        body: Center(child: CircularProgressIndicator(color: primaryBlue)),
      );
    }

    return Scaffold(
      backgroundColor: bgLight,
      appBar: _buildHeader(context),
      floatingActionButton: _buildStackedFAB(),
      body: LayoutBuilder(builder: (context, constraints) {
        bool isWide = constraints.maxWidth > 1000;

        return Form(
          key: _formKey,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Main Form
              if (isWide || !_showPreviewOnMobile)
                Expanded(
                  flex: 6,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 20, vertical: 32),
                    child: Column(
                      children: [
                        _buildSection1MenuAssignment(),
                        const SizedBox(height: 24),
                        _buildSection2ItemInfo(),
                        const SizedBox(height: 24),
                        _buildSection3Preparation(),
                        const SizedBox(height: 24),
                        _buildSection4OrderingOptions(),
                        const SizedBox(height: 24),
                        _buildSection5FoodInfo(),
                        const SizedBox(height: 24),
                        _buildSection6Customization(),
                        const SizedBox(height: 24),
                        _buildSection7KitchenInfo(),
                        const SizedBox(height: 24),
                        _buildSection8Photos(),
                        const SizedBox(height: 24),
                        _buildSection9Visibility(),
                        const SizedBox(height: 120), // Bottom padding for stacked FAB
                      ],
                    ),
                  ),
                ),

              // Right-side Customer Preview
              if (isWide || _showPreviewOnMobile)
                Expanded(
                  flex: 4,
                  child: Container(
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: bgLight,
                      border: Border(left: BorderSide(color: cardBorder, width: 1)),
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 20, vertical: 32),
                      child: Column(
                        children: [
                          _buildLivePreviewCard(),
                          const SizedBox(height: 24),
                          Text(
                            "This interactive card shows exactly what customers will see on GuriUp when ordering.",
                            style: GoogleFonts.poppins(fontSize: 12, color: textMuted, height: 1.5),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 120),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  // ==========================================
  // APPBAR & SEGMENT TOGGLES
  // ==========================================
  PreferredSizeWidget _buildHeader(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isWide = screenWidth > 1000;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 80,
      iconTheme: IconThemeData(color: textDark),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: primaryBlueLight, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.fastfood_rounded, color: primaryBlue, size: 24),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.isEditMode ? "Update Menu Item" : "New Menu Item",
                style: GoogleFonts.poppins(color: textDark, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5),
              ),
              if (isWide)
                Text(
                  "Configure dishes, pricing, add-ons, kitchen station, and public display.",
                  style: GoogleFonts.poppins(color: textMuted, fontSize: 13, fontWeight: FontWeight.w500),
                ),
            ],
          ),
        ],
      ),
      bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Container(color: cardBorder, height: 1)),
      actions: [
        if (!isWide)
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(8), border: Border.all(color: cardBorder)),
            child: Row(
              children: [
                InkWell(
                  onTap: () => setState(() => _showPreviewOnMobile = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: !_showPreviewOnMobile ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: !_showPreviewOnMobile ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)] : [],
                    ),
                    child: Text("Form", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: !_showPreviewOnMobile ? primaryBlue : textMuted)),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _showPreviewOnMobile = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _showPreviewOnMobile ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: _showPreviewOnMobile ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)] : [],
                    ),
                    child: Text("Live Preview", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: _showPreviewOnMobile ? primaryBlue : textMuted)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ==========================================
  // STACKED FLOATING ACTION BUTTONS
  // ==========================================
  Widget _buildStackedFAB() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton.extended(
          heroTag: 'menu_draft_btn',
          onPressed: _isLoading ? null : () => _saveMenuItem(asDraft: true),
          backgroundColor: Colors.white,
          foregroundColor: textDark,
          elevation: 4,
          icon: const Icon(Icons.save_outlined, size: 20),
          label: Text("Save Draft", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
        ),
        const SizedBox(height: 12),
        FloatingActionButton.extended(
          heroTag: 'menu_save_btn',
          onPressed: _isLoading ? null : () => _saveMenuItem(asDraft: false),
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 6,
          icon: _isLoading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.check, color: Colors.white),
          label: Text(widget.isEditMode ? "Save Changes" : "Publish Item", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
      ],
    );
  }

  // ==========================================
  // REUSABLE CARD CONTAINER
  // ==========================================
  Widget _buildSectionWrapper(String step, String title, String subtitle, Widget content, {Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28, height: 28,
                decoration: BoxDecoration(color: primaryBlueLight, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(step, style: GoogleFonts.poppins(color: primaryBlue, fontWeight: FontWeight.w900, fontSize: 13)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
                    Text(subtitle, style: GoogleFonts.poppins(fontSize: 12, color: textMuted)),
                  ],
                ),
              ),
              if (trailing != null) trailing
            ],
          ),
          const SizedBox(height: 32),
          content,
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 1: MENU ASSIGNMENT
  // ==========================================
  Widget _buildSection1MenuAssignment() {
    return _buildSectionWrapper("1", "Menu Assignment", "Define location and catalog hierarchy", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("RESTAURANT *"),
        DropdownButtonFormField<String>(
          value: _selectedRestaurantId,
          icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
          decoration: _inputDecoration("Select Restaurant"),
          items: _restaurants.map((r) {
            final id = (r['_id'] ?? r['id']).toString();
            return DropdownMenuItem<String>(
              value: id,
              child: Text(r['name'] ?? 'Restaurant', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)),
            );
          }).toList(),
          onChanged: (v) => setState(() => _selectedRestaurantId = v),
          validator: (v) => v == null ? "Please select a restaurant" : null,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("MENU SECTION *"),
                  DropdownButtonFormField<String>(
                    value: _menuSection,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Section"),
                    items: _menuSections.map((s) => DropdownMenuItem(value: s, child: Text(s, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
                    onChanged: (v) => setState(() => _menuSection = v!),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("CATEGORY *"),
                  DropdownButtonFormField<String>(
                    value: _category,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Category"),
                    items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
                    onChanged: (v) => setState(() => _category = v!),
                  ),
                ],
              ),
            ),
          ],
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 2: ITEM INFORMATION
  // ==========================================
  Widget _buildSection2ItemInfo() {
    return _buildSectionWrapper("2", "Item Information", "Core name, description, and base pricing", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModernTextField(_nameCtrl, "ITEM NAME *", "Example: Chicken Alfredo Pasta"),
        const SizedBox(height: 24),
        _buildModernTextField(_descCtrl, "DESCRIPTION *", "Example: Creamy pasta with grilled chicken, parmesan, and herbs.", maxLines: 3),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _buildModernTextField(_priceCtrl, "PRICE *", "0.00", isNumber: true, prefix: "\$"),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildModernTextField(_comparePriceCtrl, "COMPARE-AT PRICE", "0.00", isNumber: true, prefix: "\$"),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("CURRENCY"),
                  DropdownButtonFormField<String>(
                    value: _currency,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Currency"),
                    items: const [
                      DropdownMenuItem(value: "USD", child: Text("USD")),
                      DropdownMenuItem(value: "SOS", child: Text("SOS")),
                    ],
                    onChanged: (v) => setState(() => _currency = v!),
                  ),
                ],
              ),
            ),
          ],
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 3: PREPARATION
  // ==========================================
  Widget _buildSection3Preparation() {
    return _buildSectionWrapper("3", "Preparation", "Kitchen lead times and service availability", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildModernTextField(_prepTimeCtrl, "PREPARATION TIME (MINUTES)", "20", isNumber: true),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("AVAILABILITY SCHEDULE"),
                  DropdownButtonFormField<String>(
                    value: _availabilitySchedule,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Schedule"),
                    items: _schedules.map((s) => DropdownMenuItem(value: s, child: Text(s, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
                    onChanged: (v) => setState(() => _availabilitySchedule = v!),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Item currently available", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: textDark)),
                  Text("Toggle off if the item is temporarily out of stock.", style: GoogleFonts.poppins(fontSize: 11, color: textMuted)),
                ],
              ),
              Transform.scale(
                scale: 0.8,
                child: CupertinoSwitch(
                  value: _isAvailable,
                  activeColor: const Color(0xFF22C55E),
                  onChanged: (val) => setState(() => _isAvailable = val),
                ),
              )
            ],
          ),
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 4: ORDERING OPTIONS
  // ==========================================
  Widget _buildSection4OrderingOptions() {
    return _buildSectionWrapper("4", "Ordering Options", "Fulfillment channels and room service pricing", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("AVAILABLE FOR"),
        Wrap(
          spacing: 10, runSpacing: 10,
          children: _orderingOptionsList.map((opt) {
            bool isChecked = _availableFor.contains(opt);
            return InkWell(
              onTap: () => setState(() => isChecked ? _availableFor.remove(opt) : _availableFor.add(opt)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isChecked ? primaryBlueLight : bgLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isChecked ? primaryBlue : cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isChecked ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: isChecked ? primaryBlue : textMuted),
                    const SizedBox(width: 8),
                    Text(opt, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: isChecked ? primaryBlue : textDark)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Same price for Room Service", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: textDark)),
                  Transform.scale(
                    scale: 0.8,
                    child: CupertinoSwitch(
                      value: _roomServiceSamePrice,
                      activeColor: primaryBlue,
                      onChanged: (val) => setState(() => _roomServiceSamePrice = val),
                    ),
                  )
                ],
              ),
              if (!_roomServiceSamePrice) ...[
                const SizedBox(height: 16),
                _buildModernTextField(_rsPriceCtrl, "CUSTOM ROOM SERVICE PRICE", "0.00", isNumber: true, prefix: "\$"),
              ],
              const SizedBox(height: 16),
              _buildModernTextField(_minOrderCtrl, "MINIMUM ORDER (OPTIONAL)", "e.g. 2", isNumber: true),
            ],
          ),
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 5: FOOD INFORMATION
  // ==========================================
  Widget _buildSection5FoodInfo() {
    return _buildSectionWrapper("5", "Food Information", "Dietary badges, allergens, spice & portion sizes", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("DIETARY INFORMATION"),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: _dietaryOptionsList.map((tag) {
            bool isSelected = _dietaryInfo.contains(tag);
            return FilterChip(
              label: Text(tag, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : textDark)),
              selected: isSelected,
              selectedColor: primaryBlue,
              backgroundColor: bgLight,
              checkmarkColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: isSelected ? primaryBlue : cardBorder)),
              onSelected: (val) => setState(() => val ? _dietaryInfo.add(tag) : _dietaryInfo.remove(tag)),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        _buildLabel("ALLERGENS"),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: _allergensList.map((allg) {
            bool isSelected = _allergens.contains(allg);
            return FilterChip(
              label: Text(allg, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : textDark)),
              selected: isSelected,
              selectedColor: Colors.redAccent,
              backgroundColor: bgLight,
              checkmarkColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: isSelected ? Colors.redAccent : cardBorder)),
              onSelected: (val) => setState(() => val ? _allergens.add(allg) : _allergens.remove(allg)),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("SPICE LEVEL"),
                  DropdownButtonFormField<String>(
                    value: _spiceLevel,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Spice"),
                    items: _spiceLevels.map((s) => DropdownMenuItem(value: s, child: Text(s, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _spiceLevel = v!),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("PORTION SIZE"),
                  DropdownButtonFormField<String>(
                    value: _portion,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Portion"),
                    items: _portions.map((p) => DropdownMenuItem(value: p, child: Text(p, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _portion = v!),
                  ),
                ],
              ),
            ),
          ],
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 6: CUSTOMIZATION (ADD-ONS & CHOICES)
  // ==========================================
  Widget _buildSection6Customization() {
    return _buildSectionWrapper(
      "6", "Customization", "Add-on extras and customer required choice groups",
      trailing: Transform.scale(
        scale: 0.8,
        child: CupertinoSwitch(
          value: _allowCustomization,
          activeColor: const Color(0xFF22C55E),
          onChanged: (val) => setState(() => _allowCustomization = val),
        ),
      ),
      _allowCustomization ? Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ADD-ONS SUBSECTION
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildLabel("ADD-ONS (OPTIONAL EXTRAS)"),
              TextButton.icon(
                onPressed: () => setState(() => _addons.add(MenuAddon(id: DateTime.now().millisecondsSinceEpoch.toString(), name: '', price: 0.0))),
                icon: const Icon(Icons.add, size: 16),
                label: Text("Add Option", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: primaryBlue),
              )
            ],
          ),
          if (_addons.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text("No add-ons configured yet.", style: GoogleFonts.poppins(fontSize: 12, color: textMuted, fontStyle: FontStyle.italic)),
            ),
          ..._addons.map((addon) {
            int idx = _addons.indexOf(addon);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: addon.name,
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: _inputDecoration("e.g. Extra Cheese"),
                      onChanged: (v) => _addons[idx].name = v,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      initialValue: addon.price == 0 ? '' : addon.price.toString(),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: _inputDecoration("Price \$"),
                      onChanged: (v) => _addons[idx].price = double.tryParse(v) ?? 0.0,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                    onPressed: () => setState(() => _addons.removeAt(idx)),
                  )
                ],
              ),
            );
          }),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),

          // REQUIRED CHOICES SUBSECTION
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildLabel("REQUIRED CHOICES"),
              TextButton.icon(
                onPressed: () => setState(() => _requiredChoices.add(MenuChoiceGroup(id: DateTime.now().millisecondsSinceEpoch.toString(), groupName: '', options: ['']))),
                icon: const Icon(Icons.add, size: 16),
                label: Text("Add Choice Group", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: primaryBlue),
              )
            ],
          ),
          if (_requiredChoices.isEmpty)
            Text("This allows customers to customize their side, sauce, or cook level.", style: GoogleFonts.poppins(fontSize: 12, color: textMuted, fontStyle: FontStyle.italic)),
          ..._requiredChoices.map((group) {
            int gIdx = _requiredChoices.indexOf(group);
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: group.groupName,
                          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold),
                          decoration: _inputDecoration("Group Name (e.g. Choose Your Side)"),
                          onChanged: (v) => _requiredChoices[gIdx].groupName = v,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        onPressed: () => setState(() => _requiredChoices.removeAt(gIdx)),
                      )
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...group.options.asMap().entries.map((entry) {
                    int optIdx = entry.key;
                    return Padding(
                      padding: const EdgeInsets.only(left: 16, bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: entry.value,
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
                              decoration: _inputDecoration("Option ${optIdx + 1} (e.g. French Fries)"),
                              onChanged: (v) => _requiredChoices[gIdx].options[optIdx] = v,
                            ),
                          ),
                          if (group.options.length > 1)
                            IconButton(
                              icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                              onPressed: () => setState(() => _requiredChoices[gIdx].options.removeAt(optIdx)),
                            )
                        ],
                      ),
                    );
                  }),
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: TextButton(
                      onPressed: () => setState(() => _requiredChoices[gIdx].options.add('')),
                      child: Text("+ Add another option", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: textMuted)),
                    ),
                  )
                ],
              ),
            );
          }),
        ],
      ) : const SizedBox.shrink(),
    );
  }

  // ==========================================
  // SECTION 7: KITCHEN INFORMATION
  // ==========================================
  Widget _buildSection7KitchenInfo() {
    return _buildSectionWrapper("7", "Kitchen Information", "Internal expediter routing & prep instructions", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("KITCHEN CATEGORY"),
                  DropdownButtonFormField<String>(
                    value: _kitchenCategory,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Kitchen Category"),
                    items: _kitchenCategories.map((k) => DropdownMenuItem(value: k, child: Text(k, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13)))).toList(),
                    onChanged: (v) => setState(() => _kitchenCategory = v!),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildModernTextField(_prepNotesCtrl, "PREPARATION NOTES", "Internal kitchen instructions..."),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text("Preparation notes are strictly for the kitchen display and NOT shown to customers.", style: GoogleFonts.poppins(fontSize: 10, color: textMuted, fontStyle: FontStyle.italic)),
      ],
    ));
  }

  // ==========================================
  // SECTION 8: ITEM PHOTO (WEB SAFE)
  // ==========================================
  Widget _buildSection8Photos() {
    return _buildSectionWrapper("8", "Item Photos", "Main showcase picture and gallery angles", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("MAIN PHOTO"),
        Row(
          children: [
            Container(
              width: 100, height: 100,
              decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
              child: _mainImageUrl.isEmpty
                  ? const Icon(Icons.fastfood_outlined, color: Colors.grey, size: 32)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: (kIsWeb || _mainImageUrl.startsWith('http') || _mainImageUrl.startsWith('blob'))
                          ? Image.network(_mainImageUrl, fit: BoxFit.cover)
                          : Image.file(File(_mainImageUrl), fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    final XFile? file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
                    if (file != null) setState(() => _mainImageUrl = file.path);
                  },
                  icon: const Icon(Icons.upload, size: 14, color: Colors.white),
                  label: Text("Upload Photo", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12)),
                  style: ElevatedButton.styleFrom(backgroundColor: textDark, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
                const SizedBox(height: 4),
                Text("Supports JPG, PNG up to 5MB", style: GoogleFonts.poppins(color: textMuted, fontSize: 10)),
              ],
            )
          ],
        ),
        const SizedBox(height: 24),
        _buildLabel("ADDITIONAL GALLERY PHOTOS"),
        Wrap(
          spacing: 12, runSpacing: 12,
          children: [
            ..._additionalPhotos.map((img) => Stack(
              children: [
                Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: cardBorder)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: (kIsWeb || img.startsWith('http') || img.startsWith('blob'))
                        ? Image.network(img, fit: BoxFit.cover)
                        : Image.file(File(img), fit: BoxFit.cover),
                  ),
                ),
                Positioned(
                  top: -4, right: -4,
                  child: IconButton(
                    icon: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: const Icon(Icons.close, size: 12, color: Colors.white)),
                    onPressed: () => setState(() => _additionalPhotos.remove(img)),
                  ),
                )
              ],
            )),
            InkWell(
              onTap: () async {
                final List<XFile> pickedFiles = await _picker.pickMultiImage(imageQuality: 80);
                if (pickedFiles.isNotEmpty) setState(() => _additionalPhotos.addAll(pickedFiles.map((e) => e.path)));
              },
              child: Container(
                width: 80, height: 80,
                decoration: BoxDecoration(color: bgLight, border: Border.all(color: cardBorder, style: BorderStyle.solid), borderRadius: BorderRadius.circular(8)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_outlined, color: textMuted, size: 20),
                    const SizedBox(height: 2),
                    Text("Add Angle", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, color: textMuted))
                  ],
                ),
              ),
            )
          ],
        )
      ],
    ));
  }

  // ==========================================
  // SECTION 9: VISIBILITY
  // ==========================================
  Widget _buildSection9Visibility() {
    return _buildSectionWrapper("9", "Visibility & Promos", "Display state and featured highlights", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("ITEM STATUS"),
                  DropdownButtonFormField<String>(
                    value: _status,
                    icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                    decoration: _inputDecoration("Status"),
                    items: const [
                      DropdownMenuItem(value: "Available", child: Text("Available")),
                      DropdownMenuItem(value: "Temporarily unavailable", child: Text("Temporarily unavailable")),
                      DropdownMenuItem(value: "Hidden", child: Text("Hidden")),
                    ],
                    onChanged: (v) => setState(() => _status = v!),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 4),
                            Text("Featured Item", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: textDark)),
                          ],
                        ),
                        Text("Showcase on popular dishes", style: GoogleFonts.poppins(fontSize: 10, color: textMuted)),
                      ],
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: CupertinoSwitch(
                        value: _isFeatured,
                        activeColor: const Color(0xFFF59E0B),
                        onChanged: (val) => setState(() => _isFeatured = val),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    ));
  }

  // ==========================================
  // SECTION 10: CUSTOMER LIVE PREVIEW CARD
  // ==========================================
  Widget _buildLivePreviewCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.remove_red_eye, size: 14, color: textMuted),
            const SizedBox(width: 8),
            Text("CUSTOMER LIVE PREVIEW", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: textMuted)),
            const Spacer(),
            Text("Real-time", style: GoogleFonts.poppins(color: Colors.green.shade600, fontSize: 10, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorder, width: 1),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 8))
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(color: textDark, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
                child: Stack(
                  children: [
                    _mainImageUrl.isEmpty
                        ? const Center(child: Icon(Icons.fastfood_rounded, size: 48, color: Colors.white24))
                        : ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                            child: (kIsWeb || _mainImageUrl.startsWith('http') || _mainImageUrl.startsWith('blob'))
                                ? Image.network(_mainImageUrl, width: double.infinity, fit: BoxFit.cover)
                                : Image.file(File(_mainImageUrl), width: double.infinity, fit: BoxFit.cover),
                          ),
                    if (_isFeatured)
                      Positioned(
                        top: 12, left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.95), borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 12, color: Color(0xFFF59E0B)),
                              const SizedBox(width: 4),
                              Text("POPULAR", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: const Color(0xFFF59E0B))),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            _nameCtrl.text.isEmpty ? "Chicken Alfredo Pasta" : _nameCtrl.text,
                            style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: textDark),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          "\$${_priceCtrl.text.isEmpty ? '12.00' : _priceCtrl.text}",
                          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: primaryBlue),
                        ),
                      ],
                    ),
                    if (_comparePriceCtrl.text.isNotEmpty)
                      Text(
                        "\$${_comparePriceCtrl.text}",
                        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: textMuted, decoration: TextDecoration.lineThrough),
                        textAlign: TextAlign.end,
                      ),
                    const SizedBox(height: 6),
                    Text(
                      _descCtrl.text.isEmpty ? "Creamy pasta with grilled chicken, parmesan, and fresh garden herbs." : _descCtrl.text,
                      style: GoogleFonts.poppins(fontSize: 11, color: textMuted, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 6, runSpacing: 6,
                      children: [
                        _buildBadge(Icons.access_time, "${_prepTimeCtrl.text.isEmpty ? '20' : _prepTimeCtrl.text} min"),
                        _buildBadge(Icons.eco, "Veg: ${_dietaryInfo.contains('Vegetarian') ? 'Yes' : 'No'}"),
                        _buildBadge(Icons.verified, "Halal: ${_dietaryInfo.contains('Halal') ? 'Yes' : 'No'}"),
                        if (_spiceLevel != 'Not spicy')
                          _buildBadge(Icons.local_fire_department, _spiceLevel, color: Colors.redAccent),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        child: Text("ADD TO ORDER", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 11, letterSpacing: 0.5)),
                      ),
                    )
                  ],
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  // ==========================================
  // SHARED FORM FIELD HELPERS
  // ==========================================
  Widget _buildBadge(IconData icon, String text, {Color? color}) {
    final c = color ?? primaryBlue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 4),
          Text(text, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: c)),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: textMuted)),
    );
  }

  Widget _buildModernTextField(TextEditingController ctrl, String label, String hint, {int maxLines = 1, bool isNumber = false, String? prefix}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) _buildLabel(label),
        TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: textDark, fontSize: 13),
          onChanged: (v) => setState(() {}),
          decoration: _inputDecoration(hint, prefix: prefix),
          validator: (v) => label.contains("*") && (v == null || v.trim().isEmpty) ? "Required" : null,
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint, {String? prefix}) {
    return InputDecoration(
      hintText: hint,
      prefixText: prefix,
      prefixStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: textDark),
      hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.w500),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: cardBorder, width: 1)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: primaryBlue, width: 2)),
    );
  }
}// ============================================================================
// MENU MANAGEMENT SCREEN (Lists all food items)
// ============================================================================
class ManageMenuScreen extends StatefulWidget {
  final String hotelId;
  final String restaurantId;
  final String restaurantName;

  const ManageMenuScreen({
    super.key,
    required this.hotelId,
    required this.restaurantId,
    required this.restaurantName,
  });

  @override
  State<ManageMenuScreen> createState() => _ManageMenuScreenState();
}

class _ManageMenuScreenState extends State<ManageMenuScreen> {
  
  Future<void> _toggleAvailability(String itemId, bool currentStatus) async {
    try {
      final response = await HotelApiService().updateMenuItem(
        itemId: itemId,
        hotelId: widget.hotelId,
        restaurantId: widget.restaurantId,
        updatePayload: {'isAvailable': !currentStatus},
      );
      if (!response.isSuccess) throw Exception(response.message);
      setState(() {}); 
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Sync failed."), backgroundColor: Colors.red));
    }
  }

  Future<void> _deleteItem(String itemId, String? imageUrl) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text("Delete Item?", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: const Text("This will permanently remove this item."),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
                ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.white))),
              ],
            ));

    if (confirm == true) {
      if (imageUrl != null && imageUrl.contains('firebasestorage')) {
        try { await FirebaseStorage.instance.refFromURL(imageUrl).delete(); } catch (_) {}
      }
      await HotelApiService().deleteMenuItem(itemId: itemId, hotelId: widget.hotelId);
      setState(() {});
    }
  }

  void _openAddItemPage({Map<String, dynamic>? existingData, String? itemId}) {
    // 🔥 FIX: Navigates to the NEW Super Modern Full Page instead of the old bottom sheet
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEditMenuItemPage(
          hotelId: widget.hotelId,
          restaurantId: widget.restaurantId,
          itemId: itemId,
          existingData: existingData,
        ),
      ),
    ).then((_) => setState(() {})); // Refresh menu list when returning
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Digital Menu", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.black87)),
            Text(widget.restaurantName, style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF0065EB), fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0065EB),
        onPressed: () => _openAddItemPage(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text("Add Food Item", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      body: FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
        future: HotelApiService().getMenuItems(hotelId: widget.hotelId, restaurantId: widget.restaurantId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xFF0065EB)));
          if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.restaurant_menu, size: 80, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text("Menu is Empty", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey)),
                ],
              ),
            );
          }

          final docs = snapshot.data!.data!;
          final Map<String, List<Map<String, dynamic>>> groupedItems = {};
          for (var doc in docs) {
            final category = doc['category'] ?? 'Uncategorized';
            if (!groupedItems.containsKey(category)) groupedItems[category] = [];
            groupedItems[category]!.add(doc);
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 100, top: 10),
            children: groupedItems.entries.map((entry) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 20, right: 20, top: 24, bottom: 8),
                    child: Text(entry.key.toUpperCase(), style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.black45, letterSpacing: 1.2)),
                  ),
                  ...entry.value.map((doc) => _buildMenuItemCard((doc['_id'] ?? doc['id']).toString(), doc, theme)).toList(),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildMenuItemCard(String itemId, Map<String, dynamic> data, ThemeData theme) {
    final isAvailable = data['isAvailable'] ?? true;
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Stack(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                child: data['imageUrl'] != null && data['imageUrl'].toString().isNotEmpty
                    ? CachedNetworkImage(imageUrl: data['imageUrl'], width: 100, height: 100, fit: BoxFit.cover, color: isAvailable ? null : Colors.grey, colorBlendMode: isAvailable ? null : BlendMode.saturation)
                    : Container(width: 100, height: 100, color: Colors.grey[200], child: const Icon(Icons.fastfood, color: Colors.grey)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(data['name'] ?? 'Unnamed', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14, decoration: isAvailable ? null : TextDecoration.lineThrough, color: isAvailable ? Colors.black87 : Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(data['description'] ?? '', style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey), maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("\$${data['price'] ?? '0.00'}", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 14, color: const Color(0xFF0065EB))),
                          Row(
                            children: [
                              GestureDetector(onTap: () => _openAddItemPage(existingData: data, itemId: itemId), child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0xFFE8F1FE), borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF0065EB)))),
                              const SizedBox(width: 8),
                              GestureDetector(onTap: () => _deleteItem(itemId, data['imageUrl']), child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.delete_outline, size: 16, color: Colors.red))),
                            ],
                          )
                        ],
                      )
                    ],
                  ),
                ),
              )
            ],
          ),
          Positioned(
            top: 8, left: 8,
            child: GestureDetector(
              onTap: () => _toggleAvailability(itemId, isAvailable),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: isAvailable ? Colors.white.withOpacity(0.9) : Colors.red, borderRadius: BorderRadius.circular(8)),
                child: Text(isAvailable ? "In Stock" : "Sold Out", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: isAvailable ? Colors.green : Colors.white)),
              ),
            ),
          )
        ],
      ),
    );
  }
}
// lib/src/features/restaurants/screens/add_edit_restaurant_page.dart

import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

// Adjust these imports to match your actual project structure
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class AddEditRestaurantPage extends StatefulWidget {
  final String? hotelId;
  final String? hotelName;
  final String? restaurantId;

  const AddEditRestaurantPage({
    super.key,
    this.hotelId,
    this.hotelName,
    this.restaurantId,
  });

  bool get isEditMode => restaurantId != null;

  @override
  State<AddEditRestaurantPage> createState() => _AddEditRestaurantPageState();
}

class _AddEditRestaurantPageState extends State<AddEditRestaurantPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isInitLoading = true;

  String? _assignedHotelId;
  
  // Mobile View Toggle (Form vs Preview)
  bool _showPreviewOnMobile = false;

  // --- Premium Theme Colors ---
  final Color primaryBlue = const Color(0xFF0065EB);
  final Color primaryBlueLight = const Color(0xFFE8F1FE);
  final Color bgLight = const Color(0xFFF4F7FB);
  final Color cardBorder = const Color(0xFFE2E8F0);
  final Color textDark = const Color(0xFF0F172A);
  final Color textMuted = const Color(0xFF64748B);

  // ==========================================
  // EXACT WEB STATE MANAGEMENT & CONSTANTS
  // ==========================================

  final List<String> _availableCuisines = [
    'Somali', 'African', 'Arabic', 'International', 'Italian', 'Indian',
    'Asian', 'Seafood', 'Steakhouse', 'Fast Food', 'Café / Bakery', 'Vegetarian', 'Other'
  ];
  
  final List<String> _mealServicesOptions = ['Breakfast', 'Lunch', 'Dinner', 'All-day dining', 'Buffet', 'À la carte'];
  final List<String> _diningOptionsList = ['Indoor dining', 'Outdoor dining', 'Private dining', 'Family dining', 'Bar seating', 'Rooftop dining', 'Poolside dining'];
  final List<String> _foodOptionsList = ['Vegetarian', 'Vegan', 'Halal', 'Gluten-free', 'Kids menu', 'Special dietary options'];
  final List<String> _orderingMethodsOptions = ['Dine-in', 'Room Service', 'Takeaway', 'Outside/Public Order'];
  final List<String> _paymentOptions = ['Cash', 'Card', 'Mobile Money', 'Online Payment', 'Charge to Hotel Room'];
  final List<String> _facilitiesOptions = ['Free Wi-Fi', 'Air conditioning', 'Wheelchair accessible', 'Parking', "Children's seating", 'High chairs', 'Restrooms', 'Outdoor seating', 'Private dining', 'Live entertainment'];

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
  Map<String, bool> _hotelGuests = {'dineIn': true, 'roomService': true, 'chargeToRoom': true};
  Map<String, bool> _outsideGuests = {'allowed': true, 'walkIns': true, 'reservations': true, 'takeaway': true, 'onlineOrdering': false};

  // 4. Operating Hours
  Map<String, List<Map<String, String>>> _operatingHours = {
    'Monday': [{'open': '06:30 AM', 'close': '10:30 AM'}, {'open': '05:00 PM', 'close': '11:00 PM'}],
    'Tuesday': [], 'Wednesday': [], 'Thursday': [], 'Friday': [], 'Saturday': [], 'Sunday': [],
  };
  final _specialHoursController = TextEditingController();
  final _guestHoursNoteController = TextEditingController();

  // 5. Dining Services
  List<String> _mealServices = ['Breakfast', 'Lunch', 'Dinner'];
  List<String> _diningOptions = ['Indoor dining', 'Outdoor dining'];
  List<String> _foodOptions = ['Halal', 'Vegetarian'];

  // 6. Reservations
  bool _reservationsEnabled = true;
  int _maxPartySize = 10;
  String _reservationRequirement = 'Recommended';
  int _noticeMinutes = 30;
  int _maxAdvanceDays = 30;

  // 7. Room Service
  bool _roomServiceEnabled = true;
  String _rsHoursType = 'Same as restaurant';
  final _rsContactController = TextEditingController();
  final _rsNotesController = TextEditingController();

  // 8. Ordering & Payments
  List<String> _orderingMethods = ['Dine-in', 'Room Service', 'Takeaway'];
  List<String> _acceptedPayments = ['Cash', 'Card', 'Mobile Money', 'Charge to Hotel Room'];

  // 9. Facilities
  List<String> _facilities = ['Free Wi-Fi', 'Air conditioning', 'Restrooms', 'Outdoor seating'];

  // 10. Media
  final ImagePicker _picker = ImagePicker();
  String _coverImage = ''; 
  List<String> _galleryImages = [];
  final _menuExternalUrlController = TextEditingController();
  final _menuPdfUrlController = TextEditingController();

  // 11. Public Listing
  String _status = 'Published';
  final _temporaryClosureReasonController = TextEditingController();
  Map<String, bool> _publicDiscovery = {
    'showOnGuriUp': true,
    'allowPublicOrdering': true,
    'allowPublicReservations': true,
  };

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    _assignedHotelId = widget.hotelId;
    if (widget.isEditMode) {
      await _loadRestaurantData();
    } else {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  Future<void> _loadRestaurantData() async {
    if (_assignedHotelId == null || widget.restaurantId == null) {
      setState(() => _isInitLoading = false);
      return;
    }
    try {
      final response = await HotelApiService().getRestaurants(_assignedHotelId!);
      if (response.isSuccess && response.data != null && mounted) {
        final data = response.data!.firstWhere(
            (r) => (r['_id'] ?? r['id']) == widget.restaurantId,
            orElse: () => <String, dynamic>{});

        if (data.isNotEmpty) {
          _nameController.text = data['name'] ?? '';
          _descriptionController.text = data['description'] ?? '';
          _restaurantType = data['restaurantType'] ?? 'Restaurant';
          if (data['cuisines'] != null) _cuisines = List<String>.from(data['cuisines']);
          _priceLevel = data['priceLevel'] ?? '\$\$';
          _internalLocation = data['internalLocation'] ?? 'Rooftop';
          _phoneController.text = data['phone'] ?? '';
          _whatsappController.text = data['whatsapp'] ?? '';
          _roomExtensionController.text = data['roomExtension'] ?? '';
          
          _hotelGuests = Map<String, bool>.from(data['hotelGuests'] ?? _hotelGuests);
          _outsideGuests = Map<String, bool>.from(data['outsideGuests'] ?? _outsideGuests);
          
          _specialHoursController.text = data['specialHours'] ?? '';
          _guestHoursNoteController.text = data['guestHoursNote'] ?? '';

          if (data['mealServices'] != null) _mealServices = List<String>.from(data['mealServices']);
          if (data['diningOptions'] != null) _diningOptions = List<String>.from(data['diningOptions']);
          if (data['foodOptions'] != null) _foodOptions = List<String>.from(data['foodOptions']);

          _reservationsEnabled = data['reservationsEnabled'] ?? true;
          if (data['reservationRules'] != null) {
            _maxPartySize = data['reservationRules']['maxPartySize'] ?? 10;
            _reservationRequirement = data['reservationRules']['requirement'] ?? 'Recommended';
            _noticeMinutes = data['reservationRules']['noticeMinutes'] ?? 30;
            _maxAdvanceDays = data['reservationRules']['maxAdvanceDays'] ?? 30;
          }

          _roomServiceEnabled = data['roomServiceEnabled'] ?? true;
          if (data['roomServiceDetails'] != null) {
            _rsHoursType = data['roomServiceDetails']['hoursType'] ?? 'Same as restaurant';
            _rsContactController.text = data['roomServiceDetails']['contact'] ?? '';
            _rsNotesController.text = data['roomServiceDetails']['notes'] ?? '';
          }

          if (data['orderingMethods'] != null) _orderingMethods = List<String>.from(data['orderingMethods']);
          if (data['acceptedPayments'] != null) _acceptedPayments = List<String>.from(data['acceptedPayments']);
          if (data['facilities'] != null) _facilities = List<String>.from(data['facilities']);

          _coverImage = data['coverImage'] ?? '';
          if (data['galleryImages'] != null) _galleryImages = List<String>.from(data['galleryImages']);
          _menuExternalUrlController.text = data['menuExternalUrl'] ?? '';
          _menuPdfUrlController.text = data['menuPdfUrl'] ?? '';

          _status = data['status'] ?? 'Published';
          _temporaryClosureReasonController.text = data['temporaryClosureReason'] ?? '';
          if (data['publicDiscovery'] != null) _publicDiscovery = Map<String, bool>.from(data['publicDiscovery']);
        }
      }
    } catch (e) {
      debugPrint("Error loading restaurant: $e");
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  String _serializeHours(String day) {
    if (_operatingHours[day] == null || _operatingHours[day]!.isEmpty) return 'Same as Monday';
    return _operatingHours[day]!.map((shift) => '${shift['open']} - ${shift['close']}').join(', ');
  }

  Future<void> _saveRestaurant({bool asDraft = false}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_assignedHotelId == null) return;
    setState(() => _isLoading = true);

    try {
      final restaurantData = {
        'hotelId': _assignedHotelId,
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'restaurantType': _restaurantType,
        'cuisines': _cuisines,
        
        'priceLevel': _priceLevel,
        'internalLocation': _internalLocation,
        'phone': _phoneController.text.trim(),
        'whatsapp': _whatsappController.text.trim(),
        'roomExtension': _roomExtensionController.text.trim(),
        
        'hotelGuests': _hotelGuests,
        'outsideGuests': _outsideGuests,
        
        'operatingHours': {
          'monday': _serializeHours('Monday'),
          'tuesday': _serializeHours('Tuesday'),
          'wednesday': _serializeHours('Wednesday'),
          'thursday': _serializeHours('Thursday'),
          'friday': _serializeHours('Friday'),
          'saturday': _serializeHours('Saturday'),
          'sunday': _serializeHours('Sunday'),
        },
        'specialHours': _specialHoursController.text.trim(),
        'guestHoursNote': _guestHoursNoteController.text.trim(),

        'mealServices': _mealServices,
        'diningOptions': _diningOptions,
        'foodOptions': _foodOptions,

        'reservationsEnabled': _reservationsEnabled,
        'reservationRules': {
          'maxPartySize': _maxPartySize,
          'requirement': _reservationRequirement,
          'walkInsAccepted': true,
          'noticeMinutes': _noticeMinutes,
          'maxAdvanceDays': _maxAdvanceDays,
        },

        'roomServiceEnabled': _roomServiceEnabled,
        'roomServiceDetails': {
          'hoursType': _rsHoursType,
          'contact': _rsContactController.text.trim(),
          'notes': _rsNotesController.text.trim(),
        },

        'orderingMethods': _orderingMethods,
        'acceptedPayments': _acceptedPayments,
        'facilities': _facilities,

        'coverImage': _coverImage,
        'galleryImages': _galleryImages,
        'menuExternalUrl': _menuExternalUrlController.text.trim(),
        'menuPdfUrl': _menuPdfUrlController.text.trim(),

        'status': asDraft ? 'Draft' : _status,
        'temporaryClosureReason': _temporaryClosureReasonController.text.trim(),
        'publicDiscovery': _publicDiscovery,
      };

      var response = widget.isEditMode
          ? await HotelApiService().updateRestaurant(widget.restaurantId!, _assignedHotelId!, restaurantData)
          : await HotelApiService().createRestaurant(_assignedHotelId!, restaurantData);

      if (response.isSuccess && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Restaurant saved successfully!"), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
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
      return Scaffold(backgroundColor: bgLight, body: Center(child: CircularProgressIndicator(color: primaryBlue)));
    }

    return Scaffold(
      backgroundColor: bgLight,
      appBar: _buildHeader(context),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'draft_btn',
            onPressed: _isLoading ? null : () => _saveRestaurant(asDraft: true),
            backgroundColor: Colors.white,
            foregroundColor: textDark,
            icon: const Icon(Icons.save_outlined, size: 20),
            label: Text("Save Draft", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'save_btn',
            onPressed: _isLoading ? null : () => _saveRestaurant(asDraft: false),
            backgroundColor: primaryBlue,
            icon: _isLoading 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                : const Icon(Icons.check, color: Colors.white),
            label: Text("Save", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, constraints) {
        bool isWide = constraints.maxWidth > 1000;
        
        return Form(
          key: _formKey,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Panel: Main Form (Hides on mobile if Preview is toggled)
              if (isWide || !_showPreviewOnMobile)
                Expanded(
                  flex: 6,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 20, vertical: 32),
                    child: Column(
                      children: [
                        _buildStep1Identity(),
                        const SizedBox(height: 24),
                        _buildStep2GuestInfo(),
                        const SizedBox(height: 24),
                        _buildStep3Access(),
                        const SizedBox(height: 24),
                        _buildStep4OperatingHours(),
                        const SizedBox(height: 24),
                        _buildStep5DiningServices(),
                        const SizedBox(height: 24),
                        _buildStep6Reservations(),
                        const SizedBox(height: 24),
                        _buildStep7RoomService(),
                        const SizedBox(height: 24),
                        _buildStep8OrderingAndPayments(),
                        const SizedBox(height: 24),
                        _buildStep9Facilities(),
                        const SizedBox(height: 24),
                        _buildStep10Media(),
                        const SizedBox(height: 24),
                        _buildStep11Listing(),
                        const SizedBox(height: 60),
                      ],
                    ),
                  ),
                ),

              // Right Panel: Live Preview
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
                            "This interactive card dynamically updates to show hotel guests and the public how your listing appears on GuriUp.",
                            style: GoogleFonts.poppins(fontSize: 12, color: textMuted, height: 1.5),
                            textAlign: TextAlign.center,
                          )
                        ],
                      ),
                    ),
                  ),
                )
            ],
          ),
        );
      }),
    );
  }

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
            child: Icon(Icons.restaurant, color: primaryBlue, size: 24),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.isEditMode ? "Update Restaurant" : "New Restaurant",
                style: GoogleFonts.poppins(color: textDark, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5),
              ),
              if (isWide)
                Text(
                  "Create a restaurant that guests and the public can discover, reserve, and order from.",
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
                 _buildSegmentBtn("Form", !_showPreviewOnMobile, () => setState(() => _showPreviewOnMobile = false)),
                 _buildSegmentBtn("Preview", _showPreviewOnMobile, () => setState(() => _showPreviewOnMobile = true)),
               ],
             ),
           ),
        
        // Both Save and Save Draft buttons are now floating at the bottom right!
      ],
    );
  }

  Widget _buildSegmentBtn(String text, bool isActive, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)] : [],
        ),
        child: Text(text, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: isActive ? primaryBlue : textMuted)),
      ),
    );
  }

  Widget _buildStepWrapper(String step, String title, String subtitle, Widget content, {Widget? trailing}) {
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

  // ==============================================
  // THE 11 SECTIONS
  // ==============================================

  Widget _buildStep1Identity() {
    return _buildStepWrapper("1", "Restaurant Identity", "Core branding and positioning", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModernTextField(_nameController, "RESTAURANT NAME *", "Example: Ocean View Restaurant"),
        const SizedBox(height: 24),
        _buildModernTextField(_descriptionController, "RESTAURANT DESCRIPTION *", "Describe the restaurant, atmosphere, and dining experience... Example: A modern all-day restaurant serving local and international cuisine with ocean views.", maxLines: 3),
        const SizedBox(height: 24),
        _buildLabel("RESTAURANT TYPE *"),
        DropdownButtonFormField<String>(
          value: _restaurantType,
          icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
          decoration: _inputDecoration("Select Type"),
          items: ['Restaurant', 'Fine Dining', 'Café', 'Bar & Lounge', 'Buffet', 'Rooftop Restaurant', 'Poolside Restaurant', 'Specialty Restaurant', 'Steakhouse', 'Seafood Restaurant', 'Casual Dining', 'Other'].map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
          onChanged: (v) => setState(() => _restaurantType = v!),
        ),
        const SizedBox(height: 24),
        _buildLabel("CUISINE * (Select one or multiple)"),
        Wrap(
          spacing: 12, runSpacing: 12,
          children: _availableCuisines.map((c) {
            bool isSelected = _cuisines.contains(c);
            return ChoiceChip(
              label: Text(c, style: GoogleFonts.poppins(color: isSelected ? Colors.white : textDark, fontWeight: FontWeight.w600, fontSize: 12)),
              selected: isSelected,
              selectedColor: primaryBlue,
              backgroundColor: Colors.white,
              showCheckmark: isSelected,
              checkmarkColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100), side: BorderSide(color: isSelected ? primaryBlue : cardBorder)),
              onSelected: (val) => setState(() => val ? _cuisines.add(c) : _cuisines.remove(c)),
            );
          }).toList(),
        )
      ],
    ));
  }

  Widget _buildStep2GuestInfo() {
    return _buildStepWrapper("2", "Guest-Facing Information", "Pricing indicator and location contacts", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("PRICE RANGE *"),
        Row(
          children: [
            _buildPriceBox("\$", "BUDGET"),
            const SizedBox(width: 12),
            _buildPriceBox("\$\$", "MODERATE"),
            const SizedBox(width: 12),
            _buildPriceBox("\$\$\$", "UPSCALE"),
            const SizedBox(width: 12),
            _buildPriceBox("\$\$\$\$", "PREMIUM"),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8.0, bottom: 24),
          child: Text("This is an indicator for guests, not the price of individual menu items.", style: GoogleFonts.poppins(color: textMuted, fontStyle: FontStyle.italic, fontSize: 11)),
        ),
        _buildLabel("RESTAURANT LOCATION *"),
        DropdownButtonFormField<String>(
          value: _internalLocation,
          icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
          decoration: _inputDecoration("Location"),
          items: ['Lobby', 'Ground Floor', 'First Floor', 'Rooftop', 'Poolside', 'Garden', 'Beachfront', 'Basement', 'Other type'].map((l) => DropdownMenuItem(value: l, child: Text(l, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
          onChanged: (v) => setState(() => _internalLocation = v!),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildModernTextField(_phoneController, "RESTAURANT PHONE", "+252 XX XXX XXX")),
            const SizedBox(width: 16),
            Expanded(child: _buildModernTextField(_whatsappController, "WHATSAPP", "+252 XX XXX XXX")),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildModernTextField(_roomExtensionController, "INTERNAL EXTENSION", "Extension e.g. 501"),
                  const SizedBox(height: 6),
                  Text("Optional: Hotel telephone system.", style: GoogleFonts.poppins(color: textMuted, fontSize: 10)),
                ],
              ),
            ),
          ],
        )
      ],
    ));
  }

  Widget _buildStep3Access() {
    return _buildStepWrapper("3", "Who Can Use This Restaurant?", "Access controls and channel permissions", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.bed, color: primaryBlue, size: 20),
                        const SizedBox(width: 8),
                        Text("Hotel Guests", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 14, color: textDark)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildModernToggle("Dine-in", _hotelGuests['dineIn']!, (v) => setState(() => _hotelGuests['dineIn'] = v)),
                    _buildModernToggle("Room Service", _hotelGuests['roomService']!, (v) => setState(() => _hotelGuests['roomService'] = v)),
                    _buildModernToggle("Charge orders to room", _hotelGuests['chargeToRoom']!, (v) => setState(() => _hotelGuests['chargeToRoom'] = v)),
                  ],
                ),
              )
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.public, color: primaryBlue, size: 20),
                        const SizedBox(width: 8),
                        Text("Outside Guests", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 14, color: textDark)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildModernToggle("Outside guests allowed", _outsideGuests['allowed']!, (v) => setState(() => _outsideGuests['allowed'] = v)),
                    _buildModernToggle("Walk-ins accepted", _outsideGuests['walkIns']!, (v) => setState(() => _outsideGuests['walkIns'] = v)),
                    _buildModernToggle("Table reservations", _outsideGuests['reservations']!, (v) => setState(() => _outsideGuests['reservations'] = v)),
                    _buildModernToggle("Takeaway", _outsideGuests['takeaway']!, (v) => setState(() => _outsideGuests['takeaway'] = v)),
                    _buildModernToggle("Online ordering", _outsideGuests['onlineOrdering']!, (v) => setState(() => _outsideGuests['onlineOrdering'] = v)),
                  ],
                ),
              )
            )
          ],
        ),
        const SizedBox(height: 16),
        Text(
          "These settings determine what GuriUp displays and which ordering/reservation options are available.",
          style: GoogleFonts.poppins(fontSize: 11, fontStyle: FontStyle.italic, color: textMuted),
        )
      ],
    ));
  }

  Widget _buildStep4OperatingHours() {
    return _buildStepWrapper("4", "Restaurant Operating Hours", "Configure flexible service shifts and notes", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            border: Border.all(color: const Color(0xFFFDE68A), width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text("Do NOT use only one Open/Close hour if the restaurant serves split shifts (e.g. breakfast, closes, then reopens for dinner).", style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFFB45309), fontWeight: FontWeight.w600))),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ..._operatingHours.keys.map((day) => _buildDayConfigRow(day)).toList(),
        
        const SizedBox(height: 12),
        _buildModernTextField(_specialHoursController, "SPECIAL HOURS", "Example: Friday: Dinner begins at 6:00 PM."),
        const SizedBox(height: 24),
        _buildModernTextField(_guestHoursNoteController, "GUEST HOURS NOTE", "Example: Breakfast is served daily from 6:30 AM to 10:30 AM."),
        const SizedBox(height: 4),
        Text("The system generates standard hours automatically; use this note for explicit guest clarification.", style: GoogleFonts.poppins(color: textMuted, fontSize: 10)),
      ],
    ));
  }

  Widget _buildStep5DiningServices() {
    return _buildStepWrapper("5", "Dining Services", "Select everything the restaurant offers", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCheckboxGrid("MEAL SERVICES", _mealServicesOptions, _mealServices, (v) => setState(() => _mealServices = v)),
        const SizedBox(height: 24),
        _buildCheckboxGrid("DINING OPTIONS", _diningOptionsList, _diningOptions, (v) => setState(() => _diningOptions = v)),
        const SizedBox(height: 24),
        _buildCheckboxGrid("FOOD OPTIONS", _foodOptionsList, _foodOptions, (v) => setState(() => _foodOptions = v)),
      ],
    ));
  }

  Widget _buildStep6Reservations() {
    return _buildStepWrapper(
      "6", "Reservations", "Table booking requirements and limits",
      trailing: Transform.scale(
        scale: 0.8,
        child: CupertinoSwitch(
          value: _reservationsEnabled,
          activeColor: const Color(0xFF22C55E),
          onChanged: (val) => setState(() => _reservationsEnabled = val),
        ),
      ),
      _reservationsEnabled ? Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("MAXIMUM PARTY SIZE"),
                    TextFormField(
                      initialValue: _maxPartySize.toString(),
                      keyboardType: TextInputType.number,
                      onChanged: (v) => setState(() => _maxPartySize = int.tryParse(v) ?? 1),
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: textDark, fontSize: 13),
                      decoration: _inputDecoration("e.g. 10"),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("RESERVATION REQUIRED?"),
                    Row(
                      children: ['No', 'Recommended', 'Required'].map((req) {
                        bool isSelected = _reservationRequirement == req;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _reservationRequirement = req),
                            child: Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected ? primaryBlue : bgLight,
                                border: Border.all(color: isSelected ? primaryBlue : cardBorder),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(req, style: GoogleFonts.poppins(color: isSelected ? Colors.white : textDark, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        );
                      }).toList(),
                    )
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("RESERVATION NOTICE"),
                    DropdownButtonFormField<int>(
                      value: _noticeMinutes,
                      icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                      decoration: _inputDecoration("Notice"),
                      items: const [
                        DropdownMenuItem(value: 15, child: Text("15 minutes")),
                        DropdownMenuItem(value: 30, child: Text("30 minutes")),
                        DropdownMenuItem(value: 60, child: Text("1 hour")),
                        DropdownMenuItem(value: 120, child: Text("2 hours")),
                      ],
                      onChanged: (v) => setState(() => _noticeMinutes = v!),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("MAXIMUM ADVANCE BOOKING"),
                    DropdownButtonFormField<int>(
                      value: _maxAdvanceDays,
                      icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
                      decoration: _inputDecoration("Max Advance"),
                      items: const [
                        DropdownMenuItem(value: 7, child: Text("7 days")),
                        DropdownMenuItem(value: 14, child: Text("14 days")),
                        DropdownMenuItem(value: 30, child: Text("30 days")),
                        DropdownMenuItem(value: 60, child: Text("60 days")),
                      ],
                      onChanged: (v) => setState(() => _maxAdvanceDays = v!),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
            child: Text("💡 Advanced table availability, table maps, seating capacity, and live reservation management should be handled in the Restaurant Reservations module.", style: GoogleFonts.poppins(fontSize: 11, color: textMuted, fontWeight: FontWeight.w500)),
          )
        ],
      ) : const SizedBox.shrink()
    );
  }

  Widget _buildStep7RoomService() {
    return _buildStepWrapper(
      "7", "Room Service", "In-room dining capabilities",
      trailing: Transform.scale(
        scale: 0.8,
        child: CupertinoSwitch(
          value: _roomServiceEnabled,
          activeColor: const Color(0xFF22C55E),
          onChanged: (val) => setState(() => _roomServiceEnabled = val),
        ),
      ),
      _roomServiceEnabled ? Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("ROOM SERVICE HOURS"),
                    Row(
                      children: ['Same as restaurant', 'Custom hours'].map((ht) {
                        bool isSelected = _rsHoursType == ht;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _rsHoursType = ht),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected ? primaryBlue : bgLight,
                                border: Border.all(color: isSelected ? primaryBlue : cardBorder),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(ht, style: GoogleFonts.poppins(color: isSelected ? Colors.white : textDark, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        );
                      }).toList(),
                    )
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildModernTextField(_rsContactController, "ROOM SERVICE CONTACT", "Phone or extension"),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildModernTextField(_rsNotesController, "ROOM SERVICE NOTES", "Example: Orders placed after 10:30 PM are unavailable."),
        ],
      ) : const SizedBox.shrink()
    );
  }

  Widget _buildStep8OrderingAndPayments() {
    return _buildStepWrapper("8", "Ordering & Payments", "Fulfillment and settlement options", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCheckboxGrid("AVAILABLE ORDERING METHODS", _orderingMethodsOptions, _orderingMethods, (v) => setState(() => _orderingMethods = v)),
        const SizedBox(height: 24),
        _buildCheckboxGrid("ACCEPTED PAYMENTS", _paymentOptions, _acceptedPayments, (v) => setState(() => _acceptedPayments = v)),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: primaryBlueLight,
            border: Border.all(color: primaryBlue.withOpacity(0.3), width: 1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_outlined, color: primaryBlue, size: 20),
              const SizedBox(width: 12),
              Expanded(child: RichText(
                text: TextSpan(
                  style: GoogleFonts.poppins(fontSize: 12, color: primaryBlue.withBlue(200), fontWeight: FontWeight.w600),
                  children: [
                    TextSpan(text: "Charge to Room: ", style: const TextStyle(fontWeight: FontWeight.w900)),
                    const TextSpan(text: "Only authenticated hotel guests with a valid active stay should be allowed to charge restaurant orders to their room.")
                  ]
                )
              )),
            ],
          ),
        ),
      ],
    ));
  }

  Widget _buildStep9Facilities() {
    return _buildStepWrapper("9", "Restaurant Facilities", "Amenities available at the location", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCheckboxGrid("FACILITIES", _facilitiesOptions, _facilities, (v) => setState(() => _facilities = v)),
      ],
    ));
  }

  Widget _buildStep10Media() {
    return _buildStepWrapper("10", "Restaurant Media", "Cover images, gallery photos, and menu preview", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("COVER IMAGE *"),
        Row(
          children: [
            Container(
              width: 120, height: 80,
              decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
              child: _coverImage.isEmpty 
                  ? const Icon(Icons.image, color: Colors.grey)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: (kIsWeb || _coverImage.startsWith('http') || _coverImage.startsWith('blob')) ? Image.network(_coverImage, fit: BoxFit.cover) : Image.file(File(_coverImage), fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
                    if (file != null) setState(() => _coverImage = file.path);
                  },
                  icon: const Icon(Icons.upload, size: 14, color: Colors.white),
                  label: Text("Upload Cover Image", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12)),
                  style: ElevatedButton.styleFrom(backgroundColor: textDark, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
                const SizedBox(height: 4),
                Text("Recommended size: 1200x800px", style: GoogleFonts.poppins(color: textMuted, fontSize: 10)),
              ],
            )
          ],
        ),
        const SizedBox(height: 32),
        _buildLabel("RESTAURANT GALLERY"),
        Wrap(
          spacing: 12, runSpacing: 12,
          children: [
            ..._galleryImages.map((img) => Stack(
              children: [
                Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(border: Border.all(color: cardBorder), borderRadius: BorderRadius.circular(8)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: (kIsWeb || img.startsWith('http') || img.startsWith('blob')) ? Image.network(img, fit: BoxFit.cover) : Image.file(File(img), fit: BoxFit.cover),
                  ),
                ),
                Positioned(
                  top: -4, right: -4,
                  child: IconButton(
                    icon: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: const Icon(Icons.close, size: 12, color: Colors.white)),
                    onPressed: () => setState(() => _galleryImages.remove(img)),
                  ),
                )
              ],
            )),
            InkWell(
              onTap: () async {
                final List<XFile> pickedFiles = await _picker.pickMultiImage();
                if (pickedFiles.isNotEmpty) setState(() => _galleryImages.addAll(pickedFiles.map((e) => e.path)));
              },
              child: Container(
                width: 80, height: 80,
                decoration: BoxDecoration(color: bgLight, border: Border.all(color: cardBorder, style: BorderStyle.solid), borderRadius: BorderRadius.circular(8)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, color: textMuted),
                    Text("Add Photos", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, color: textMuted))
                  ],
                ),
              ),
            )
          ],
        ),
        const SizedBox(height: 32),
        Container(
          padding: const EdgeInsets.only(top: 24),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: cardBorder))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLabel("MENU PREVIEW (OPTIONAL)"),
              Row(
                children: [
                  Expanded(child: _buildModernTextField(_menuExternalUrlController, "", "External Menu URL (e.g. https://...)")),
                  const SizedBox(width: 16),
                  Expanded(child: _buildModernTextField(_menuPdfUrlController, "", "Menu PDF Download URL")),
                ],
              ),
              const SizedBox(height: 8),
              Text("Note: Actual digital menus should still be managed through Menu Management, not this upload.", style: GoogleFonts.poppins(color: textMuted, fontSize: 11, fontStyle: FontStyle.italic)),
            ],
          ),
        )
      ],
    ));
  }

  Widget _buildStep11Listing() {
    return _buildStepWrapper("11", "Public Listing & Status", "Visibility and discovery controls", Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel("RESTAURANT STATUS"),
        DropdownButtonFormField<String>(
          value: _status,
          icon: Icon(Icons.keyboard_arrow_down, color: textMuted),
          decoration: _inputDecoration("Status"),
          items: ['Draft', 'Published', 'Temporarily Closed', 'Hidden'].map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)))).toList(),
          onChanged: (v) => setState(() => _status = v!),
        ),
        if (_status == 'Temporarily Closed') ...[
          const SizedBox(height: 24),
          _buildModernTextField(_temporaryClosureReasonController, "REASON / GUEST MESSAGE", "Example: Restaurant is temporarily unavailable due to renovations.", maxLines: 2),
        ],
        const SizedBox(height: 32),
        _buildLabel("PUBLIC DISCOVERY"),
        _buildDiscoveryToggle("Show restaurant on GuriUp marketplace", 'showOnGuriUp'),
        _buildDiscoveryToggle("Allow public online ordering", 'allowPublicOrdering'),
        _buildDiscoveryToggle("Allow public table reservations", 'allowPublicReservations'),
      ],
    ));
  }

  // --- COMPONENT HELPERS ---

  Widget _buildCheckboxGrid(String label, List<String> allOptions, List<String> selectedList, Function(List<String>) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) _buildLabel(label),
        Wrap(
          spacing: 12, runSpacing: 12,
          children: allOptions.map((opt) {
            bool checked = selectedList.contains(opt);
            return InkWell(
              onTap: () {
                List<String> updated = List.from(selectedList);
                checked ? updated.remove(opt) : updated.add(opt);
                onChanged(updated);
              },
              child: Container(
                width: 200,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: checked ? primaryBlueLight : bgLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: checked ? primaryBlue : cardBorder)
                ),
                child: Row(
                  children: [
                    Icon(checked ? Icons.check_box : Icons.check_box_outline_blank, color: checked ? primaryBlue : textMuted, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(opt, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: checked ? primaryBlue : textDark))),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDiscoveryToggle(String title, String key) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: bgLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: cardBorder)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: textDark)),
          Transform.scale(
            scale: 0.8,
            child: CupertinoSwitch(
              value: _publicDiscovery[key]!,
              activeColor: const Color(0xFF22C55E),
              onChanged: (val) => setState(() => _publicDiscovery[key] = val),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDayConfigRow(String day) {
    bool isMonday = day == 'Monday';
    bool isConfigured = _operatingHours[day]!.isNotEmpty;
    bool isMirroring = !isMonday && !isConfigured;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isMirroring ? bgLight.withOpacity(0.5) : bgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: isConfigured || isMonday,
                activeColor: primaryBlue,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                onChanged: (val) {
                  if (val == true && _operatingHours[day]!.isEmpty) {
                    setState(() => _operatingHours[day]!.add({'open': '09:00 AM', 'close': '05:00 PM'}));
                  } else if (val == false && !isMonday) {
                    setState(() => _operatingHours[day]!.clear());
                  }
                },
              ),
              Text(day, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: textDark)),
              const Spacer(),
              if (isMirroring)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: primaryBlueLight, borderRadius: BorderRadius.circular(6)),
                  child: Text("Same as Monday", style: GoogleFonts.poppins(color: primaryBlue, fontWeight: FontWeight.w800, fontSize: 11)),
                )
            ],
          ),
          if (isMirroring)
            Padding(
              padding: const EdgeInsets.only(left: 48.0, top: 4.0),
              child: Text("Mirrors Monday hours", style: GoogleFonts.poppins(fontSize: 12, fontStyle: FontStyle.italic, color: textMuted)),
            ),
            
          if (isConfigured) ...[
            const SizedBox(height: 12),
            ..._operatingHours[day]!.map((shift) {
              int index = _operatingHours[day]!.indexOf(shift);
              return Padding(
                padding: const EdgeInsets.only(left: 48.0, bottom: 12.0),
                child: Row(
                  children: [
                    _buildTimePickerBox(shift['open']!, (newTime) => setState(() => _operatingHours[day]![index]['open'] = newTime)),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text("-", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
                    _buildTimePickerBox(shift['close']!, (newTime) => setState(() => _operatingHours[day]![index]['close'] = newTime)),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                      onPressed: () => setState(() => _operatingHours[day]!.removeAt(index)),
                    )
                  ],
                ),
              );
            }).toList(),
            Padding(
              padding: const EdgeInsets.only(left: 36.0),
              child: TextButton.icon(
                onPressed: () => setState(() => _operatingHours[day]!.add({'open': '05:00 PM', 'close': '11:00 PM'})),
                icon: const Icon(Icons.add, size: 16),
                label: Text("Add service period", style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: primaryBlue),
              ),
            )
          ]
        ],
      ),
    );
  }

  Widget _buildTimePickerBox(String time, Function(String) onChanged) {
    return InkWell(
      onTap: () async {
        TimeOfDay? picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
        if (picked != null && mounted) {
          onChanged(picked.format(context));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: cardBorder)),
        child: Row(
          children: [
            Text(time, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: textDark, fontSize: 12)),
            const SizedBox(width: 12),
            Icon(Icons.access_time, size: 14, color: textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildLivePreviewCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.remove_red_eye, size: 14, color: textMuted),
            const SizedBox(width: 8),
            Text("LIVE PUBLIC CARD PREVIEW", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: textMuted)),
            const Spacer(),
            Text("Real-time", style: GoogleFonts.poppins(color: Colors.green.shade600, fontSize: 10, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder, width: 1),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 5))
              ]
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(color: textDark, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
                child: Stack(
                  children: [
                    _coverImage.isEmpty 
                      ? Center(child: Icon(Icons.restaurant_menu, size: 48, color: Colors.white24))
                      : ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                          child: (kIsWeb || _coverImage.startsWith('http') || _coverImage.startsWith('blob')) ? Image.network(_coverImage, width: double.infinity, fit: BoxFit.cover) : Image.file(File(_coverImage), width: double.infinity, fit: BoxFit.cover),
                        ),
                    Positioned(
                      top: 12, right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          children: [
                            Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text(_status.toUpperCase(), style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.green.shade700, letterSpacing: 0.5)),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12, left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(12)),
                        child: Text(_priceLevel, style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    )
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_nameController.text.isEmpty ? "Restaurant Name" : _nameController.text, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: textDark)),
                    const SizedBox(height: 4),
                    Text("${_cuisines.isNotEmpty ? _cuisines.join(', ') : 'Cuisine'} • $_restaurantType", style: GoogleFonts.poppins(color: textMuted, fontSize: 12, fontWeight: FontWeight.w500)),
                    
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: bgLight))),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.location_on, size: 14, color: primaryBlue),
                              const SizedBox(width: 8),
                              Text("📍 $_internalLocation", style: GoogleFonts.poppins(fontSize: 11, color: textDark, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.access_time, size: 14, color: primaryBlue),
                              const SizedBox(width: 8),
                              Expanded(child: Text("🕐 Open today: ${_guestHoursNoteController.text.isEmpty ? '6:30 AM – 10:30 PM' : _guestHoursNoteController.text}", style: GoogleFonts.poppins(fontSize: 11, color: textDark, fontWeight: FontWeight.w600, height: 1.5))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.restaurant_menu, size: 14, color: primaryBlue),
                              const SizedBox(width: 8),
                              Expanded(child: Text("🍽 ${_mealServices.isNotEmpty ? _mealServices.join(' • ') : 'Breakfast • Lunch • Dinner'}", style: GoogleFonts.poppins(fontSize: 11, color: textDark, fontWeight: FontWeight.w600, height: 1.5))),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8, runSpacing: 8,
                      children: [
                        if (_hotelGuests['dineIn'] == true) _buildBadge(Icons.hotel, "Hotel guests welcome"),
                        if (_outsideGuests['allowed'] == true) _buildBadge(Icons.public, "Outside guests welcome"),
                        if (_hotelGuests['roomService'] == true) _buildBadge(Icons.room_service, "Room service available"),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 0
                        ),
                        child: Text("PREVIEW RESTAURANT", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 11, letterSpacing: 0.5)),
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

  Widget _buildBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: primaryBlueLight, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: primaryBlue),
          const SizedBox(width: 6),
          Text(text, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w800, color: primaryBlue)),
        ],
      ),
    );
  }

  Widget _buildModernToggle(String title, bool value, Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: textDark)),
          Transform.scale(
            scale: 0.8,
            child: CupertinoSwitch(
              value: value,
              activeColor: const Color(0xFF22C55E),
              onChanged: onChanged,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPriceBox(String price, String label) {
    bool isSelected = _priceLevel == price;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _priceLevel = price),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isSelected ? primaryBlue : cardBorder, width: isSelected ? 2 : 1),
            boxShadow: isSelected ? [BoxShadow(color: primaryBlue.withOpacity(0.15), blurRadius: 8, offset: const Offset(0, 2))] : [],
          ),
          child: Column(
            children: [
              Text(price, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: isSelected ? primaryBlue : textDark)),
              const SizedBox(height: 4),
              Text(label, style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w800, color: isSelected ? primaryBlue : textMuted, letterSpacing: 0.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: textMuted)),
    );
  }

  Widget _buildModernTextField(TextEditingController ctrl, String label, String hint, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) _buildLabel(label),
        TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: textDark, fontSize: 13),
          onChanged: (v) => setState(() {}),
          decoration: _inputDecoration(hint),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.w500),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: cardBorder, width: 1)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: primaryBlue, width: 2)),
    );
  }
}
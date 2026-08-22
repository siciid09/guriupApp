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
import 'package:uuid/uuid.dart';

// ============================================================================
// CONSTANTS & FREEMIUM MAPPINGS
// ============================================================================
const List<String> ROOM_CATEGORIES = [
  'Standard Room', 'Superior Room', 'Deluxe Room', 'Executive Room',
  'Family Room', 'Junior Suite', 'Suite', 'Presidential Suite',
  'Villa', 'Apartment', 'Hostel / Dormitory', 'Other'
];

const List<String> BED_TYPES = [
  'King', 'Queen', 'Double', 'Twin', 'Single',
  'Bunk Bed', 'Sofa Bed', 'California King', 'Super King', 'Crib / Cot', 'Extra Bed'
];
const List<String> PREMIUM_BEDS = ['Bunk Bed', 'Sofa Bed', 'California King', 'Super King', 'Crib / Cot', 'Extra Bed'];

const List<String> DISCOUNT_LABELS = ['None', 'Sale', 'Special Offer', 'Promotional Rate', 'Early Bird', 'Last Minute'];
const List<String> DEPOSIT_TYPES = ['No deposit', 'Fixed amount', 'Percentage'];

const List<String> ROOM_VIEWS = [
  'City View', 'Sea View', 'Ocean View', 'Garden View',
  'Pool View', 'Mountain View', 'Landmark View', 'Courtyard View', 'Street View', 'No View'
];
const List<String> PREMIUM_VIEWS = ['Sea View', 'Ocean View', 'Garden View', 'Pool View', 'Mountain View', 'Landmark View', 'Courtyard View'];

const List<String> OUTDOOR_SPACES = [
  'No Outdoor Space', 'Balcony', 'Private Balcony', 'Terrace',
  'Private Terrace', 'Patio', 'Garden Access'
];
const List<String> PREMIUM_OUTDOOR = ['Private Balcony', 'Private Terrace', 'Patio', 'Garden Access'];

const List<String> BATHROOM_TYPES = ['Private Ensuite', 'Shared Bathroom', 'Private Bathroom', 'Accessible Bathroom'];
const List<String> PREMIUM_BATH_TYPES = ['Accessible Bathroom'];

const List<String> BATHROOM_FEATURES = [
  'Shower', 'Rain Shower', 'Bathtub', 'Jacuzzi', 'Bidet',
  'Hairdryer', 'Towels', 'Toiletries', 'Bathrobes', 'Slippers'
];
const List<String> PREMIUM_BATH_FEATURES = ['Rain Shower', 'Bathtub', 'Jacuzzi', 'Bidet', 'Bathrobes', 'Slippers'];

const Map<String, List<String>> AMENITIES_CATEGORIES = {
  'Climate & Comfort': ['Air Conditioning', 'Central Heating', 'Portable Fan', 'Fireplace', 'Soundproofing', 'Blackout Curtains'],
  'Entertainment': ['Smart TV', 'TV', 'Cable / Satellite', 'Netflix / Streaming', 'Gaming Console', 'DVD Player', 'Bluetooth Speaker'],
  'Connectivity': ['Free Wi-Fi', 'High-Speed Wi-Fi', 'Ethernet Port', 'Telephone', 'USB Charging Ports'],
  'Kitchen & Refreshments': ['Minibar', 'Refrigerator', 'Coffee Maker', 'Tea / Coffee Facilities', 'Electric Kettle', 'Microwave', 'Toaster', 'Full Kitchen'],
  'Work & Storage': ['Work Desk', 'Office Chair', 'Wardrobe', 'Safe', 'Laptop Safe', 'Iron & Ironing Board', 'Luggage Rack'],
  'Accessibility': ['Wheelchair Accessible', 'Accessible Entrance', 'Accessible Bathroom', 'Grab Bars', 'Lowered Fixtures', 'Roll-in Shower'],
  'Safety': ['Smoke Detector', 'Fire Extinguisher', 'Electronic Safe', 'Emergency Information']
};
const List<String> PREMIUM_AMENITIES = [
  'Central Heating', 'Fireplace', 'Soundproofing', 'Blackout Curtains',
  'Smart TV', 'Cable / Satellite', 'Netflix / Streaming', 'Gaming Console', 'DVD Player', 'Bluetooth Speaker',
  'High-Speed Wi-Fi', 'Ethernet Port', 'Telephone', 'USB Charging Ports',
  'Minibar', 'Coffee Maker', 'Microwave', 'Toaster', 'Full Kitchen',
  'Work Desk', 'Office Chair', 'Safe', 'Laptop Safe', 'Iron & Ironing Board',
  'Wheelchair Accessible', 'Accessible Entrance', 'Accessible Bathroom', 'Grab Bars', 'Lowered Fixtures', 'Roll-in Shower',
  'Electronic Safe', 'Emergency Information'
];

const List<String> HIGHLIGHT_OPTIONS = [
  'King Bed', 'Sea View', 'Private Balcony', 'Bathtub', 'High-Speed Wi-Fi',
  'Breakfast Available', 'Kitchenette', 'Pet Friendly', 'Soundproof', 'City Center View'
];

const List<String> CANCEL_POLICIES = [
  'Free Cancellation', 'Free Cancellation Until a Specified Time',
  'Partially Refundable', 'Non-Refundable', 'Custom Policy'
];
const List<String> PREMIUM_CANCEL = ['Free Cancellation Until a Specified Time', 'Partially Refundable', 'Custom Policy'];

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
  String _status = 'Published'; 

  // --- THEME COLOR PALETTE (Thick Modern Blue) ---
  final Color _primaryBlue = const Color(0xFF0055FF);
  final Color _lightBlueBg = const Color(0xFFF0F5FF);
  final Color _cardBorder = const Color(0xFFCCE0FF);

  // --- USER STATE ---
  String? _assignedHotelId;
  String? _assignedHotelName;
  String _userPlan = 'free';
  String? _selectedHotelId;

  // --- 1. ROOM TYPE INFORMATION ---
  final _roomTypeNameController = TextEditingController();
  String _roomCategory = 'Standard Room';
  final _headlineController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _descriptionController = TextEditingController();

  // --- 2. CAPACITY & BEDDING ---
  final _maxOccupancyController = TextEditingController(text: '2');
  final _adultsController = TextEditingController(text: '2');
  final _childrenController = TextEditingController(text: '0');
  final _infantsController = TextEditingController(text: '0');
  List<Map<String, dynamic>> _beds = [{'id': const Uuid().v4(), 'type': 'King', 'quantity': 1}];
  
  // --- 3. INVENTORY ---
  final _numberOfRoomsController = TextEditingController(text: '1');

  // --- 4. PRICING & RATES ---
  final _basePriceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  String _discountLabel = 'None';
  final _weekendPriceController = TextEditingController();
  String _currency = 'USD';
  final _minStayController = TextEditingController(text: '1');
  final _maxStayController = TextEditingController(text: '30');
  final _minAdvanceNoticeController = TextEditingController(text: '0');
  final _maxAdvanceBookingController = TextEditingController(text: '365');
  String _depositType = 'No deposit';
  final _depositAmountController = TextEditingController();

  // --- 5. TAXES & FEES ---
  final _taxTypeController = TextEditingController(text: 'VAT');
  final _taxRateController = TextEditingController();
  final _serviceFeeController = TextEditingController();
  final _tourismFeeController = TextEditingController();
  final _otherFeeController = TextEditingController();

  // --- 6. ROOM VIEWS & PHYSICAL ---
  final Set<String> _selectedViews = {};
  final Set<String> _selectedOutdoorSpaces = {};
  String _bathroomType = 'Private Ensuite';
  final Set<String> _selectedBathroomFeatures = {};

  // --- 7. AMENITIES ---
  final Set<String> _selectedAmenities = {};

  // --- 8. HIGHLIGHTS ---
  final Set<String> _selectedHighlights = {};

  // --- 9. PHOTOS & MEDIA ---
  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = [];
  final List<String> _imagesToRemove = [];
  final _videoUrlController = TextEditingController();
  final _tour360UrlController = TextEditingController();

  // --- 10. GUEST POLICIES ---
  String _smokingPolicy = 'Non-Smoking';
  String _petPolicy = 'Pets Not Allowed';
  String _childrenPolicy = 'Children Allowed';
  String _extraGuestsPolicy = 'Not Allowed';
  String _partyPolicy = 'Not Allowed';
  final _quietHoursController = TextEditingController();

  // --- 11. CANCELLATION & BOOKING ---
  String _cancellationPolicy = 'Free Cancellation';
  String _bookingMethod = 'Instant Booking';
  final _cancellationTermsController = TextEditingController();

  // --- 12. CHECK-IN & CHECK-OUT ---
  String _checkInType = 'Use Hotel Default';
  final _customCheckInController = TextEditingController();
  String _checkOutType = 'Use Hotel Default';
  final _customCheckOutController = TextEditingController();

  // --- 13. INTERNAL SETTINGS ---
  final _internalCodeController = TextEditingController();
  String _publicVisibility = 'Visible';

  bool get _isPro => PlanConfig.isPro(PlanConfig.parseTier(_userPlan));

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  @override
  void dispose() {
    _roomTypeNameController.dispose();
    _headlineController.dispose();
    _roomSizeController.dispose();
    _descriptionController.dispose();
    _maxOccupancyController.dispose();
    _adultsController.dispose();
    _childrenController.dispose();
    _infantsController.dispose();
    _numberOfRoomsController.dispose();
    _basePriceController.dispose();
    _discountPriceController.dispose();
    _weekendPriceController.dispose();
    _minStayController.dispose();
    _maxStayController.dispose();
    _minAdvanceNoticeController.dispose();
    _maxAdvanceBookingController.dispose();
    _depositAmountController.dispose();
    _taxTypeController.dispose();
    _taxRateController.dispose();
    _serviceFeeController.dispose();
    _tourismFeeController.dispose();
    _otherFeeController.dispose();
    _videoUrlController.dispose();
    _tour360UrlController.dispose();
    _quietHoursController.dispose();
    _cancellationTermsController.dispose();
    _customCheckInController.dispose();
    _customCheckOutController.dispose();
    _internalCodeController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    try {
      if (widget.hotelId != null) {
        _selectedHotelId = widget.hotelId;
        _assignedHotelId = widget.hotelId;
        if (widget.hotelName != null) _assignedHotelName = widget.hotelName;
      } else {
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
        _userPlan = widget.parentPlanTier;
        _assignedHotelName ??= "My Hotel";
      });
    }

    if (widget.isEditMode) await _loadRoomData();
    else if (mounted) setState(() => _isInitLoading = false);
  }

  Future<void> _loadRoomData() async {
    if (_selectedHotelId == null || widget.roomId == null) {
      setState(() => _isInitLoading = false);
      return;
    }

    try {
      final response = await HotelApiService().getRoomById(widget.roomId!);
      if (response.isSuccess && response.data != null && mounted) {
        final data = response.data!;
        
        _roomTypeNameController.text = data['roomTypeName'] ?? '';
        _roomCategory = data['roomCategory'] ?? 'Standard Room';
        _headlineController.text = data['headline'] ?? '';
        _roomSizeController.text = (data['roomSize'] ?? '').toString();
        _descriptionController.text = data['description'] ?? '';

        _maxOccupancyController.text = (data['maxOccupancy'] ?? 2).toString();
        _adultsController.text = (data['adults'] ?? 2).toString();
        _childrenController.text = (data['children'] ?? 0).toString();
        _infantsController.text = (data['infants'] ?? 0).toString();

        if (data['beds'] != null && data['beds'] is List) {
          _beds = List<Map<String, dynamic>>.from(data['beds']);
        }
        
        _numberOfRoomsController.text = (data['numberOfRooms'] ?? 1).toString();
        _status = data['inventoryStatus'] ?? data['status'] ?? 'Published';

        _basePriceController.text = (data['basePrice'] ?? data['pricePerNight'] ?? '').toString();
        _discountPriceController.text = data['discountPrice'] != null ? data['discountPrice'].toString() : '';
        _discountLabel = data['discountLabel'] ?? 'None';
        _weekendPriceController.text = data['weekendPrice'] != null ? data['weekendPrice'].toString() : '';
        _currency = data['currency'] ?? 'USD';

        _minStayController.text = (data['minStay'] ?? 1).toString();
        _maxStayController.text = (data['maxStay'] ?? 30).toString();
        _minAdvanceNoticeController.text = (data['minAdvanceNotice'] ?? 0).toString();
        _maxAdvanceBookingController.text = (data['maxAdvanceBooking'] ?? 365).toString();
        _depositType = data['depositType'] ?? 'No deposit';

        _taxTypeController.text = data['taxType'] ?? 'VAT';
        _taxRateController.text = (data['taxRate'] ?? '').toString();
        _serviceFeeController.text = (data['serviceFee'] ?? '').toString();
        _tourismFeeController.text = (data['tourismFee'] ?? '').toString();
        _otherFeeController.text = (data['otherFee'] ?? '').toString();

        if (data['views'] is List) _selectedViews.addAll(List<String>.from(data['views']));
        if (data['outdoorSpaces'] is List) _selectedOutdoorSpaces.addAll(List<String>.from(data['outdoorSpaces']));
        _bathroomType = data['bathroomType'] ?? 'Private Ensuite';
        if (data['bathroomFeatures'] is List) _selectedBathroomFeatures.addAll(List<String>.from(data['bathroomFeatures']));

        if (data['amenities'] is List) _selectedAmenities.addAll(List<String>.from(data['amenities']));
        if (data['highlights'] is List) _selectedHighlights.addAll(List<String>.from(data['highlights']));
        
        if (data['images'] is List) {
          _images = (data['images'] as List).where((item) => item is String && item.isNotEmpty).toList();
        }

        _videoUrlController.text = data['videoUrl'] ?? '';
        _tour360UrlController.text = data['tour360Url'] ?? '';

        if (data['policies'] is Map) {
          final p = data['policies'];
          _smokingPolicy = p['smoking'] ?? 'Non-Smoking';
          _petPolicy = p['pet'] ?? 'Pets Not Allowed';
          _childrenPolicy = p['children'] ?? 'Children Allowed';
          _extraGuestsPolicy = p['extraGuests'] ?? 'Not Allowed';
          _partyPolicy = p['party'] ?? 'Not Allowed';
          _quietHoursController.text = p['quietHours'] ?? '';
          _cancellationPolicy = p['cancellation'] ?? 'Free Cancellation';
          _cancellationTermsController.text = p['cancellationTerms'] ?? '';
          _bookingMethod = p['bookingMethod'] ?? 'Instant Booking';
        }

        _checkInType = data['checkInType'] ?? 'Use Hotel Default';
        _customCheckInController.text = data['customCheckIn'] ?? '';
        _checkOutType = data['checkOutType'] ?? 'Use Hotel Default';
        _customCheckOutController.text = data['customCheckOut'] ?? '';

        _internalCodeController.text = data['internalCode'] ?? '';
        _publicVisibility = data['publicVisibility'] ?? 'Visible';
      }
    } catch (e) {
      debugPrint("Error loading room: $e");
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  Future<void> _saveRoom({required String status}) async {
    if (!_formKey.currentState!.validate()) return;
    if (status == 'Published' && _images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please add at least 1 photo to publish.")));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final limits = PlanConfig.getLimits(PlanConfig.parseTier(widget.parentPlanTier));

      if (!widget.isEditMode) {
        final roomsResponse = await HotelApiService().getRooms(_selectedHotelId!);
        final roomsCount = roomsResponse.isSuccess && roomsResponse.data != null ? roomsResponse.data!.length : 0;
        if (roomsCount >= limits.maxActiveListings) {
          setState(() => _isLoading = false);
          _showUpgradeDialog("Room Limit Reached (${limits.maxActiveListings} Max)");
          return;
        }
      }

      if (_images.length > limits.maxImagesPerListing) {
        setState(() => _isLoading = false);
        _showUpgradeDialog("Image Limit Exceeded (${limits.maxImagesPerListing} Max)");
        return;
      }

      final String imageFolderId = widget.isEditMode ? widget.roomId! : const Uuid().v4();
      final List<String> imageUrls = await _uploadAndManageImages(imageFolderId);

      final roomData = {
        'roomTypeName': _roomTypeNameController.text.trim(),
        'roomCategory': _roomCategory,
        'headline': _isPro ? _headlineController.text.trim() : null,
        'roomSize': _roomSizeController.text.trim(),
        'description': _descriptionController.text.trim(),
        'maxOccupancy': int.tryParse(_maxOccupancyController.text) ?? 2,
        'adults': int.tryParse(_adultsController.text) ?? 2,
        'children': _isPro ? (int.tryParse(_childrenController.text) ?? 0) : 0,
        'infants': _isPro ? (int.tryParse(_infantsController.text) ?? 0) : 0,
        'beds': _beds,
        'numberOfRooms': int.tryParse(_numberOfRoomsController.text) ?? 1,
        'inventoryStatus': status,
        'status': status.toLowerCase(),
        'basePrice': double.tryParse(_basePriceController.text) ?? 0.0,
        'pricePerNight': double.tryParse(_basePriceController.text) ?? 0.0,
        'discountPrice': _isPro && _discountPriceController.text.isNotEmpty ? double.tryParse(_discountPriceController.text) : null,
        'discountLabel': _isPro ? _discountLabel : 'None',
        'weekendPrice': _isPro && _weekendPriceController.text.isNotEmpty ? double.tryParse(_weekendPriceController.text) : null,
        'currency': _currency,
        'minStay': _isPro ? (int.tryParse(_minStayController.text) ?? 1) : 1,
        'maxStay': _isPro ? (int.tryParse(_maxStayController.text) ?? 30) : 30,
        'minAdvanceNotice': _isPro ? (int.tryParse(_minAdvanceNoticeController.text) ?? 0) : 0,
        'maxAdvanceBooking': _isPro ? (int.tryParse(_maxAdvanceBookingController.text) ?? 365) : 365,
        'depositType': _isPro ? _depositType : 'No deposit',
        'taxType': _isPro ? _taxTypeController.text.trim() : null,
        'taxRate': _isPro ? (double.tryParse(_taxRateController.text) ?? 0.0) : 0.0,
        'serviceFee': _isPro ? (double.tryParse(_serviceFeeController.text) ?? 0.0) : 0.0,
        'tourismFee': _isPro ? (double.tryParse(_tourismFeeController.text) ?? 0.0) : 0.0,
        'otherFee': _isPro ? (double.tryParse(_otherFeeController.text) ?? 0.0) : 0.0,
        'views': _selectedViews.toList(),
        'outdoorSpaces': _selectedOutdoorSpaces.toList(),
        'bathroomType': _bathroomType,
        'bathroomFeatures': _selectedBathroomFeatures.toList(),
        'amenities': _selectedAmenities.toList(),
        'highlights': _isPro ? _selectedHighlights.toList() : [],
        'images': imageUrls,
        'videoUrl': _isPro ? _videoUrlController.text.trim() : null,
        'tour360Url': _isPro ? _tour360UrlController.text.trim() : null,
        'policies': {
          'smoking': _smokingPolicy,
          'pet': _petPolicy,
          'children': _childrenPolicy,
          'extraGuests': _extraGuestsPolicy,
          'party': _partyPolicy,
          'quietHours': _isPro ? _quietHoursController.text.trim() : null,
          'cancellation': _cancellationPolicy,
          'cancellationTerms': _isPro ? _cancellationTermsController.text.trim() : null,
          'bookingMethod': _bookingMethod,
        },
        'checkInType': _checkInType,
        'customCheckIn': _isPro ? _customCheckInController.text.trim() : null,
        'checkOutType': _checkOutType,
        'customCheckOut': _isPro ? _customCheckOutController.text.trim() : null,
        'internalCode': _isPro ? _internalCodeController.text.trim() : null,
        'publicVisibility': _publicVisibility,
        'planTier': widget.parentPlanTier,
        'planExpiryDate': widget.parentPlanExpiryDate,
      };

      ApiResponse response;
      if (!widget.isEditMode) {
        response = await HotelApiService().createRoom(_selectedHotelId!, roomData);
      } else {
        response = await HotelApiService().updateRoom(widget.roomId!, _selectedHotelId!, roomData);
      }

      if (!response.isSuccess) throw Exception(response.message);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Room successfully saved as $status!"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImages() async {
    final limits = PlanConfig.getLimits(PlanConfig.parseTier(widget.parentPlanTier));
    int remainingSlots = limits.maxImagesPerListing - _images.length;

    // FREEMIUM STRICT CHECK: Free users get max 1 image
    if (!_isPro && _images.length >= 1) {
      _showUpgradeDialog("Unlimited Photo Gallery (Free tier strictly limited to 1 photo)");
      return;
    }

    if (remainingSlots <= 0) {
      _showUpgradeDialog("Unlimited Photos (Limit Reached: ${limits.maxImagesPerListing})");
      return;
    }

    final List<XFile> pickedFiles = await _picker.pickMultiImage(imageQuality: 80);
    if (pickedFiles.isNotEmpty) {
      setState(() {
        if (!_isPro) {
          // Force single image for free user
          _images = [pickedFiles.first];
        } else if (_images.length + pickedFiles.length <= limits.maxImagesPerListing) {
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
        } catch (_) {}
      }
    }
    List<String> finalImageUrls = [];
    finalImageUrls.addAll(_images.whereType<String>());
    final newFiles = _images.whereType<XFile>().toList();

    for (var file in newFiles) {
      final ref = FirebaseStorage.instance.ref().child('room_images').child(_selectedHotelId!).child(roomId).child('${DateTime.now().millisecondsSinceEpoch}_${file.name}');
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: _primaryBlue,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.workspace_premium, color: Colors.amber, size: 60),
              const SizedBox(height: 16),
              Text("Unlock $feature", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text("Free plan members are limited to 1 room photo, basic amenities, and standard pricing. Upgrade to Pro for complete control and unlimited power.", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.blue[50], fontSize: 13)),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscriptionScreen(initialIsHotel: true)));
                },
                child: const Text("Upgrade to Pro Now", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              ),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Maybe Later", style: TextStyle(color: Colors.white70))),
            ],
          ),
        ),
      ),
    );
  }

  // --- UI BUILDERS (Thick Modern Blue Theme) ---

  Widget _buildProLockedField(String featureName, Widget child) {
    if (_isPro) return child;
    return Stack(
      children: [
        Opacity(opacity: 0.45, child: AbsorbPointer(child: child)),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showUpgradeDialog(featureName),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(8)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.lock, size: 12, color: Colors.black),
                SizedBox(width: 4),
                Text("PRO", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
              ],
            ),
          ),
        )
      ],
    );
  }

  Widget _buildThickCard(String number, String title, String subtitle, List<Widget> children, {bool isEntirelyLocked = false}) {
    Widget cardContent = Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cardBorder, width: 2.5),
        boxShadow: [
          BoxShadow(color: _primaryBlue.withOpacity(0.06), blurRadius: 24, offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: _lightBlueBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder, width: 2)),
                child: Center(child: Text(number, style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w900, color: _primaryBlue))),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(title, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.black87)),
                        if (isEntirelyLocked && !_isPro) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(8)),
                            child: const Text("PRO", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
                          ),
                        ]
                      ],
                    ),
                    Text(subtitle, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey[600])),
                  ],
                ),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider(height: 1, thickness: 1.5)),
          ...children,
        ],
      ),
    );

    if (isEntirelyLocked && !_isPro) {
      return Stack(
        children: [
          Opacity(opacity: 0.5, child: AbsorbPointer(child: cardContent)),
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showUpgradeDialog(title),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          )
        ],
      );
    }
    return cardContent;
  }

  Widget _buildTextField(TextEditingController controller, String label, {bool isNumber = false, int maxLines = 1, String? hint, String? prefixText}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(label.toUpperCase(), style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey[700], letterSpacing: 1)),
        ),
        TextFormField(
          controller: controller,
          keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          maxLines: maxLines,
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefixText,
            prefixStyle: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.black87),
            filled: true,
            fillColor: _lightBlueBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _cardBorder, width: 2)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _cardBorder, width: 2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _primaryBlue, width: 2.5)),
          ),
          validator: (v) {
            if (label.contains('*') && (v == null || v.trim().isEmpty)) return "Required field";
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDropdown(String label, String value, List<String> items, Function(String?) onChanged, {List<String>? premiumOptions}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(label.toUpperCase(), style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey[700], letterSpacing: 1)),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          decoration: BoxDecoration(color: _lightBlueBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder, width: 2)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: items.contains(value) ? value : items.first,
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: _primaryBlue),
              style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
              items: items.map((e) {
                bool isPrem = premiumOptions != null && premiumOptions.contains(e);
                return DropdownMenuItem(
                  value: e,
                  child: Row(
                    children: [
                      Text(e, style: TextStyle(color: (!_isPro && isPrem) ? Colors.grey[400] : Colors.black87)),
                      if (isPrem && !_isPro) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.lock, size: 14, color: Colors.amber)
                      ]
                    ],
                  )
                );
              }).toList(),
              onChanged: (v) {
                if (premiumOptions != null && premiumOptions.contains(v) && !_isPro) {
                  _showUpgradeDialog("Premium Option: $v");
                  return;
                }
                onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChipsSelector(String label, List<String> options, Set<String> selectedSet, {int? maxSelect, List<String>? premiumItems}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12, top: 8),
            child: Text(label.toUpperCase(), style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey[700], letterSpacing: 1)),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options.map((opt) {
            final isPrem = premiumItems != null && premiumItems.contains(opt);
            final isSelected = selectedSet.contains(opt);
            return GestureDetector(
              onTap: () {
                if (isPrem && !_isPro) {
                  _showUpgradeDialog(opt);
                  return;
                }
                setState(() {
                  if (isSelected) {
                    selectedSet.remove(opt);
                  } else {
                    if (maxSelect != null && selectedSet.length >= maxSelect) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("You can only select up to $maxSelect items.")));
                      return;
                    }
                    selectedSet.add(opt);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? _primaryBlue : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isSelected ? _primaryBlue : (isPrem && !_isPro ? Colors.grey[300]! : _cardBorder), width: 2),
                  boxShadow: isSelected ? [BoxShadow(color: _primaryBlue.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isPrem || _isPro || isSelected)
                      Icon(isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 18, color: isSelected ? Colors.white : Colors.grey[400]),
                    if (isPrem && !_isPro && !isSelected)
                      const Icon(Icons.lock, size: 16, color: Colors.amber),
                    const SizedBox(width: 8),
                    Text(opt, style: GoogleFonts.poppins(fontSize: 13, fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700, color: isSelected ? Colors.white : (isPrem && !_isPro ? Colors.grey[400] : Colors.black87))),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitLoading) return Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator(color: _primaryBlue)));

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(widget.isEditMode ? "Edit Room Type" : "Add Room Type", style: GoogleFonts.poppins(color: _primaryBlue, fontWeight: FontWeight.w900, fontSize: 22)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _primaryBlue),
        bottom: PreferredSize(preferredSize: const Size.fromHeight(2), child: Container(color: _cardBorder, height: 2)),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              
              // --- 1. ROOM TYPE INFORMATION ---
              _buildThickCard("1", "Room Type Information", "Identity and guest-facing details.", [
                Row(
                  children: [
                    Expanded(child: _buildTextField(_roomTypeNameController, "Room Type Name *", hint: "e.g. Deluxe King")),
                    const SizedBox(width: 16),
                    Expanded(child: _buildDropdown("Room Category *", _roomCategory, ROOM_CATEGORIES, (v) => setState(() => _roomCategory = v!))),
                  ],
                ),
                const SizedBox(height: 16),
                _buildProLockedField("Guest-Facing Headline", _buildTextField(_headlineController, "Guest-Facing Headline", hint: "Spacious king room with ocean views")),
                const SizedBox(height: 16),
                _buildTextField(_roomSizeController, "Room Size (m²)", isNumber: true, hint: "45"),
                const SizedBox(height: 16),
                _buildTextField(_descriptionController, "Room Description *", maxLines: 4, hint: "Describe the room atmosphere, bedding, and experience..."),
              ]),

              // --- 2. CAPACITY & BEDDING ---
              _buildThickCard("2", "Capacity & Bedding", "How many guests and beds fit?", [
                Row(
                  children: [
                    Expanded(child: _buildTextField(_maxOccupancyController, "Max Occ. *", isNumber: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildTextField(_adultsController, "Adults", isNumber: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildProLockedField("Children Capacity", _buildTextField(_childrenController, "Children", isNumber: true))),
                    const SizedBox(width: 10),
                    Expanded(child: _buildProLockedField("Infant Capacity", _buildTextField(_infantsController, "Infants", isNumber: true))),
                  ],
                ),
                const SizedBox(height: 24),
                Text("BED CONFIGURATION", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey[700], letterSpacing: 1)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: _lightBlueBg, borderRadius: BorderRadius.circular(20), border: Border.all(color: _cardBorder, width: 2)),
                  child: Column(
                    children: [
                      ..._beds.asMap().entries.map((entry) {
                        int idx = entry.key;
                        Map bed = entry.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Expanded(flex: 2, child: _buildDropdown("", bed['type'], BED_TYPES, (v) => setState(() => _beds[idx]['type'] = v!), premiumOptions: PREMIUM_BEDS)),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 1,
                                child: Container(
                                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder, width: 2)),
                                  child: TextFormField(
                                    initialValue: bed['quantity'].toString(),
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.w900),
                                    decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 16)),
                                    onChanged: (v) => _beds[idx]['quantity'] = int.tryParse(v) ?? 1,
                                  ),
                                ),
                              ),
                              if (_beds.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete_rounded, color: Colors.redAccent),
                                  onPressed: () => setState(() => _beds.removeAt(idx)),
                                )
                            ],
                          ),
                        );
                      }),
                      GestureDetector(
                        onTap: () {
                          if (!_isPro) {
                            _showUpgradeDialog("Multiple Bed Configuration");
                            return;
                          }
                          setState(() => _beds.add({'id': const Uuid().v4(), 'type': 'Single', 'quantity': 1}));
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_circle_outline, color: _isPro ? _primaryBlue : Colors.grey),
                            const SizedBox(width: 8),
                            Text("Add Bed", style: GoogleFonts.poppins(color: _isPro ? _primaryBlue : Colors.grey, fontWeight: FontWeight.w900)),
                            if (!_isPro) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.lock, size: 14, color: Colors.amber)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ]),

              // --- 3. INVENTORY ---
              _buildThickCard("3", "Inventory", "Physical room mapping.", [
                _buildTextField(_numberOfRoomsController, "Total Units (Rooms) *", isNumber: true, hint: "e.g. 10"),
              ]),

              // --- 4. PRICING & RATES ---
              _buildThickCard("4", "Pricing & Rates", "Standard pricing, discounts, and booking windows.", [
                Row(
                  children: [
                    Expanded(child: _buildTextField(_basePriceController, "Base Price / Night *", isNumber: true, prefixText: "\$ ")),
                    const SizedBox(width: 16),
                    Expanded(child: _buildDropdown("Currency", _currency, ['USD', 'EUR', 'SOS'], (v) => setState(() => _currency = v!))),
                  ],
                ),
                const SizedBox(height: 16),
                _buildProLockedField("Discounts & Weekend Rates", Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildTextField(_discountPriceController, "Discounted Price", isNumber: true, prefixText: "\$ ")),
                        const SizedBox(width: 16),
                        Expanded(child: _buildDropdown("Discount Label", _discountLabel, DISCOUNT_LABELS, (v) => setState(() => _discountLabel = v!))),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildTextField(_weekendPriceController, "Weekend Price", isNumber: true, prefixText: "\$ ")),
                        const SizedBox(width: 16),
                        Expanded(child: Container()), // Spacer
                      ],
                    ),
                  ],
                )),
                const SizedBox(height: 16),
                _buildProLockedField("Advanced Booking Rules", Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildTextField(_minStayController, "Min Stay", isNumber: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildTextField(_maxStayController, "Max Stay", isNumber: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildTextField(_minAdvanceNoticeController, "Min Notice", isNumber: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildTextField(_maxAdvanceBookingController, "Max Advance", isNumber: true)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(flex: 2, child: _buildDropdown("Deposit Requirement", _depositType, DEPOSIT_TYPES, (v) => setState(() => _depositType = v!))),
                        if (_depositType != 'No deposit') ...[
                          const SizedBox(width: 16),
                          Expanded(flex: 1, child: _buildTextField(_depositAmountController, "Deposit Amount", isNumber: true)),
                        ]
                      ],
                    ),
                  ],
                )),
              ]),

              // --- 5. TAXES & FEES ---
              _buildThickCard("5", "Taxes & Additional Fees", "Break down additional guest fees.", [
                Row(
                  children: [
                    Expanded(child: _buildTextField(_taxTypeController, "Tax Type (e.g. VAT)")),
                    const SizedBox(width: 12),
                    Expanded(child: _buildTextField(_taxRateController, "Tax Rate (%)", isNumber: true)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildTextField(_serviceFeeController, "Service Fee (\$)", isNumber: true)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildTextField(_tourismFeeController, "Tourism Fee (\$)", isNumber: true)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildTextField(_otherFeeController, "Other Fee (\$)", isNumber: true)),
                  ],
                ),
              ], isEntirelyLocked: true),

              // --- 6. ROOM VIEWS & PHYSICAL ---
              _buildThickCard("6", "Physical Features & Views", "What makes this room structurally unique?", [
                _buildChipsSelector("Room Views", ROOM_VIEWS, _selectedViews, premiumItems: PREMIUM_VIEWS),
                const SizedBox(height: 24),
                _buildChipsSelector("Outdoor Space", OUTDOOR_SPACES, _selectedOutdoorSpaces, premiumItems: PREMIUM_OUTDOOR),
                const SizedBox(height: 24),
                _buildDropdown("Bathroom Type", _bathroomType, BATHROOM_TYPES, (v) => setState(() => _bathroomType = v!), premiumOptions: PREMIUM_BATH_TYPES),
                const SizedBox(height: 16),
                _buildChipsSelector("Bathroom Features", BATHROOM_FEATURES, _selectedBathroomFeatures, premiumItems: PREMIUM_BATH_FEATURES),
              ]),

              // --- 7. AMENITIES ---
              _buildThickCard("7", "Amenities & Features", "Everything equipped inside the room.", [
                ...AMENITIES_CATEGORIES.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: _buildChipsSelector(entry.key, entry.value, _selectedAmenities, premiumItems: PREMIUM_AMENITIES),
                  );
                }),
              ]),

              // --- 8. GUEST HIGHLIGHTS ---
              _buildThickCard("8", "Guest Highlights", "Select up to 6 key features for your booking card.", [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.amber.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.amber.withOpacity(0.4), width: 2)),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Selected: ${_selectedHighlights.length} / 6", style: GoogleFonts.poppins(color: Colors.amber[900], fontWeight: FontWeight.w900)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildChipsSelector("", HIGHLIGHT_OPTIONS, _selectedHighlights, maxSelect: 6, premiumItems: HIGHLIGHT_OPTIONS),
                    ],
                  ),
                )
              ], isEntirelyLocked: true),

              // --- 9. PHOTOS & MEDIA ---
              _buildThickCard("9", "Photos & Media", "Upload room photos (Free: Max 1 image, Pro: Unlimited).", [
                if (_images.isNotEmpty)
                  SizedBox(
                    height: 140,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _images.length,
                      itemBuilder: (ctx, i) {
                        final image = _images[i];
                        return Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Stack(
                            children: [
                              Container(
                                width: 140,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: _cardBorder, width: 2.5),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: image is XFile
                                      ? Image.file(File(image.path), fit: BoxFit.cover)
                                      : CachedNetworkImage(imageUrl: image, fit: BoxFit.cover),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () => _removeImage(i),
                                  child: CircleAvatar(backgroundColor: Colors.white, radius: 14, child: Icon(Icons.close_rounded, size: 18, color: Colors.red[700])),
                                ),
                              )
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _pickImages,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: _lightBlueBg,
                      border: Border.all(color: _primaryBlue, width: 2.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.add_photo_alternate_rounded, size: 40, color: _primaryBlue),
                        const SizedBox(height: 8),
                        Text(_isPro ? "Add Photos (Unlimited Pro)" : "Add Photo (Free Plan: 1 Max)", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: _primaryBlue)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildProLockedField("Video Walkthrough", _buildTextField(
                  _videoUrlController, 
                  "Video Walkthrough URL", 
                  hint: "https://youtube.com/..."
                )),
                const SizedBox(height: 16),
                _buildProLockedField("360 Virtual Tour", _buildTextField(
                  _tour360UrlController, 
                  "360° Virtual Tour URL", 
                  hint: "https://matterport.com/..."
                )),
              ]),

              // --- 10. GUEST POLICIES ---
              _buildThickCard("10", "Guest Policies", "Rules and boundaries for guests.", [
                Row(
                  children: [
                    Expanded(child: _buildDropdown("Smoking", _smokingPolicy, ['Non-Smoking', 'Smoking Allowed', 'Smoking Area Only'], (v) => setState(() => _smokingPolicy = v!), premiumOptions: ['Smoking Area Only'])),
                    const SizedBox(width: 12),
                    Expanded(child: _buildDropdown("Pets", _petPolicy, ['Pets Not Allowed', 'Pets Allowed', 'Pets Allowed With Fee'], (v) => setState(() => _petPolicy = v!), premiumOptions: ['Pets Allowed', 'Pets Allowed With Fee'])),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildDropdown("Children", _childrenPolicy, ['Children Allowed', 'Children Not Allowed'], (v) => setState(() => _childrenPolicy = v!), premiumOptions: ['Children Not Allowed'])),
                    const SizedBox(width: 12),
                    Expanded(child: _buildDropdown("Extra Guests", _extraGuestsPolicy, ['Allowed', 'Not Allowed'], (v) => setState(() => _extraGuestsPolicy = v!), premiumOptions: ['Allowed'])),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildDropdown("Parties", _partyPolicy, ['Not Allowed', 'Allowed With Approval'], (v) => setState(() => _partyPolicy = v!), premiumOptions: ['Allowed With Approval'])),
                    const SizedBox(width: 12),
                    Expanded(child: _buildProLockedField("Quiet Hours", _buildTextField(_quietHoursController, "Quiet Hours", hint: "e.g. 10 PM - 7 AM"))),
                  ],
                ),
              ]),

              // --- 11. CANCELLATION & BOOKING ---
              _buildThickCard("11", "Cancellation & Booking Policy", "How bookings are confirmed and cancelled.", [
                Row(
                  children: [
                    Expanded(child: _buildDropdown("Cancellation Policy *", _cancellationPolicy, CANCEL_POLICIES, (v) => setState(() => _cancellationPolicy = v!), premiumOptions: PREMIUM_CANCEL)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildDropdown("Booking Method", _bookingMethod, ['Instant Booking', 'Booking Request / Hotel Approval'], (v) => setState(() => _bookingMethod = v!), premiumOptions: ['Booking Request / Hotel Approval'])),
                  ],
                ),
                const SizedBox(height: 16),
                _buildProLockedField("Cancellation Terms", _buildTextField(_cancellationTermsController, "Cancellation Terms Details", maxLines: 2, hint: "Free cancellation up to 24 hours before check-in...")),
              ]),

              // --- 12. CHECK-IN & STAY RULES ---
              _buildThickCard("12", "Check-In & Check-Out Rules", "Overrides for hotel defaults.", [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          _buildDropdown("Check-In Time", _checkInType, ['Use Hotel Default', 'Custom'], (v) => setState(() => _checkInType = v!), premiumOptions: ['Custom']),
                          if (_checkInType == 'Custom') ...[
                            const SizedBox(height: 8),
                            _buildTextField(_customCheckInController, "Custom Check-In"),
                          ]
                        ],
                      )
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          _buildDropdown("Check-Out Time", _checkOutType, ['Use Hotel Default', 'Custom'], (v) => setState(() => _checkOutType = v!), premiumOptions: ['Custom']),
                          if (_checkOutType == 'Custom') ...[
                            const SizedBox(height: 8),
                            _buildTextField(_customCheckOutController, "Custom Check-Out"),
                          ]
                        ],
                      )
                    ),
                  ],
                ),
              ]),

              // --- 13. INTERNAL SETTINGS ---
              _buildThickCard("13", "Internal Settings", "Hidden from public guests.", [
                Row(
                  children: [
                    Expanded(child: _buildProLockedField("Internal SKU Code", _buildTextField(_internalCodeController, "Internal SKU Code", hint: "DLX-KING"))),
                    const SizedBox(width: 16),
                    Expanded(child: _buildDropdown("Visibility", _publicVisibility, ['Visible', 'Hidden'], (v) => setState(() => _publicVisibility = v!))),
                  ],
                ),
              ]),
              
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
      
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _cardBorder, width: 2.5),
          boxShadow: [BoxShadow(color: _primaryBlue.withOpacity(0.2), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: TextButton(
                onPressed: _isLoading ? null : () => _saveRoom(status: 'Draft'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: _cardBorder, width: 2)),
                ),
                child: Text("Save Draft", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, color: Colors.grey[800])),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _isLoading ? null : () => _saveRoom(status: 'Published'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _isLoading 
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                    : Text("Publish Room Type", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
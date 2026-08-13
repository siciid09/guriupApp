import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/common/widgets/map_picker_screen.dart';

class EditPropertyScreen extends StatefulWidget {
  final Property property;
  const EditPropertyScreen({super.key, required this.property});

  @override
  State<EditPropertyScreen> createState() => _EditPropertyScreenState();
}

class _EditPropertyScreenState extends State<EditPropertyScreen> {
  final _formKey = GlobalKey<FormState>();

  // --- CONTROLLERS FOR ALL POSSIBLE FIELDS ---
  // Core Details
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _keywordsController = TextEditingController();

  // Location
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _gpsController = TextEditingController();

  LatLng? _selectedCoordinates;

  // Universal Features
  final _sizeController = TextEditingController();
  final _bedroomsController = TextEditingController();
  final _bathroomsController = TextEditingController();

  // Commercial / Specific Features
  final _workspaceAreaController = TextEditingController();
  final _roadAccessController = TextEditingController();
  final _seatingCapacityController = TextEditingController();
  final _shopCountController = TextEditingController();
  final _floorCountController = TextEditingController();
  final _floorLevelController = TextEditingController();

  // State for dropdowns and switches
  String? _selectedType;
  bool _isForSale = true;
  bool _isFeatured = false;
  bool _hasDiscount = false;

  // --- State for all boolean features ---
  bool _hasGate = false;
  bool _isFurnished = false;
  bool _hasBalcony = false;
  bool _hasGarden = false;
  bool _hasPool = false;
  bool _isSingleFloor = false;
  bool _hasPorch = false;
  bool _hasKitchenette = false;
  bool _hasMeetingRoom = false;
  bool _hasInternet = false;
  bool _hasParking = false;
  bool _hasFence = false;
  bool _hasShopfront = false;
  bool _hasStorage = false;
  bool _hasRestroom = false;
  bool _hasStage = false;
  bool _hasAirConditioning = false;
  bool _hasFoodCourt = false;
  bool _hasSecurity = false;
  bool _hasElevators = false;

  // Image Management
  final List<String> _existingImageUrls = [];
  final List<XFile> _newlySelectedImages = [];
  final List<String> _imagesToRemove = [];
  final ImagePicker _picker = ImagePicker();

  bool _isSaving = false;

  // --- NEW: Role management state ---
  bool _isAgentAdmin = false;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
    _populateFormFields();
  }

  @override
  void dispose() {
    // Dispose all controllers
    _titleController.dispose();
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
    _workspaceAreaController.dispose();
    _roadAccessController.dispose();
    _seatingCapacityController.dispose();
    _shopCountController.dispose();
    _floorCountController.dispose();
    _floorLevelController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingRole = false);
      return;
    }
    try {
      // ✅ Fetch Agent details via Supabase API
      final agentData = await ApiService.getAgent(user.uid);
      if (mounted && agentData != null) {
        final plan = (agentData['planTier'] ?? 'free').toString().toLowerCase();
        final role = agentData['role'] ?? 'agent';
        setState(() {
          _isAgentAdmin = (role == 'admin' || role == 'sadmin' || plan == 'admin');
        });
      }
    } catch (e) {
      print("Error fetching user role: $e");
    } finally {
      if (mounted) setState(() => _isLoadingRole = false);
    }
  }

  void _populateFormFields() {
    final p = widget.property;

    // Populate controllers
    _titleController.text = p.title;
    _descriptionController.text = p.description;
    _priceController.text = p.price.toString();
    _discountPriceController.text = p.discountPrice.toString();
    _keywordsController.text = p.keywords.join(', ');

    _cityController.text = p.city;
    _areaController.text = p.area;

    // --- FIX: Correctly access GPS data from the Property model ---
    _selectedCoordinates =
        p.coordinates; // Use the helpful getter from the model
    // Get the raw string from the location map, providing a default empty string
    final rawGpsString = p.location['gpsCoordinates'] as String? ?? '';

    // Populate the text controller. If the getter successfully parsed coordinates, format them.
    // Otherwise, just use the raw string from the database.
    if (_selectedCoordinates != null) {
      _gpsController.text =
          '${_selectedCoordinates!.latitude.toStringAsFixed(6)}, ${_selectedCoordinates!.longitude.toStringAsFixed(6)}';
    } else {
      _gpsController.text = rawGpsString;
    }

    // Populate specific feature controllers
    _sizeController.text = p.size.toString();
    _bedroomsController.text = p.bedrooms.toString();
    _bathroomsController.text = p.bathrooms.toString();
    _workspaceAreaController.text = p.workspaceArea.toString();
    _roadAccessController.text = p.roadAccess;
    _seatingCapacityController.text = p.seatingCapacity.toString();
    _shopCountController.text = p.shopCount.toString();
    _floorCountController.text = p.floorCount.toString();
    _floorLevelController.text = p.floorLevel.toString();

    // Populate dropdown and switches
    _selectedType = p.type;
    _isForSale = p.isForSale;
    _isFeatured = p.isFeatured;
    _hasDiscount = p.hasDiscount;

    // Populate all boolean features
    _hasGate = p.hasGate;
    _isFurnished = p.isFurnished;
    _hasBalcony = p.hasBalcony;
    _hasGarden = p.hasGarden;
    _hasPool = p.hasPool;
    _isSingleFloor = p.isSingleFloor;
    _hasPorch = p.hasPorch;
    _hasKitchenette = p.hasKitchenette;
    _hasMeetingRoom = p.hasMeetingRoom;
    _hasInternet = p.hasInternet;
    _hasParking = p.hasParking;
    _hasFence = p.hasFence;
    _hasShopfront = p.hasShopfront;
    _hasStorage = p.hasStorage;
    _hasRestroom = p.hasRestroom;
    _hasStage = p.hasStage;
    _hasAirConditioning = p.hasAirConditioning;
    _hasFoodCourt = p.hasFoodCourt;
    _hasSecurity = p.hasSecurity;
    _hasElevators = p.hasElevators;

    _existingImageUrls.addAll(p.images);
  }

  Future<void> _openMapPicker() async {
    FocusScope.of(context).unfocus();
    final LatLng? result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (context) =>
            MapPickerScreen(initialLocation: _selectedCoordinates),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedCoordinates = result;
        _gpsController.text =
            '${result.latitude.toStringAsFixed(6)}, ${result.longitude.toStringAsFixed(6)}';
      });
    }
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 85,
      );
      if (pickedFiles.isNotEmpty) {
        setState(() => _newlySelectedImages.addAll(pickedFiles));
      }
    } catch (e) {
      _showSnackBar('Error picking images: $e');
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Please fill all required fields.');
      return;
    }
    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("User not logged in");
      }

      // 1. Handle image deletions from Firebase Storage (Kept as requested)
      for (final imageUrl in _imagesToRemove) {
        try {
          await FirebaseStorage.instance.refFromURL(imageUrl).delete();
        } catch (e) {
          print("Could not delete image $imageUrl: $e");
        }
      }

      // 2. Handle new image uploads to Firebase Storage (Kept as requested)
      final List<String> newlyUploadedUrls = [];
      for (final imageFile in _newlySelectedImages) {
        final Uint8List fileBytes = await imageFile.readAsBytes();
        final String fileName =
            'prop_${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}';
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_images')
            .child(fileName);
        await ref.putData(fileBytes);
        final url = await ref.getDownloadURL();
        newlyUploadedUrls.add(url);
      }

      final List<String> finalImageUrls = [
        ..._existingImageUrls.where((url) => !_imagesToRemove.contains(url)),
        ...newlyUploadedUrls,
      ];

      final keywords = _keywordsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      final String gpsCoordinatesString = _gpsController.text.trim();

      // 3. Build Update Payload for Next.js PATCH API
      final propertyData = {
        'id': widget.property.id, // Property target ID
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': num.tryParse(_priceController.text) ?? 0,
        'type': _selectedType,
        'isForSale': _isForSale,
        'featured': _isAgentAdmin ? _isFeatured : false,
        'images': finalImageUrls,
        'searchKeywords': keywords,
        'hasDiscount': _hasDiscount,
        'discountPrice': num.tryParse(_discountPriceController.text) ?? 0,
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'gpsCoordinates': gpsCoordinatesString,
        },
        'features': {
          'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
          'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
          'size': num.tryParse(_sizeController.text) ?? 0,
          'hasGate': _hasGate,
          'isFurnished': _isFurnished,
          'floorLevel': int.tryParse(_floorLevelController.text) ?? 0,
          'hasBalcony': _hasBalcony,
          'hasGarden': _hasGarden,
          'hasPool': _hasPool,
          'isSingleFloor': _isSingleFloor,
          'hasPorch': _hasPorch,
          'hasKitchenette': _hasKitchenette,
          'workspaceArea': num.tryParse(_workspaceAreaController.text) ?? 0,
          'hasMeetingRoom': _hasMeetingRoom,
          'hasInternet': _hasInternet,
          'hasParking': _hasParking,
          'hasFence': _hasFence,
          'roadAccess': _roadAccessController.text.trim(),
          'hasShopfront': _hasShopfront,
          'hasStorage': _hasStorage,
          'hasRestroom': _hasRestroom,
          'hasStage': _hasStage,
          'seatingCapacity': int.tryParse(_seatingCapacityController.text) ?? 0,
          'hasAirConditioning': _hasAirConditioning,
          'shopCount': int.tryParse(_shopCountController.text) ?? 0,
          'hasFoodCourt': _hasFoodCourt,
          'hasSecurity': _hasSecurity,
          'floorCount': int.tryParse(_floorCountController.text) ?? 0,
          'hasElevators': _hasElevators,
        },
      };

      // 4. Get Auth Token & Send PATCH Request to Next.js API
      final idToken = await user.getIdToken();
      final response = await http.patch(
        Uri.parse('${ApiService.baseUrl}/properties'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(propertyData),
      );

      final responseBody = jsonDecode(response.body);

      if (response.statusCode == 200) {
        _showSnackBar('Property updated successfully!', isError: false);
        if (mounted) Navigator.of(context).pop();
      } else {
        throw Exception(responseBody['error'] ?? 'Server failed to update property');
      }
    } catch (e) {
      _showSnackBar('An error occurred during save: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Property"),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: _isSaving
                ? const CircularProgressIndicator(color: Colors.white)
                : IconButton(
                    icon: const Icon(Icons.save_outlined),
                    onPressed: _saveChanges,
                    tooltip: "Save Changes",
                  ),
          ),
        ],
      ),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Property Details",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            _buildTextFormField(
              controller: _titleController,
              label: "Property Title",
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _descriptionController,
              label: "Description",
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedType,
              decoration: const InputDecoration(
                labelText: "Property Type",
                border: OutlineInputBorder(),
              ),
              items:
                  [
                        'House',
                        'Apartment',
                        'Villa',
                        'Bungalow',
                        'Office',
                        'Land',
                        'Studio',
                        'Business',
                        'Hall',
                        'Mall',
                        'Building',
                      ]
                      .map(
                        (label) =>
                            DropdownMenuItem(child: Text(label), value: label),
                      )
                      .toList(),
              onChanged: (value) => setState(() => _selectedType = value!),
              validator: (value) =>
                  value == null ? 'Please select a type' : null,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _priceController,
              label: "Price (\$)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 24),

            Text("Location", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _cityController,
                    label: "City",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _areaController,
                    label: "Area",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _gpsController,
              decoration: InputDecoration(
                labelText: "GPS Coordinates (lat, lng)",
                hintText: "Tap button to select on map",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openMapPicker,
              icon: const Icon(Icons.map_outlined),
              label: const Text("Select on Map"),
            ),
            const SizedBox(height: 24),

            Text("Features", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            _buildDynamicFeatureFields(),
            const SizedBox(height: 24),

            Text("Images", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            _buildImagePreviews(),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text("Add More Images"),
            ),
            const SizedBox(height: 24),

            Text(
              "Searchability & Status",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _keywordsController,
              label: "Keywords (comma separated)",
            ),
            const SizedBox(height: 16),

            SwitchListTile(
              title: const Text('Enable Discount'),
              subtitle: const Text('Shows a reduced price for this property.'),
              value: _hasDiscount,
              onChanged: (val) => setState(() => _hasDiscount = val),
              activeColor: Theme.of(context).primaryColor,
            ),
            if (_hasDiscount) ...[
              const SizedBox(height: 16),
              _buildTextFormField(
                controller: _discountPriceController,
                label: "Discount Price (\$)",
                keyboardType: TextInputType.number,
              ),
            ],

            if (_isLoadingRole)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_isAgentAdmin)
              SwitchListTile(
                title: const Text('Mark as Featured'),
                subtitle: const Text('Only admins can see this option.'),
                value: _isFeatured,
                onChanged: (val) => setState(() => _isFeatured = val),
              ),

            const SizedBox(height: 8),
            SwitchListTile(
              title: Text(_isForSale ? 'Status: For Sale' : 'Status: For Rent'),
              value: _isForSale,
              onChanged: (val) => setState(() => _isForSale = val),
              activeColor: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicFeatureFields() {
    switch (_selectedType) {
      case 'House':
      case 'Villa':
      case 'Bungalow':
      case 'Studio':
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Is Furnished?",
              value: _isFurnished,
              onChanged: (val) => setState(() => _isFurnished = val ?? false),
            ),
            if (_selectedType == 'House' || _selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Gate?",
                value: _hasGate,
                onChanged: (val) => setState(() => _hasGate = val ?? false),
              ),
            if (_selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Pool?",
                value: _hasPool,
                onChanged: (val) => setState(() => _hasPool = val ?? false),
              ),
            if (_selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Garden?",
                value: _hasGarden,
                onChanged: (val) => setState(() => _hasGarden = val ?? false),
              ),
            if (_selectedType == 'Bungalow')
              _buildCheckbox(
                title: "Has Porch?",
                value: _hasPorch,
                onChanged: (val) => setState(() => _hasPorch = val ?? false),
              ),
            if (_selectedType == 'Studio')
              _buildCheckbox(
                title: "Has Kitchenette?",
                value: _hasKitchenette,
                onChanged: (val) =>
                    setState(() => _hasKitchenette = val ?? false),
              ),
            if (_selectedType == 'Studio')
              _buildCheckbox(
                title: "Has Balcony?",
                value: _hasBalcony,
                onChanged: (val) => setState(() => _hasBalcony = val ?? false),
              ),
          ],
        );
      case 'Apartment':
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _floorLevelController,
              label: "Floor Level",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Has Balcony?",
              value: _hasBalcony,
              onChanged: (val) => setState(() => _hasBalcony = val ?? false),
            ),
          ],
        );
      case 'Office':
      case 'Business':
        return Column(
          children: [
            _buildTextFormField(
              controller: _workspaceAreaController,
              label: "Workspace Area (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Meeting Room?",
              value: _hasMeetingRoom,
              onChanged: (val) =>
                  setState(() => _hasMeetingRoom = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Internet?",
              value: _hasInternet,
              onChanged: (val) => setState(() => _hasInternet = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Shopfront?",
                value: _hasShopfront,
                onChanged: (val) =>
                    setState(() => _hasShopfront = val ?? false),
              ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Storage?",
                value: _hasStorage,
                onChanged: (val) => setState(() => _hasStorage = val ?? false),
              ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Restroom?",
                value: _hasRestroom,
                onChanged: (val) => setState(() => _hasRestroom = val ?? false),
              ),
          ],
        );
      case 'Land':
        return Column(
          children: [
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _roadAccessController,
              label: "Road Access",
            ),
            _buildCheckbox(
              title: "Is Fenced?",
              value: _hasFence,
              onChanged: (val) => setState(() => _hasFence = val ?? false),
            ),
          ],
        );
      case 'Hall':
        return Column(
          children: [
            _buildTextFormField(
              controller: _seatingCapacityController,
              label: "Seating Capacity",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Stage/Podium?",
              value: _hasStage,
              onChanged: (val) => setState(() => _hasStage = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Air Conditioning?",
              value: _hasAirConditioning,
              onChanged: (val) =>
                  setState(() => _hasAirConditioning = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
          ],
        );
      case 'Mall':
      case 'Building':
        return Column(
          children: [
            _buildTextFormField(
              controller: _floorCountController,
              label: "Number of Floors",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            if (_selectedType == 'Mall')
              _buildTextFormField(
                controller: _shopCountController,
                label: "Number of Shops",
                keyboardType: TextInputType.number,
              ),
            if (_selectedType == 'Mall') const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Elevators?",
              value: _hasElevators,
              onChanged: (val) => setState(() => _hasElevators = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Security?",
              value: _hasSecurity,
              onChanged: (val) => setState(() => _hasSecurity = val ?? false),
            ),
            if (_selectedType == 'Mall')
              _buildCheckbox(
                title: "Has Food Court?",
                value: _hasFoodCourt,
                onChanged: (val) =>
                    setState(() => _hasFoodCourt = val ?? false),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) =>
          (value == null || value.isEmpty) ? 'Please enter a $label' : null,
    );
  }

  Widget _buildCheckbox({
    required String title,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      activeColor: Theme.of(context).primaryColor,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildImagePreviews() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _existingImageUrls.length + _newlySelectedImages.length,
      itemBuilder: (context, index) {
        Widget imageWidget;
        VoidCallback onRemove;
        if (index < _existingImageUrls.length) {
          final imageUrl = _existingImageUrls[index];
          imageWidget = CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            placeholder: (context, url) =>
                const Center(child: CircularProgressIndicator()),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          );
          onRemove = () {
            setState(() {
              _imagesToRemove.add(imageUrl);
              _existingImageUrls.removeAt(index);
            });
          };
        } else {
          final imageIndex = index - _existingImageUrls.length;
          final imageFile = _newlySelectedImages[imageIndex];
          imageWidget = Image.file(File(imageFile.path), fit: BoxFit.cover);
          onRemove = () {
            setState(() {
              _newlySelectedImages.removeAt(imageIndex);
            });
          };
        }
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: imageWidget,
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

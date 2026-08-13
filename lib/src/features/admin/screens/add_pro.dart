// lib/src/features/admin/screens/add_pro.dart

import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/common/widgets/map_picker_screen.dart'; // Assuming this is the correct path

class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({super.key});

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();

  // --- CONTROLLERS ---
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _keywordsController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _gpsController = TextEditingController();
  final _sizeController = TextEditingController();
  final _bedroomsController = TextEditingController();
  final _bathroomsController = TextEditingController();
  final _floorLevelController = TextEditingController();
  final _seatingCapacityController = TextEditingController();
  final _shopCountController = TextEditingController();
  final _floorCountController = TextEditingController();
  final _workspaceAreaController = TextEditingController();

  // --- STATE VARIABLES ---
  String _selectedType = 'House';
  bool _isForSale = true;
  bool _isFeatured = false;
  bool _hasDiscount = false;
  bool _isArchived = false;

  // Features Booleans
  bool _isFurnished = false;
  bool _hasBalcony = false;
  bool _hasGarden = false;
  bool _hasPool = false;
  bool _isSingleFloor = false;
  bool _hasPorch = false;
  bool _hasKitchenette = false;
  bool _hasGate = false;
  bool _waterAvailable = false;
  bool _hasMeetingRoom = false;
  bool _hasInternet = false;
  bool _hasParking = false;
  String _roadAccess = 'Paved';
  bool _hasFence = false;
  bool _hasShopfront = false;
  bool _hasStorage = false;
  bool _hasRestroom = false;
  bool _hasStage = false;
  bool _hasAirConditioning = false;
  bool _hasFoodCourt = false;
  bool _hasSecurity = false;
  bool _hasElevators = false;

  final List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  bool _isSaving = false;
  LatLng? _selectedCoordinates;

  @override
  void dispose() {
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
    _floorLevelController.dispose();
    _seatingCapacityController.dispose();
    _shopCountController.dispose();
    _floorCountController.dispose();
    _workspaceAreaController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> pickedFiles =
          await _picker.pickMultiImage(imageQuality: 80, limit: 15);
      if (pickedFiles.isNotEmpty) {
        setState(() => _selectedImages.addAll(pickedFiles));
      }
    } catch (e) {
      _showSnackBar('Error picking images: $e');
    }
  }

  Future<void> _openMapPicker() async {
    FocusScope.of(context).unfocus();
    final LatLng? selectedLocation = await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const MapPickerScreen()),
    );
    if (selectedLocation != null) {
      setState(() {
        _selectedCoordinates = selectedLocation;
        _gpsController.text =
            '${selectedLocation.latitude.toStringAsFixed(6)}, ${selectedLocation.longitude.toStringAsFixed(6)}';
      });
    }
  }

  Future<void> _addProperty() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Please fill all required fields correctly.');
      return;
    }
    if (_selectedImages.isEmpty) {
      _showSnackBar('Please select at least one image.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception("User not logged in");
      }

      // 1. Upload Images to Firebase Storage (Kept as requested)
      final List<String> imageUrls = [];
      for (final imageFile in _selectedImages) {
        final Uint8List fileBytes = await imageFile.readAsBytes();
        final String fileName =
            'prop_${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}';
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_images')
            .child(fileName);
        await ref.putData(fileBytes);
        final url = await ref.getDownloadURL();
        imageUrls.add(url);
      }

      final keywords = _keywordsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      final String status = _isForSale ? 'available' : 'rented_out';
      final String gpsCoordinatesString = _gpsController.text.trim();

      // 2. Build Property JSON Payload for Supabase API
      final Map<String, dynamic> propertyData = {
        'title': _titleController.text.trim(),
        'type': _selectedType,
        'description': _descriptionController.text.trim(),
        'images': imageUrls,
        'searchKeywords': keywords,
        'status': status,
        'isArchived': _isArchived,
        'agentId': currentUser.uid,
        'agentName': currentUser.displayName ?? 'GuriUp Admin',
        'price': num.tryParse(_priceController.text) ?? 0,
        'isForSale': _isForSale,
        'discountPrice': num.tryParse(_discountPriceController.text) ?? 0,
        'hasDiscount': _hasDiscount,
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'gpsCoordinates': gpsCoordinatesString,
        },
        'features': {
          'size': num.tryParse(_sizeController.text) ?? 0,
          'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
          'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
          'isFurnished': _isFurnished,
          'floorLevel': int.tryParse(_floorLevelController.text) ?? 0,
          'hasBalcony': _hasBalcony,
          'hasGarden': _hasGarden,
          'hasPool': _hasPool,
          'isSingleFloor': _isSingleFloor,
          'hasPorch': _hasPorch,
          'hasKitchenette': _hasKitchenette,
          'hasGate': _hasGate,
          'waterAvailable': _waterAvailable,
          'workspaceArea': num.tryParse(_workspaceAreaController.text) ?? 0,
          'hasMeetingRoom': _hasMeetingRoom,
          'hasInternet': _hasInternet,
          'hasParking': _hasParking,
          'roadAccess': _roadAccess,
          'hasFence': _hasFence,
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
        'featured': _isFeatured,
        'favoritedBy': [],
      };

      // 3. Get Auth Token & Send POST Request to Next.js API
      final idToken = await currentUser.getIdToken();
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/properties'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(propertyData),
      );

      final responseBody = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        _showSnackBar('Property added successfully!', isError: false);
        if (mounted) Navigator.of(context).pop();
      } else {
        throw Exception(responseBody['error'] ?? 'Server failed to save property');
      }
    } catch (e) {
      _showSnackBar('An error occurred: $e');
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
      appBar: AppBar(title: const Text("Add New Property")),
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
            Text("Property Details",
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 20),
            _buildTextFormField(
                controller: _titleController, label: "Property Title"),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _descriptionController,
                label: "Description",
                maxLines: 4),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedType,
              decoration: const InputDecoration(
                  labelText: "Property Type", border: OutlineInputBorder()),
              items: [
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
                'Building'
              ]
                  .map((label) =>
                      DropdownMenuItem(value: label, child: Text(label)))
                  .toList(),
              onChanged: (value) => setState(() => _selectedType = value!),
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _priceController,
                label: "Price (\$)",
                keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _sizeController,
                label: "Total Size/Area (m²)",
                keyboardType: TextInputType.number),
            const SizedBox(height: 24),
            Text("Location", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: _buildTextFormField(
                      controller: _cityController, label: "City")),
              const SizedBox(width: 16),
              Expanded(
                  child: _buildTextFormField(
                      controller: _areaController, label: "Area")),
            ]),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _gpsController,
                label: "GPS Coordinates (lat, lng)",
                isRequired: false),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _openMapPicker,
              icon: const Icon(Icons.map_outlined),
              label: const Text("Drop Pin on Map"),
            ),
            ..._buildFeatureFields(),
            const SizedBox(height: 24),
            Text("Images", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            _buildImagePreviews(),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text("Add Images"),
            ),
            const SizedBox(height: 24),
            Text("Visibility & Status",
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _keywordsController,
                label: "Keywords (comma separated)",
                isRequired: false),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _discountPriceController,
                label: "Discount Price (\$)",
                keyboardType: TextInputType.number,
                isRequired: false),
            SwitchListTile(
                title: const Text('Has Discount'),
                value: _hasDiscount,
                onChanged: (val) => setState(() => _hasDiscount = val)),
            SwitchListTile(
                title: const Text('Mark as Featured'),
                value: _isFeatured,
                onChanged: (val) => setState(() => _isFeatured = val)),
            SwitchListTile(
                title:
                    Text(_isForSale ? 'Status: For Sale' : 'Status: For Rent'),
                value: _isForSale,
                onChanged: (val) => setState(() => _isForSale = val)),
            SwitchListTile(
                title: const Text('Archive this property'),
                subtitle: const Text('It will be hidden from public view'),
                value: _isArchived,
                onChanged: (val) => setState(() => _isArchived = val)),
            const SizedBox(height: 40),
            SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                    icon: _isSaving
                        ? const SizedBox.shrink()
                        : const Icon(Icons.add_circle_outline),
                    onPressed: _isSaving ? null : _addProperty,
                    style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16)),
                    label: _isSaving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text("Add Property",
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)))),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFeatureFields() {
    switch (_selectedType) {
      case 'House':
      case 'Apartment':
      case 'Villa':
      case 'Bungalow':
      case 'Studio':
        return _buildResidentialFields();
      case 'Office':
      case 'Business':
      case 'Mall':
      case 'Building':
        return _buildCommercialFields();
      case 'Land':
        return _buildLandFields();
      case 'Hall':
        return _buildHallFields();
      default:
        return [];
    }
  }

  List<Widget> _buildResidentialFields() {
    return [
      const SizedBox(height: 24),
      Text("Building Features",
          style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: _buildTextFormField(
                controller: _bedroomsController,
                label: "Bedrooms",
                keyboardType: TextInputType.number)),
        const SizedBox(width: 16),
        Expanded(
            child: _buildTextFormField(
                controller: _bathroomsController,
                label: "Bathrooms",
                keyboardType: TextInputType.number)),
      ]),
      const SizedBox(height: 16),
      _buildTextFormField(
          controller: _floorLevelController,
          label: "Floor Level",
          keyboardType: TextInputType.number,
          isRequired: false),
      const SizedBox(height: 24),
      _buildCheckbox(
          title: "Is Furnished?",
          value: _isFurnished,
          onChanged: (val) => setState(() => _isFurnished = val!)),
      _buildCheckbox(
          title: "Has Balcony?",
          value: _hasBalcony,
          onChanged: (val) => setState(() => _hasBalcony = val!)),
      _buildCheckbox(
          title: "Has Garden?",
          value: _hasGarden,
          onChanged: (val) => setState(() => _hasGarden = val!)),
      _buildCheckbox(
          title: "Has Pool?",
          value: _hasPool,
          onChanged: (val) => setState(() => _hasPool = val!)),
      _buildCheckbox(
          title: "Single Floor?",
          value: _isSingleFloor,
          onChanged: (val) => setState(() => _isSingleFloor = val!)),
      _buildCheckbox(
          title: "Has Porch?",
          value: _hasPorch,
          onChanged: (val) => setState(() => _hasPorch = val!)),
      _buildCheckbox(
          title: "Has Kitchenette?",
          value: _hasKitchenette,
          onChanged: (val) => setState(() => _hasKitchenette = val!)),
      _buildCheckbox(
          title: "Has Gate?",
          value: _hasGate,
          onChanged: (val) => setState(() => _hasGate = val!)),
      _buildCheckbox(
          title: "Water Available?",
          value: _waterAvailable,
          onChanged: (val) => setState(() => _waterAvailable = val!)),
      _buildCheckbox(
          title: "Has Parking?",
          value: _hasParking,
          onChanged: (val) => setState(() => _hasParking = val!)),
    ];
  }

  List<Widget> _buildCommercialFields() {
    return [
      const SizedBox(height: 24),
      Text("Commercial Features",
          style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      _buildTextFormField(
          controller: _workspaceAreaController,
          label: "Workspace Area (m²)",
          keyboardType: TextInputType.number,
          isRequired: false),
      const SizedBox(height: 16),
      _buildTextFormField(
          controller: _floorCountController,
          label: "Floor Count",
          keyboardType: TextInputType.number,
          isRequired: false),
      const SizedBox(height: 16),
      _buildTextFormField(
          controller: _shopCountController,
          label: "Shop Count",
          keyboardType: TextInputType.number,
          isRequired: false),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
        value: _roadAccess,
        decoration: const InputDecoration(
            labelText: "Road Access", border: OutlineInputBorder()),
        items: ['Paved', 'Gravel', 'Dirt']
            .map((label) => DropdownMenuItem(value: label, child: Text(label)))
            .toList(),
        onChanged: (value) => setState(() => _roadAccess = value!),
      ),
      const SizedBox(height: 16),
      _buildCheckbox(
          title: "Has Meeting Room?",
          value: _hasMeetingRoom,
          onChanged: (val) => setState(() => _hasMeetingRoom = val!)),
      _buildCheckbox(
          title: "Has Internet?",
          value: _hasInternet,
          onChanged: (val) => setState(() => _hasInternet = val!)),
      _buildCheckbox(
          title: "Has Parking?",
          value: _hasParking,
          onChanged: (val) => setState(() => _hasParking = val!)),
      _buildCheckbox(
          title: "Has Fence?",
          value: _hasFence,
          onChanged: (val) => setState(() => _hasFence = val!)),
      _buildCheckbox(
          title: "Has Shopfront?",
          value: _hasShopfront,
          onChanged: (val) => setState(() => _hasShopfront = val!)),
      _buildCheckbox(
          title: "Has Storage?",
          value: _hasStorage,
          onChanged: (val) => setState(() => _hasStorage = val!)),
      _buildCheckbox(
          title: "Has Restroom?",
          value: _hasRestroom,
          onChanged: (val) => setState(() => _hasRestroom = val!)),
      _buildCheckbox(
          title: "Has Air Conditioning?",
          value: _hasAirConditioning,
          onChanged: (val) => setState(() => _hasAirConditioning = val!)),
      _buildCheckbox(
          title: "Has Food Court?",
          value: _hasFoodCourt,
          onChanged: (val) => setState(() => _hasFoodCourt = val!)),
      _buildCheckbox(
          title: "Has Security?",
          value: _hasSecurity,
          onChanged: (val) => setState(() => _hasSecurity = val!)),
      _buildCheckbox(
          title: "Has Elevators?",
          value: _hasElevators,
          onChanged: (val) => setState(() => _hasElevators = val!)),
    ];
  }

  List<Widget> _buildLandFields() {
    return [
      const SizedBox(height: 24),
      Text("Land Features", style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      _buildCheckbox(
          title: "Has Fence?",
          value: _hasFence,
          onChanged: (val) => setState(() => _hasFence = val!)),
      _buildCheckbox(
          title: "Water Available?",
          value: _waterAvailable,
          onChanged: (val) => setState(() => _waterAvailable = val!)),
      DropdownButtonFormField<String>(
        value: _roadAccess,
        decoration: const InputDecoration(
            labelText: "Road Access", border: OutlineInputBorder()),
        items: ['Paved', 'Gravel', 'Dirt']
            .map((label) => DropdownMenuItem(value: label, child: Text(label)))
            .toList(),
        onChanged: (value) => setState(() => _roadAccess = value!),
      ),
    ];
  }

  List<Widget> _buildHallFields() {
    return [
      const SizedBox(height: 24),
      Text("Hall Features", style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      _buildTextFormField(
          controller: _seatingCapacityController,
          label: "Seating Capacity",
          keyboardType: TextInputType.number,
          isRequired: false),
      const SizedBox(height: 16),
      _buildCheckbox(
          title: "Has Stage?",
          value: _hasStage,
          onChanged: (val) => setState(() => _hasStage = val!)),
      _buildCheckbox(
          title: "Has Air Conditioning?",
          value: _hasAirConditioning,
          onChanged: (val) => setState(() => _hasAirConditioning = val!)),
      _buildCheckbox(
          title: "Has Parking?",
          value: _hasParking,
          onChanged: (val) => setState(() => _hasParking = val!)),
      _buildCheckbox(
          title: "Has Restroom?",
          value: _hasRestroom,
          onChanged: (val) => setState(() => _hasRestroom = val!)),
    ];
  }

  Widget _buildTextFormField(
      {required TextEditingController controller,
      required String label,
      TextInputType keyboardType = TextInputType.text,
      int maxLines = 1,
      bool isRequired = true}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
      validator: (value) {
        if (isRequired && (value == null || value.isEmpty)) {
          return 'Please enter a $label';
        }
        return null;
      },
    );
  }

  Widget _buildCheckbox(
      {required String title,
      required bool value,
      required ValueChanged<bool?> onChanged}) {
    return CheckboxListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildImagePreviews() {
    if (_selectedImages.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
      itemCount: _selectedImages.length,
      itemBuilder: (context, index) {
        final imageFile = _selectedImages[index];
        return Stack(
          children: [
            Positioned.fill(
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child:
                        Image.file(File(imageFile.path), fit: BoxFit.cover))),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () => setState(() => _selectedImages.removeAt(index)),
                child: Container(
                  decoration: const BoxDecoration(
                      color: Colors.black54, shape: BoxShape.circle),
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

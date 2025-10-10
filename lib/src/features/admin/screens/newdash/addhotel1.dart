import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

class AddHotelPage extends StatefulWidget {
  const AddHotelPage({super.key});

  @override
  State<AddHotelPage> createState() => _AddHotelPageState();
}

class _AddHotelPageState extends State<AddHotelPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- Controllers from _AddHotelDialog ---
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _pricePerNightController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();
  final _checkInTimeController = TextEditingController();
  final _cancellationPolicyController = TextEditingController();
  final _paymentMethodsController = TextEditingController();

  // --- State from _AddHotelDialog ---
  List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  int _starRating = 3;
  final Map<String, bool> _amenities = {
    'hasWifi': false,
    'hasPool': false,
    'hasGym': false,
    'hasRestaurant': false,
    'hasParking': false,
    'hasAirConditioning': false,
  };
  final Map<String, String> _amenityLabels = {
    'hasWifi': 'Free Wi-Fi',
    'hasPool': 'Pool',
    'hasGym': 'Gym',
    'hasRestaurant': 'Restaurant',
    'hasParking': 'Parking',
    'hasAirConditioning': 'A/C',
  };

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    // ... dispose all other controllers ...
    super.dispose();
  }

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 85);
    if (pickedFiles.isNotEmpty) {
      setState(() => _selectedImages.addAll(pickedFiles));
    }
  }

  Future<void> _pickLocationOnMap() async {
    final pickedLocation = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (ctx) => const _MapPickerScreen()),
    );
    if (pickedLocation == null) return;
    setState(() {
      _latController.text = pickedLocation.latitude.toStringAsFixed(6);
      _lonController.text = pickedLocation.longitude.toStringAsFixed(6);
    });
  }

  Future<void> _addHotel() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please add at least one hotel photo."),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final hotelRef = FirebaseFirestore.instance.collection('hotels').doc();
      List<String> imageUrls = [];
      for (var imageFile in _selectedImages) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('hotel_images')
            .child(hotelRef.id)
            .child('${DateTime.now().toIso8601String()}_${imageFile.name}');
        await storageRef.putFile(File(imageFile.path));
        final url = await storageRef.getDownloadURL();
        imageUrls.add(url);
      }

      final latitude = double.tryParse(_latController.text.trim()) ?? 0.0;
      final longitude = double.tryParse(_lonController.text.trim()) ?? 0.0;
      final GeoPoint coordinates = GeoPoint(latitude, longitude);

      await hotelRef.set({
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'pricePerNight':
            int.tryParse(_pricePerNightController.text.trim()) ?? 0,
        'rating': _starRating.toDouble(),
        'images': imageUrls,
        'featured': false,
        'createdAt': Timestamp.now(),
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'coordinates': coordinates,
        },
        'amenities': _amenities,
        'contact': {
          'phone': _phoneController.text.trim(),
          'website': _websiteController.text.trim(),
        },
        'policies': {
          'checkInTime': _checkInTimeController.text.trim(),
          'cancellation': _cancellationPolicyController.text.trim(),
        },
        'paymentMethods': _paymentMethodsController.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Hotel added successfully!'),
            backgroundColor: Colors.green));
        Navigator.of(context).pop();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("Failed to add hotel: $e"),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("🏨 Add New Hotel"),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: "Hotel Name"),
                validator: (v) => v!.isEmpty ? "Required" : null),
            TextFormField(
                controller: _pricePerNightController,
                decoration: const InputDecoration(
                    labelText: "Price Per Night (\$)", prefixText: "\$"),
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? "Required" : null),
            TextFormField(
                controller: _cityController,
                decoration: const InputDecoration(labelText: "City"),
                validator: (v) => v!.isEmpty ? "Required" : null),
            TextFormField(
                controller: _areaController,
                decoration:
                    const InputDecoration(labelText: "Area (e.g., Downtown)"),
                validator: (v) => v!.isEmpty ? "Required" : null),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                    child: TextFormField(
                        controller: _latController,
                        decoration:
                            const InputDecoration(labelText: "Latitude"),
                        keyboardType: TextInputType.number)),
                const SizedBox(width: 8),
                Expanded(
                    child: TextFormField(
                        controller: _lonController,
                        decoration:
                            const InputDecoration(labelText: "Longitude"),
                        keyboardType: TextInputType.number)),
                const SizedBox(width: 8),
                IconButton(
                    icon: Icon(Icons.map_rounded,
                        color: Theme.of(context).primaryColor),
                    tooltip: 'Pick on Map',
                    onPressed: _pickLocationOnMap)
              ],
            ),
            TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(labelText: "Description"),
                maxLines: 3),
            const SizedBox(height: 16),
            const Text("Hotel Photos",
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(8)),
              child: Column(
                children: [
                  if (_selectedImages.isNotEmpty)
                    SizedBox(
                      height: 100,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _selectedImages.length,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                      File(_selectedImages[index].path),
                                      width: 80,
                                      height: 80,
                                      fit: BoxFit.cover)),
                              Positioned(
                                top: -10,
                                right: -10,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: const Icon(Icons.cancel,
                                      color: Colors.red),
                                  onPressed: () => setState(
                                      () => _selectedImages.removeAt(index)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                      onPressed: _pickImages,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text("Choose Photos")),
                ],
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _starRating,
              decoration: const InputDecoration(labelText: "Star Rating"),
              items: [1, 2, 3, 4, 5]
                  .map((s) =>
                      DropdownMenuItem(value: s, child: Text("$s Stars")))
                  .toList(),
              onChanged: (value) => setState(() => _starRating = value!),
            ),
            const SizedBox(height: 16),
            const Text("Facilities",
                style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 4.0,
              children: _amenities.keys
                  .map((key) => SizedBox(
                        width: 200,
                        child: CheckboxListTile(
                          title: Text(_amenityLabels[key]!),
                          value: _amenities[key],
                          onChanged: (val) =>
                              setState(() => _amenities[key] = val!),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ))
                  .toList(),
            ),
            const Divider(height: 24),
            TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: "Contact Phone")),
            TextFormField(
                controller: _websiteController,
                decoration: const InputDecoration(
                    labelText: "Website / Email (optional)")),
            TextFormField(
                controller: _checkInTimeController,
                decoration: const InputDecoration(
                    labelText: "Check-in / Check-out Time")),
            TextFormField(
                controller: _cancellationPolicyController,
                decoration:
                    const InputDecoration(labelText: "Cancellation Policy")),
            TextFormField(
                controller: _paymentMethodsController,
                decoration: const InputDecoration(
                    labelText: "Payment Methods Accepted")),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton(
          onPressed: _isLoading ? null : _addHotel,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text("Add Hotel"),
        ),
      ),
    );
  }
}

// Helper screen for picking location, copied from maindashoriginal.dart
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
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      Position position = await Geolocator.getCurrentPosition();
      _mapController?.animateCamera(
        CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)),
      );
    } catch (e) {
      print("Could not get location: $e");
    }
  }

  void _selectLocation(LatLng position) {
    setState(() {
      _pickedLocation = position;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick Location'),
        actions: [
          if (_pickedLocation != null)
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: () => Navigator.of(context).pop(_pickedLocation),
            ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: const CameraPosition(
          target: _initialPosition,
          zoom: 14.0,
        ),
        onMapCreated: (controller) {
          _mapController = controller;
        },
        onTap: _selectLocation,
        markers: (_pickedLocation == null)
            ? {}
            : {
                Marker(
                  markerId: const MarkerId('m1'),
                  position: _pickedLocation!,
                  infoWindow: const InfoWindow(title: 'Selected Location'),
                ),
              },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _getCurrentLocation,
        tooltip: 'My Location',
        child: const Icon(Icons.my_location),
      ),
    );
  }
}

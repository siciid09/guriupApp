import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show Uint8List;

// Main Screen for Adding a New Hotel
class AddHotelScreen extends StatefulWidget {
  const AddHotelScreen({super.key});

  @override
  State<AddHotelScreen> createState() => _AddHotelScreenState();
}

class _AddHotelScreenState extends State<AddHotelScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- Controllers for Hotel Data ---
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _checkInController = TextEditingController(text: '14:00');
  final _checkOutController = TextEditingController(text: '11:00');
  final _policyController = TextEditingController();

  // --- State for non-text fields ---
  double _starRating = 3.0;
  List<XFile> _images = [];
  Set<String> _selectedAmenities = {};
  List<RoomType> _roomTypes = [
    RoomType(name: 'Standard', price: 0, details: '')
  ];

  @override
  void dispose() {
    // Dispose all controllers
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _checkInController.dispose();
    _checkOutController.dispose();
    _policyController.dispose();
    super.dispose();
  }

  Future<void> _saveHotel() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields.')),
      );
      return;
    }
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please upload at least one hotel image.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Upload Images to Firebase Storage
      List<String> imageUrls = [];
      for (final image in _images) {
        final fileName =
            'hotel_${DateTime.now().millisecondsSinceEpoch}_${image.name}';
        final ref = FirebaseStorage.instance
            .ref()
            .child('hotel_images')
            .child(fileName);
        Uint8List imageData = await image.readAsBytes();
        await ref.putData(imageData);
        final url = await ref.getDownloadURL();
        imageUrls.add(url);
      }

      // 2. Prepare data for Firestore
      final hotelData = {
        'name': _nameController.text,
        'description': _descriptionController.text,
        'rating': _starRating,
        'location': {
          'address': _addressController.text,
          'city': _cityController.text,
        },
        'contact': {
          'phone': _phoneController.text,
          'email': _emailController.text,
        },
        'amenities': _selectedAmenities.toList(),
        'images': imageUrls,
        'roomTypes': _roomTypes.map((room) => room.toMap()).toList(),
        'policies': {
          'checkIn': _checkInController.text,
          'checkOut': _checkOutController.text,
          'cancellation': _policyController.text,
        },
        'createdAt': FieldValue.serverTimestamp(),
      };

      // 3. Save to Firestore
      await FirebaseFirestore.instance.collection('hotels').add(hotelData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Hotel added successfully!'),
              backgroundColor: Colors.green),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to add hotel: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Register New Hotel'),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            _buildSectionHeader('Basic Information'),
            _buildTextFormField(
                controller: _nameController, label: 'Hotel Name'),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _descriptionController,
                label: 'Description',
                maxLines: 4),
            const SizedBox(height: 16),
            _buildStarRating(),
            _buildSectionHeader('Location & Contact'),
            _buildTextFormField(
                controller: _addressController, label: 'Address'),
            const SizedBox(height: 16),
            _buildTextFormField(controller: _cityController, label: 'City'),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _phoneController,
                label: 'Phone Number',
                keyboardType: TextInputType.phone),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _emailController,
                label: 'Email Address',
                keyboardType: TextInputType.emailAddress),
            _buildSectionHeader('Hotel Images'),
            _ImagePickerWidget(
              onImagesSelected: (images) => setState(() => _images = images),
            ),
            _buildSectionHeader('Amenities'),
            _AmenitySelector(
              selectedAmenities: _selectedAmenities,
              onChanged: (amenities) =>
                  setState(() => _selectedAmenities = amenities),
            ),
            _buildSectionHeader('Room Types'),
            _RoomTypeManager(
              roomTypes: _roomTypes,
              onChanged: (rooms) => setState(() => _roomTypes = rooms),
            ),
            _buildSectionHeader('Policies'),
            Row(children: [
              Expanded(
                  child: _buildTimePicker(context,
                      controller: _checkInController, label: "Check-in Time")),
              const SizedBox(width: 16),
              Expanded(
                  child: _buildTimePicker(context,
                      controller: _checkOutController,
                      label: "Check-out Time")),
            ]),
            const SizedBox(height: 16),
            _buildTextFormField(
                controller: _policyController,
                label: 'Cancellation Policy',
                maxLines: 3),
            const SizedBox(height: 32),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16)
          .copyWith(bottom: 16 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2))
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _saveHotel,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF4338CA),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3))
            : const Text('Save Hotel',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0, bottom: 16.0),
      child: Text(
        title,
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
      ),
    );
  }

  Widget _buildTextFormField(
      {required TextEditingController controller,
      required String label,
      int maxLines = 1,
      TextInputType? keyboardType}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
      ),
      validator: (value) =>
          (value == null || value.isEmpty) ? 'This field is required' : null,
    );
  }

  Widget _buildStarRating() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Star Rating',
                style: TextStyle(fontWeight: FontWeight.bold)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Slider(
                    value: _starRating,
                    min: 1,
                    max: 5,
                    divisions: 4,
                    activeColor: const Color(0xFF4338CA),
                    label: _starRating.toStringAsFixed(1),
                    onChanged: (value) => setState(() => _starRating = value),
                  ),
                ),
                Text('${_starRating.toStringAsFixed(1)} Stars',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF4338CA))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimePicker(BuildContext context,
      {required TextEditingController controller, required String label}) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
        suffixIcon: const Icon(Icons.access_time),
      ),
      onTap: () async {
        final TimeOfDay? picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );
        if (picked != null) {
          setState(() {
            controller.text = picked.format(context);
          });
        }
      },
    );
  }
}

// --- Helper Widgets for the Form ---

class _ImagePickerWidget extends StatefulWidget {
  final Function(List<XFile>) onImagesSelected;
  const _ImagePickerWidget({required this.onImagesSelected});

  @override
  State<_ImagePickerWidget> createState() => _ImagePickerWidgetState();
}

class _ImagePickerWidgetState extends State<_ImagePickerWidget> {
  final ImagePicker _picker = ImagePicker();
  List<XFile> _images = [];

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 85);
    setState(() {
      _images.addAll(pickedFiles);
      widget.onImagesSelected(_images);
    });
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
      widget.onImagesSelected(_images);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 120,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: _images.isEmpty
              ? Center(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Select Images'),
                    onPressed: _pickImages,
                  ),
                )
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  itemCount: _images.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _images.length) {
                      return Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: IconButton.filled(
                            icon: const Icon(Icons.add),
                            onPressed: _pickImages),
                      );
                    }
                    return Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.all(8),
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            image: DecorationImage(
                                image: FileImage(File(_images[index].path)),
                                fit: BoxFit.cover),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: () => _removeImage(index),
                            child: const CircleAvatar(
                                backgroundColor: Colors.black54,
                                radius: 12,
                                child: Icon(Icons.close,
                                    color: Colors.white, size: 16)),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _AmenitySelector extends StatelessWidget {
  final Set<String> selectedAmenities;
  final ValueChanged<Set<String>> onChanged;

  _AmenitySelector({required this.selectedAmenities, required this.onChanged});

  final Map<String, IconData> allAmenities = {
    'Wi-Fi': Icons.wifi,
    'Swimming Pool': Icons.pool,
    'Gym': Icons.fitness_center,
    'Restaurant': Icons.restaurant,
    'Parking': Icons.local_parking,
    'Room Service': Icons.room_service,
    'Spa': Icons.spa,
    'Bar': Icons.local_bar,
    '24/7 Front Desk': Icons.support_agent,
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: allAmenities.entries.map((entry) {
        final isSelected = selectedAmenities.contains(entry.key);
        return FilterChip(
          label: Text(entry.key),
          avatar: Icon(entry.value,
              color: isSelected ? Colors.white : const Color(0xFF4338CA)),
          selected: isSelected,
          onSelected: (bool selected) {
            final newSelection = Set<String>.from(selectedAmenities);
            if (selected) {
              newSelection.add(entry.key);
            } else {
              newSelection.remove(entry.key);
            }
            onChanged(newSelection);
          },
          selectedColor: const Color(0xFF4338CA),
          checkmarkColor: Colors.white,
          labelStyle:
              TextStyle(color: isSelected ? Colors.white : Colors.black87),
        );
      }).toList(),
    );
  }
}

class RoomType {
  String name;
  double price;
  String details;
  RoomType({required this.name, required this.price, required this.details});
  Map<String, dynamic> toMap() =>
      {'name': name, 'price': price, 'details': details};
}

class _RoomTypeManager extends StatefulWidget {
  final List<RoomType> roomTypes;
  final ValueChanged<List<RoomType>> onChanged;

  const _RoomTypeManager({required this.roomTypes, required this.onChanged});

  @override
  State<_RoomTypeManager> createState() => _RoomTypeManagerState();
}

class _RoomTypeManagerState extends State<_RoomTypeManager> {
  void _addRoomType() {
    setState(() {
      widget.roomTypes.add(RoomType(name: '', price: 0, details: ''));
    });
    widget.onChanged(widget.roomTypes);
  }

  void _removeRoomType(int index) {
    setState(() {
      widget.roomTypes.removeAt(index);
    });
    widget.onChanged(widget.roomTypes);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ...List.generate(widget.roomTypes.length, (index) {
          return Card(
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(children: [
                    Expanded(
                        child: Text('Room Type #${index + 1}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold))),
                    if (widget.roomTypes.length > 1)
                      IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          onPressed: () => _removeRoomType(index)),
                  ]),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: widget.roomTypes[index].name,
                    decoration: const InputDecoration(
                        labelText: 'Room Name (e.g., Deluxe King)'),
                    onChanged: (value) => widget.roomTypes[index].name = value,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: widget.roomTypes[index].price.toString(),
                    decoration: const InputDecoration(
                        labelText: 'Price per Night (\$)'),
                    keyboardType: TextInputType.number,
                    onChanged: (value) => widget.roomTypes[index].price =
                        double.tryParse(value) ?? 0,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: widget.roomTypes[index].details,
                    decoration: const InputDecoration(
                        labelText: 'Details (e.g., 1 King Bed, Ocean View)'),
                    onChanged: (value) =>
                        widget.roomTypes[index].details = value,
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add Another Room Type'),
          onPressed: _addRoomType,
        ),
      ],
    );
  }
}

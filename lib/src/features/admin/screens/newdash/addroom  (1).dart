import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';

class AddRoomPage extends StatefulWidget {
  final String? hotelId;
  final String? hotelName;

  const AddRoomPage({super.key, this.hotelId, this.hotelName});

  @override
  State<AddRoomPage> createState() => _AddRoomPageState();
}

class _AddRoomPageState extends State<AddRoomPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // --- Controllers ---
  final _roomNameController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _numRoomsController = TextEditingController();

  // --- State ---
  List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  final Map<String, bool> _features = {
    'Air Conditioning': false,
    'TV': false,
    'Private Bathroom': false,
    'Balcony': false,
    'Sea View': false,
    'City View': false,
    'WiFi': false,
    'Mini Bar': false,
  };

  @override
  void dispose() {
    _roomNameController.dispose();
    _maxOccupancyController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _roomSizeController.dispose();
    _numRoomsController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      setState(() => _selectedImages.addAll(images));
    }
  }

  // --- The Modern Status Popup ---
  void _showStatusSelection() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select at least one image")),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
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
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Room Status",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "How would you like to save this room?",
              style: GoogleFonts.poppins(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _addRoom(status: 'draft');
                    },
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text("Save Draft"),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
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
                      _addRoom(status: 'published');
                    },
                    icon: const Icon(Icons.publish_rounded),
                    label: const Text("Publish Now"),
                    style: ElevatedButton.styleFrom(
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

  Future<void> _addRoom({required String status}) async {
    setState(() => _isLoading = true);

    try {
      // 1. Upload Images
      List<String> imageUrls = [];
      for (var image in _selectedImages) {
        String fileName =
            'rooms/${DateTime.now().millisecondsSinceEpoch}_${image.name}';
        Reference storageRef = FirebaseStorage.instance.ref().child(fileName);
        await storageRef.putFile(File(image.path));
        String downloadUrl = await storageRef.getDownloadURL();
        imageUrls.add(downloadUrl);
      }

      // 2. Prepare Data
      final roomData = {
        'roomTypeName': _roomNameController.text.trim(),
        'maxOccupancy': int.parse(_maxOccupancyController.text),
        'pricePerNight': double.parse(_priceController.text),
        'discountPrice': _discountPriceController.text.isNotEmpty
            ? double.parse(_discountPriceController.text)
            : 0.0,
        'roomSize': double.parse(_roomSizeController.text),
        'numberOfRooms': int.parse(_numRoomsController.text),
        'amenities':
            _features.entries.where((e) => e.value).map((e) => e.key).toList(),
        'images': imageUrls,
        'status': status, // 'published' or 'draft'
        'createdAt': FieldValue.serverTimestamp(),
      };

      // 3. Save to Firestore
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('rooms')
          .add(roomData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Room successfully saved as $status")),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Add Room to ${widget.hotelName ?? 'Hotel'}"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Picker Section
              Text("Room Images",
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedImages.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _selectedImages.length) {
                      return InkWell(
                        onTap: _pickImages,
                        child: Container(
                          width: 100,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.add_a_photo_outlined),
                        ),
                      );
                    }
                    return Container(
                      width: 100,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: DecorationImage(
                          image: FileImage(File(_selectedImages[index].path)),
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _roomNameController,
                decoration: const InputDecoration(
                    labelText: "Room Type Name", hintText: "e.g. Deluxe Suite"),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: "Price per Night"),
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _discountPriceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: "Discount Price (Optional)"),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _maxOccupancyController,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: "Max Guests"),
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _roomSizeController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: "Size (m²)"),
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _numRoomsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: "Number of Available Rooms"),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 24),
              Text("Features & Amenities",
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8.0,
                children: _features.keys.map((key) {
                  return FilterChip(
                    label: Text(key),
                    selected: _features[key]!,
                    onSelected: (selected) =>
                        setState(() => _features[key] = selected),
                  );
                }).toList(),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton(
          onPressed: _isLoading ? null : _showStatusSelection,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text("Continue to Save",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

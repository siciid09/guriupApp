import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';

class AddEditRoomPage extends StatefulWidget {
  final String? hotelId;
  final String? hotelName;
  final String? roomId;

  const AddEditRoomPage({super.key, this.hotelId, this.hotelName, this.roomId});

  bool get isEditMode => roomId != null;

  @override
  State<AddEditRoomPage> createState() => _AddEditRoomPageState();
}

class _AddEditRoomPageState extends State<AddEditRoomPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _selectedHotelId;

  // --- Controllers ---
  final _roomNameController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _numRoomsController = TextEditingController();

  // --- State for Images and Features ---
  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = []; // Can hold String URLs or XFile for new images
  final List<String> _imagesToRemove = []; // URLs to delete from storage

  final Map<String, bool> _features = {
    'Air Conditioning': false,
    'TV': false,
    'Private Bathroom': false,
    'Balcony': false,
    'Sea View': false,
    'City View': false,
    'Mini Fridge': false,
    'Free Wi-Fi': false,
  };

  @override
  void initState() {
    super.initState();
    if (widget.hotelId != null) {
      _selectedHotelId = widget.hotelId;
    }
    if (widget.isEditMode) {
      _loadRoomData();
    }
  }

  Future<void> _loadRoomData() async {
    if (_selectedHotelId == null || widget.roomId == null) return;
    setState(() => _isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms')
          .doc(widget.roomId)
          .get();

      if (doc.exists && mounted) {
        final data = doc.data()!;
        _roomNameController.text = data['roomTypeName'] ?? '';
        _maxOccupancyController.text = data['maxOccupancy'] ?? '';
        _priceController.text = (data['pricePerNight'] ?? 0.0).toString();

        final discountPrice = data['discountPrice'];
        _discountPriceController.text =
            discountPrice != null ? discountPrice.toString() : '';

        _roomSizeController.text = data['roomSize'] ?? '';
        _numRoomsController.text = (data['numberOfRooms'] ?? 1).toString();

        if (data['features'] is Map) {
          final fetchedFeatures = data['features'] as Map<String, dynamic>;
          _features.forEach((key, value) {
            if (fetchedFeatures.containsKey(key)) {
              _features[key] = fetchedFeatures[key] as bool;
            }
          });
        }

        if (data['images'] is List) {
          _images = (data['images'] as List)
              .where((item) => item is String && item.isNotEmpty)
              .toList();
        }

        setState(() {});
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error loading room: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles = await _picker.pickMultiImage(
      imageQuality: 80,
    );
    if (pickedFiles.isNotEmpty) {
      setState(() => _images.addAll(pickedFiles));
    }
  }

  void _removeImage(int index) {
    final image = _images[index];
    if (image is String) {
      // It's a URL
      _imagesToRemove.add(image);
    }
    setState(() => _images.removeAt(index));
  }

  Future<List<String>> _uploadAndManageImages(String roomId) async {
    for (final url in _imagesToRemove) {
      if (url.contains('firebasestorage.googleapis.com')) {
        try {
          await FirebaseStorage.instance.refFromURL(url).delete();
        } catch (e) {
          debugPrint("Failed to delete image: $e");
        }
      }
    }

    List<String> finalImageUrls = [];
    for (var image in _images) {
      if (image is String) {
        finalImageUrls.add(image);
      } else if (image is XFile) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('room_images')
            .child(_selectedHotelId!)
            .child(roomId)
            .child('${DateTime.now().millisecondsSinceEpoch}_${image.name}');
        await ref.putFile(File(image.path));
        final url = await ref.getDownloadURL();
        finalImageUrls.add(url);
      }
    }
    return finalImageUrls;
  }

  Future<void> _saveRoom() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedHotelId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a hotel first.")),
      );
      return;
    }
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select at least one room image.")),
      );
      return;
    }
    setState(() => _isLoading = true);

    try {
      final collection = FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms');
      final roomRef =
          widget.isEditMode ? collection.doc(widget.roomId) : collection.doc();
      final List<String> imageUrls = await _uploadAndManageImages(roomRef.id);

      final roomData = {
        'roomTypeName': _roomNameController.text.trim(),
        'maxOccupancy': _maxOccupancyController.text.trim(),
        'pricePerNight': double.tryParse(_priceController.text) ?? 0.0,
        'discountPrice': _discountPriceController.text.isNotEmpty
            ? double.tryParse(_discountPriceController.text)
            : null,
        'roomSize': _roomSizeController.text.trim(),
        'numberOfRooms': int.tryParse(_numRoomsController.text) ?? 1,
        'features': _features,
        'images': imageUrls,
        'updatedAt': Timestamp.now(),
      };

      if (widget.isEditMode) {
        await roomRef.update(roomData);
      } else {
        roomData['createdAt'] = Timestamp.now();
        await roomRef.set(roomData);
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditMode
                  ? 'Room updated successfully!'
                  : 'Room added successfully!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed to save room: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- UI HELPER WIDGETS ---
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 24.0),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: Theme.of(context).primaryColor),
        labelText: label,
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide.none,
        ),
      ),
      validator: validator,
    );
  }

  // --- MAIN BUILD METHOD ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditMode ? "✍️ Edit Room" : "🛏️ Add New Room"),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: _isLoading && widget.isEditMode
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- Hotel Selection UI (for Super Admin) ---
                    if (widget.hotelId == null)
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('hotels')
                            .orderBy('name')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData)
                            return const LinearProgressIndicator();
                          return DropdownButtonFormField<String>(
                            value: _selectedHotelId,
                            hint: const Text("Select Hotel"),
                            decoration: InputDecoration(
                              labelText: "Link to Hotel",
                              prefixIcon: const Icon(Icons.hotel),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            items: snapshot.data!.docs.map((doc) {
                              return DropdownMenuItem(
                                value: doc.id,
                                child: Text(doc['name'] ?? 'Unnamed Hotel'),
                              );
                            }).toList(),
                            onChanged: (value) =>
                                setState(() => _selectedHotelId = value),
                            validator: (v) =>
                                v == null ? "You must select a hotel" : null,
                          );
                        },
                      )
                    else
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          leading: Icon(
                            Icons.hotel,
                            color: Theme.of(context).primaryColor,
                          ),
                          title: Text(
                            widget.isEditMode
                                ? "Editing Room In"
                                : "Adding Room To",
                          ),
                          subtitle: Text(
                            widget.hotelName ?? 'Selected Hotel',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),

                    // --- Room Details Section ---
                    _buildSectionHeader("Room Details"),
                    _buildTextField(
                      controller: _roomNameController,
                      label: "Room Type Name (e.g. Deluxe King)",
                      icon: Icons.meeting_room_outlined,
                      validator: (v) =>
                          (v == null || v.isEmpty) ? "Required" : null,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _maxOccupancyController,
                      label: "Max Occupancy (e.g., 2 adults)",
                      icon: Icons.people_outline,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _roomSizeController,
                      label: "Room Size (e.g., 25 sqm)",
                      icon: Icons.square_foot_outlined,
                    ),

                    // --- Pricing & Availability Section ---
                    _buildSectionHeader("Pricing & Availability"),
                    _buildTextField(
                      controller: _priceController,
                      label: "Price Per Night",
                      icon: Icons.attach_money_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          (v == null || v.isEmpty) ? "Required" : null,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _discountPriceController,
                      label: "Discount Price (optional)",
                      icon: Icons.local_offer_outlined,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _numRoomsController,
                      label: "Number of Available Rooms",
                      icon: Icons.numbers,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          (v == null || v.isEmpty) ? "Required" : null,
                    ),

                    // --- Image Uploader ---
                    _buildSectionHeader("Room Photos"),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: _images.length + 1,
                      itemBuilder: (context, index) {
                        if (index == _images.length) {
                          return GestureDetector(
                            onTap: _pickImages,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 30,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    "Add",
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final image = _images[index];
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              // --- ✅ FIX: More robust image handling to prevent crashes ---
                              child: image is XFile
                                  ? Image.file(
                                      File(image.path),
                                      width: 100,
                                      height: 100,
                                      fit: BoxFit.cover,
                                    )
                                  : (image is String && image.isNotEmpty)
                                      ? CachedNetworkImage(
                                          imageUrl: image,
                                          width: 100,
                                          height: 100,
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) =>
                                              Container(
                                            color: Colors.grey.shade200,
                                          ),
                                          errorWidget: (context, url, error) =>
                                              Container(
                                            color: Colors.grey.shade200,
                                            child: const Icon(
                                              Icons.broken_image,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          color: Colors.grey.shade200,
                                          child: const Icon(
                                            Icons.broken_image,
                                            color: Colors.grey,
                                          ),
                                        ), // Fallback
                            ),
                            Positioned(
                              top: -8,
                              right: -8,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.cancel,
                                  color: Colors.redAccent,
                                ),
                                onPressed: () => _removeImage(index),
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                    // --- Features Chips ---
                    _buildSectionHeader("Room Features"),
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: _features.keys.map((key) {
                        return FilterChip(
                          label: Text(key),
                          selected: _features[key]!,
                          onSelected: (selected) =>
                              setState(() => _features[key] = selected),
                          selectedColor: Theme.of(
                            context,
                          ).primaryColor.withOpacity(0.2),
                          checkmarkColor: Theme.of(context).primaryColor,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton.icon(
          onPressed: _isLoading ? null : _saveRoom,
          icon: const Icon(Icons.check_circle_outline),
          label: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(widget.isEditMode ? "Save Changes" : "Add Room"),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
// TODO Implement this library.

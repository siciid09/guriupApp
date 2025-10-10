import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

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
  String? _selectedHotelId;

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
    'Mini Fridge': false,
    'Free Wi-Fi': false, // Added one more common feature
  };

  @override
  void initState() {
    super.initState();
    if (widget.hotelId != null) {
      _selectedHotelId = widget.hotelId;
    }
  }

  // --- LOGIC (No changes needed here) ---
  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await _picker.pickMultiImage(imageQuality: 80);
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(pickedFiles);
      });
    }
  }

  Future<List<String>> _uploadImages(String roomId) async {
    List<String> imageUrls = [];
    for (var imageFile in _selectedImages) {
      final ref = FirebaseStorage.instance
          .ref()
          .child('room_images')
          .child(_selectedHotelId!) // Use selected hotel ID for structure
          .child(roomId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}');

      await ref.putFile(File(imageFile.path));
      final url = await ref.getDownloadURL();
      imageUrls.add(url);
    }
    return imageUrls;
  }

  Future<void> _addRoom() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedHotelId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a hotel first.")));
      return;
    }
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please select at least one room image.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final roomRef = FirebaseFirestore.instance
          .collection('hotels')
          .doc(_selectedHotelId)
          .collection('rooms')
          .doc();
      final List<String> imageUrls = await _uploadImages(roomRef.id);
      await roomRef.set({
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
        'createdAt': Timestamp.now(),
      });

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Room added successfully!'),
            backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Failed to add room: $e")));
      }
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
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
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

  // --- MAIN BUILD METHOD (Completely Redesigned UI) ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("🛏️ Add New Room"),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- Hotel Selection UI ---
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
                            borderRadius: BorderRadius.circular(12)),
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
                      borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: Icon(Icons.hotel,
                        color: Theme.of(context).primaryColor),
                    title: const Text("Adding Room To"),
                    subtitle: Text(
                      widget.hotelName ?? 'Selected Hotel',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ),

              // --- Room Details Section ---
              _buildSectionHeader("Room Details"),
              _buildTextField(
                controller: _roomNameController,
                label: "Room Type Name (e.g. Deluxe King)",
                icon: Icons.meeting_room_outlined,
                validator: (v) => v!.isEmpty ? "Required" : null,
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
                validator: (v) => v!.isEmpty ? "Required" : null,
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
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),

              // --- Modern Image Uploader ---
              _buildSectionHeader("Room Photos"),
              GestureDetector(
                onTap: _pickImages,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300, width: 1.5),
                  ),
                  child: _selectedImages.isEmpty
                      ? Column(
                          children: [
                            Icon(Icons.add_a_photo_outlined,
                                size: 40, color: Colors.grey.shade600),
                            const SizedBox(height: 8),
                            const Text("Tap to add photos",
                                style: TextStyle(color: Colors.grey)),
                          ],
                        )
                      : GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          itemCount: _selectedImages.length,
                          itemBuilder: (context, index) {
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(_selectedImages[index].path),
                                    width: 100,
                                    height: 100,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: IconButton(
                                    icon: const Icon(Icons.cancel,
                                        color: Colors.redAccent),
                                    onPressed: () => setState(
                                        () => _selectedImages.removeAt(index)),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),

              // --- Modern Choice Chips for Features ---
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
                    selectedColor:
                        Theme.of(context).primaryColor.withOpacity(0.2),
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
          onPressed: _isLoading ? null : _addRoom,
          icon: const Icon(Icons.check_circle_outline),
          label: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text("Add Room"),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

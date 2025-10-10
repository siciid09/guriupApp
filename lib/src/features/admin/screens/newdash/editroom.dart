import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';

class EditRoomPage extends StatefulWidget {
  final String hotelId;
  final String roomId;

  const EditRoomPage({
    super.key,
    required this.hotelId,
    required this.roomId,
  });

  @override
  State<EditRoomPage> createState() => _EditRoomPageState();
}

class _EditRoomPageState extends State<EditRoomPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  bool _isSaving = false;

  // --- Controllers ---
  final _roomNameController = TextEditingController();
  final _maxOccupancyController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _roomSizeController = TextEditingController();
  final _numRoomsController = TextEditingController();

  // --- State ---
  final List<String> _existingImageUrls = [];
  final List<XFile> _newlySelectedImages = [];
  final List<String> _imagesToRemove = [];
  final Map<String, bool> _features = {
    'Air Conditioning': false,
    'TV': false,
    'Private Bathroom': false,
    'Balcony': false,
    'Sea View': false,
    'City View': false,
    'Mini Fridge': false,
    'Safe Box': false,
  };

  @override
  void initState() {
    super.initState();
    _fetchAndPopulateRoomData();
  }

  @override
  void dispose() {
    // Dispose all controllers to prevent memory leaks
    _roomNameController.dispose();
    _maxOccupancyController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _roomSizeController.dispose();
    _numRoomsController.dispose();
    super.dispose();
  }

  Future<void> _fetchAndPopulateRoomData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('rooms')
          .doc(widget.roomId)
          .get();

      if (!doc.exists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Room not found or has been deleted.")));
          Navigator.of(context).pop();
        }
        return;
      }

      final data = doc.data()!;
      _roomNameController.text = data['roomTypeName'] ?? '';
      _maxOccupancyController.text = data['maxOccupancy'] ?? '';
      _priceController.text = (data['pricePerNight'] ?? 0.0).toString();
      _discountPriceController.text = (data['discountPrice'] ?? 0.0).toString();
      _roomSizeController.text = data['roomSize'] ?? '';
      _numRoomsController.text = (data['numberOfRooms'] ?? 1).toString();

      if (data['images'] != null) {
        _existingImageUrls.addAll(List<String>.from(data['images']));
      }
      if (data['features'] != null) {
        final fetchedFeatures = Map<String, bool>.from(data['features']);
        // Ensure all possible keys are present
        _features.keys.forEach((key) {
          _features[key] = fetchedFeatures[key] ?? false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error fetching room: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles =
        await ImagePicker().pickMultiImage(imageQuality: 85);
    if (pickedFiles.isNotEmpty) {
      setState(() => _newlySelectedImages.addAll(pickedFiles));
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      // 1. Handle image deletions from Firebase Storage
      for (final imageUrl in _imagesToRemove) {
        // Prevent errors from trying to delete non-Firebase URLs
        if (imageUrl.contains('firebasestorage.googleapis.com')) {
          await FirebaseStorage.instance.refFromURL(imageUrl).delete();
        }
      }

      // 2. Handle image additions to Firebase Storage
      final List<String> newlyUploadedUrls = [];
      for (final imageFile in _newlySelectedImages) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('room_images')
            .child(widget.roomId)
            .child(
                '${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}');
        await ref.putFile(File(imageFile.path));
        newlyUploadedUrls.add(await ref.getDownloadURL());
      }

      // 3. Combine the final list of image URLs
      final finalImageUrls = [
        ..._existingImageUrls,
        ...newlyUploadedUrls,
      ];

      // 4. Prepare data for Firestore update
      final updatedData = {
        'roomTypeName': _roomNameController.text.trim(),
        'maxOccupancy': _maxOccupancyController.text.trim(),
        'pricePerNight': double.tryParse(_priceController.text.trim()) ?? 0.0,
        'discountPrice':
            double.tryParse(_discountPriceController.text.trim()) ?? 0.0,
        'roomSize': _roomSizeController.text.trim(),
        'numberOfRooms': int.tryParse(_numRoomsController.text.trim()) ?? 1,
        'features': _features,
        'images': finalImageUrls,
      };

      // 5. Update the document in Firestore
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('rooms')
          .doc(widget.roomId)
          .update(updatedData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Room updated successfully!'),
            backgroundColor: Colors.green));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Failed to save changes: $e")));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Room"),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  TextFormField(
                    controller: _roomNameController,
                    decoration: const InputDecoration(labelText: "Room Name"),
                    validator: (v) =>
                        v!.isEmpty ? 'Room name is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _priceController,
                    decoration:
                        const InputDecoration(labelText: "Price Per Night"),
                    keyboardType: TextInputType.number,
                    validator: (v) => v!.isEmpty ? 'Price is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _discountPriceController,
                    decoration: const InputDecoration(
                        labelText: "Discount Price (optional)"),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _maxOccupancyController,
                    decoration:
                        const InputDecoration(labelText: "Max Occupancy"),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _roomSizeController,
                    decoration: const InputDecoration(
                        labelText: "Room Size (e.g. 25 sqm)"),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _numRoomsController,
                    decoration: const InputDecoration(
                        labelText: "Number of Available Rooms"),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 24),
                  Text("Manage Photos",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  _buildImageEditor(),
                  const SizedBox(height: 24),
                  Text("Manage Features",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  _buildFeatureEditor(),
                ],
              ),
            ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton.icon(
          onPressed: _isSaving ? null : _saveChanges,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          icon: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_alt_rounded),
          label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
        ),
      ),
    );
  }

  Widget _buildImageEditor() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Current Images",
              style: GoogleFonts.poppins(color: Colors.grey.shade700)),
          const SizedBox(height: 8),
          if (_existingImageUrls.isEmpty && _newlySelectedImages.isEmpty)
            const Text("No images found."),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ..._existingImageUrls.map((url) {
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                        imageUrl: url,
                        height: 80,
                        width: 80,
                        fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: -4,
                    right: -4,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _imagesToRemove.add(url);
                        _existingImageUrls.remove(url);
                      }),
                      child: const CircleAvatar(
                          backgroundColor: Colors.black54,
                          radius: 12,
                          child:
                              Icon(Icons.close, color: Colors.white, size: 14)),
                    ),
                  )
                ],
              );
            }).toList(),
            ..._newlySelectedImages.map((file) {
              return Stack(
                children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(file.path),
                          height: 80, width: 80, fit: BoxFit.cover)),
                  Positioned(
                    top: -4,
                    right: -4,
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _newlySelectedImages.remove(file)),
                      child: const CircleAvatar(
                          backgroundColor: Colors.black54,
                          radius: 12,
                          child:
                              Icon(Icons.close, color: Colors.white, size: 14)),
                    ),
                  )
                ],
              );
            }).toList(),
          ]),
          const SizedBox(height: 16),
          OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Add More Images')),
        ],
      ),
    );
  }

  Widget _buildFeatureEditor() {
    return Wrap(
      spacing: 8.0,
      runSpacing: 4.0,
      children: _features.keys.map((key) {
        return SizedBox(
          width: 170, // Constrain width for better wrapping on small screens
          child: CheckboxListTile(
            title: Text(key, style: GoogleFonts.poppins(fontSize: 14)),
            value: _features[key],
            onChanged: (val) => setState(() => _features[key] = val!),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        );
      }).toList(),
    );
  }
}

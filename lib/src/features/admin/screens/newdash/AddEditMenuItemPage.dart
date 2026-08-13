import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

// ============================================================================
// 1. MENU MANAGEMENT SCREEN (Lists all food items)
// ============================================================================
class ManageMenuScreen extends StatefulWidget {
  final String hotelId;
  final String restaurantId;
  final String restaurantName;

  const ManageMenuScreen({
    super.key,
    required this.hotelId,
    required this.restaurantId,
    required this.restaurantName,
  });

  @override
  State<ManageMenuScreen> createState() => _ManageMenuScreenState();
}

class _ManageMenuScreenState extends State<ManageMenuScreen> {
  // Quick toggle to mark food out of stock without deleting it
  Future<void> _toggleAvailability(String itemId, bool currentStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('restaurants')
          .doc(widget.restaurantId)
          .collection('menuItems')
          .doc(itemId)
          .update({'isAvailable': !currentStatus});
    } catch (e) {
      // ✅ FIX: Alerts the user if the status failed to update due to a network error
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Sync failed. Please check your internet connection."),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // 🟢 STORAGE LEAK FIX: Deletes the actual image file from Firebase Storage before deleting the document
  Future<void> _deleteItem(String itemId) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text("Delete Item?",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: const Text(
                  "This will permanently remove this item from the menu and storage."),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text("Cancel")),
                ElevatedButton(
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text("Delete",
                        style: TextStyle(color: Colors.white))),
              ],
            ));

    if (confirm == true) {
      final docRef = FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('restaurants')
          .doc(widget.restaurantId)
          .collection('menuItems')
          .doc(itemId);

      // Fetch the document to get the image URL
      final docSnap = await docRef.get();
      final imageUrl = docSnap.data()?['imageUrl'] as String?;

      // Delete the actual image file from Firebase Storage to stop billing leaks
      if (imageUrl != null && imageUrl.contains('firebasestorage')) {
        try {
          await FirebaseStorage.instance.refFromURL(imageUrl).delete();
        } catch (e) {
          debugPrint("Failed to delete orphaned image: $e");
        }
      }

      // Delete the database document
      await docRef.delete();
    }
  }

  void _openAddItemSheet({Map<String, dynamic>? existingData, String? itemId}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddEditMenuItemSheet(
        hotelId: widget.hotelId,
        restaurantId: widget.restaurantId,
        existingData: existingData,
        itemId: itemId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textTheme.bodyLarge?.color),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Digital Menu",
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: theme.textTheme.bodyLarge?.color)),
            Text(widget.restaurantName,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.black,
        onPressed: () => _openAddItemSheet(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text("Add Food Item",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('hotels')
            .doc(widget.hotelId)
            .collection('restaurants')
            .doc(widget.restaurantId)
            .collection('menuItems')
            .orderBy('category')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant_menu,
                      size: 80, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text("Menu is Empty",
                      style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text("Add your first appetizer, main course, or drink.",
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ],
              ),
            );
          }

          final docs = snapshot.data!.docs;

          // FIX: Safely group the documents by category in memory FIRST
          final Map<String, List<QueryDocumentSnapshot>> groupedItems = {};
          for (var doc in docs) {
            final category = (doc.data() as Map<String, dynamic>)['category'] ??
                'Uncategorized';
            if (!groupedItems.containsKey(category))
              groupedItems[category] = [];
            groupedItems[category]!.add(doc);
          }

          // Render the safely grouped list
          return ListView(
            padding: const EdgeInsets.only(bottom: 100, top: 10),
            children: groupedItems.entries.map((entry) {
              final categoryName = entry.key;
              final categoryDocs = entry.value;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(
                        left: 20, right: 20, top: 24, bottom: 8),
                    child: Text(
                      categoryName.toUpperCase(),
                      style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: theme.primaryColor),
                    ),
                  ),
                  // Render all items for this category safely
                  ...categoryDocs
                      .map((doc) => _buildMenuItemCard(
                          doc.id, doc.data() as Map<String, dynamic>, theme))
                      .toList(),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildMenuItemCard(
      String itemId, Map<String, dynamic> data, ThemeData theme) {
    final isAvailable = data['isAvailable'] ?? true;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
          ]),
      child: Stack(
        children: [
          Row(
            children: [
              // Food Image
              ClipRRect(
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(20)),
                child: data['imageUrl'] != null &&
                        data['imageUrl'].toString().isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: data['imageUrl'],
                        width: 110,
                        height: 110,
                        fit: BoxFit.cover,
                        color: isAvailable
                            ? null
                            : Colors.grey, // Grey out if sold out
                        colorBlendMode:
                            isAvailable ? null : BlendMode.saturation,
                      )
                    : Container(
                        width: 110,
                        height: 110,
                        color: isDark ? Colors.grey[800] : Colors.grey[200],
                        child: const Icon(Icons.fastfood, color: Colors.grey),
                      ),
              ),
              // Food Details
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['name'] ?? 'Unnamed',
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            decoration:
                                isAvailable ? null : TextDecoration.lineThrough,
                            color: isAvailable
                                ? theme.textTheme.bodyLarge?.color
                                : Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data['description'] ?? '',
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.grey),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("\$${data['price'] ?? '0.00'}",
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.green)),
                          // Quick Edit/Delete buttons
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () => _openAddItemSheet(
                                    existingData: data, itemId: itemId),
                                child: const Icon(Icons.edit_outlined,
                                    size: 20, color: Colors.blue),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () => _deleteItem(itemId),
                                child: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.red),
                              ),
                            ],
                          )
                        ],
                      )
                    ],
                  ),
                ),
              )
            ],
          ),

          // "86" Stock Toggle Overlay
          Positioned(
            top: 8,
            left: 8,
            child: GestureDetector(
              onTap: () => _toggleAvailability(itemId, isAvailable),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      isAvailable ? Colors.white.withOpacity(0.9) : Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isAvailable ? "In Stock" : "Sold Out",
                  style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isAvailable ? Colors.green : Colors.white),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

// ============================================================================
// 2. ADD/EDIT ITEM BOTTOM SHEET (The Form)
// ============================================================================
class AddEditMenuItemSheet extends StatefulWidget {
  final String hotelId;
  final String restaurantId;
  final Map<String, dynamic>? existingData;
  final String? itemId;

  const AddEditMenuItemSheet({
    super.key,
    required this.hotelId,
    required this.restaurantId,
    this.existingData,
    this.itemId,
  });

  @override
  State<AddEditMenuItemSheet> createState() => _AddEditMenuItemSheetState();
}

class _AddEditMenuItemSheetState extends State<AddEditMenuItemSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  String _selectedCategory = 'Mains';
  final List<String> _categories = [
    'Starters',
    'Mains',
    'Desserts',
    'Drinks',
    'Sides',
    'Specials'
  ];

  bool _isAvailable = true;

  // ADDED: Hotel Menu Context
  final _prepTimeCtrl = TextEditingController();
  final List<String> _availableDietaryTags = [
    'Vegan',
    'Vegetarian',
    'Gluten-Free',
    'Contains Nuts',
    'Spicy',
    'Dairy-Free'
  ];
  final Set<String> _selectedDietaryTags = {};

  File? _imageFile;
  String? _existingImageUrl;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    if (widget.existingData != null) {
      _nameCtrl.text = widget.existingData!['name'] ?? '';
      _descCtrl.text = widget.existingData!['description'] ?? '';
      _priceCtrl.text = widget.existingData!['price']?.toString() ?? '';
      _isAvailable = widget.existingData!['isAvailable'] ?? true;
      _existingImageUrl = widget.existingData!['imageUrl'];
      _prepTimeCtrl.text =
          widget.existingData!['prepTimeMinutes']?.toString() ?? '';
      if (widget.existingData!['dietaryTags'] != null) {
        _selectedDietaryTags
            .addAll(List<String>.from(widget.existingData!['dietaryTags']));
      }

      if (_categories.contains(widget.existingData!['category'])) {
        _selectedCategory = widget.existingData!['category'];
      }
    }
  }

  Future<void> _pickImage() async {
    final picked =
        await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      String? imageUrl = _existingImageUrl;

      // Upload new image if selected
      if (_imageFile != null) {
        if (_existingImageUrl != null &&
            _existingImageUrl!.contains('firebasestorage')) {
          try {
            await FirebaseStorage.instance
                .refFromURL(_existingImageUrl!)
                .delete();
          } catch (e) {
            debugPrint("Could not delete old image: $e");
          }
        }

        final ref = FirebaseStorage.instance
            .ref()
            .child('menu_items')
            .child(widget.restaurantId)
            .child('${DateTime.now().millisecondsSinceEpoch}.jpg');

        // ✅ WEB-SAFE FIX: Use putData with readAsBytes instead of dart:io File
        if (kIsWeb) {
          await ref.putData(await _imageFile!.readAsBytes());
        } else {
          await ref.putFile(_imageFile!);
        }
        imageUrl = await ref.getDownloadURL();
      }

      final itemData = {
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price': double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
        'category': _selectedCategory,
        'isAvailable': _isAvailable,
        'prepTimeMinutes':
            int.tryParse(_prepTimeCtrl.text.trim()) ?? 0, // ADDED
        'dietaryTags': _selectedDietaryTags.toList(), // ADDED
        'imageUrl': imageUrl ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final collection = FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('restaurants')
          .doc(widget.restaurantId)
          .collection('menuItems');

      if (widget.itemId == null) {
        itemData['createdAt'] = FieldValue.serverTimestamp();
        await collection.add(itemData);
      } else {
        await collection.doc(widget.itemId).update(itemData);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // Handle Bar
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Text(widget.itemId == null ? "Create Menu Item" : "Edit Item",
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Image Picker
                    Center(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.grey[900] : Colors.grey[100],
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Colors.grey.withOpacity(0.3),
                                style: BorderStyle.solid),
                          ),
                          child: _imageFile != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: kIsWeb
                                      ? Image.network(_imageFile!.path,
                                          fit: BoxFit.cover)
                                      : Image.file(_imageFile!,
                                          fit: BoxFit.cover))
                              : _existingImageUrl != null &&
                                      _existingImageUrl!.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: CachedNetworkImage(
                                          imageUrl: _existingImageUrl!,
                                          fit: BoxFit.cover))
                                  : Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.camera_alt,
                                            size: 40, color: Colors.grey[400]),
                                        const SizedBox(height: 8),
                                        Text("Add Photo",
                                            style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: Colors.grey)),
                                      ],
                                    ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Category Dropdown
                    Text("Category",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.grey)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                          color: isDark ? Colors.grey[900] : Colors.grey[50],
                          borderRadius: BorderRadius.circular(16)),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedCategory,
                          dropdownColor: theme.cardColor,
                          items: _categories
                              .map((c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c, style: GoogleFonts.poppins())))
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedCategory = val!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Text Inputs
                    _buildInputField(
                        _nameCtrl,
                        "Item Name (e.g. Classic Burger) *",
                        isDark), // ✅ Added *
                    const SizedBox(height: 16),
                    _buildInputField(_descCtrl,
                        "Description (Ingredients, prep style...)", isDark,
                        maxLines:
                            3), // No asterisk here, so description remains optional!
                    const SizedBox(height: 16),
                    _buildInputField(
                        _priceCtrl, "Price (\$) *", isDark, // ✅ Added *
                        isNumber: true),
                    const SizedBox(height: 16),
                    _buildInputField(
                        _prepTimeCtrl, "Prep Time (minutes)", isDark,
                        isNumber: true),
                    const SizedBox(height: 24),

                    Text("Dietary & Allergen Tags",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.grey)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _availableDietaryTags.map((tag) {
                        final isSelected = _selectedDietaryTags.contains(tag);
                        return FilterChip(
                          label: Text(tag,
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark
                                          ? Colors.white
                                          : Colors.black))),
                          selected: isSelected,
                          selectedColor: theme.primaryColor,
                          checkmarkColor: Colors.white,
                          backgroundColor:
                              isDark ? Colors.grey[800] : Colors.grey[200],
                          onSelected: (bool selected) => setState(() => selected
                              ? _selectedDietaryTags.add(tag)
                              : _selectedDietaryTags.remove(tag)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    // Stock Toggle
                    SwitchListTile(
                      title: Text("Currently In Stock",
                          style:
                              GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                      subtitle: Text("Turn off if the kitchen runs out.",
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: Colors.grey)),
                      value: _isAvailable,
                      activeColor: Colors.green,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) => setState(() => _isAvailable = val),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Button
            Container(
              padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24),
              decoration: BoxDecoration(color: theme.cardColor, boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -5))
              ]),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: _isLoading ? null : _saveItem,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text("SAVE MENU ITEM",
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildInputField(TextEditingController ctrl, String hint, bool isDark,
      {bool isNumber = false, int maxLines = 1}) {
    return TextFormField(
      controller: ctrl,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      style: GoogleFonts.poppins(),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey[400]),
        filled: true,
        fillColor: isDark ? Colors.grey[900] : Colors.grey[50],
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      // ✅ FIX: Only require fields if the hint text contains an asterisk (*)
      validator: (v) => hint.contains("*") && (v == null || v.isEmpty)
          ? "This field is required"
          : null,
    );
  }
}

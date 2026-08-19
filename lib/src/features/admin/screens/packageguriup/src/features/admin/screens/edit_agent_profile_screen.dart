// lib/src/features/admin/screens/edit_agent_profile_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_fonts/google_fonts.dart';

// --- Re-using the same theme colors from the dashboard ---
const Color _primaryColor = Color(0xFF0D47A1); // Deep Blue
const Color _lightBackgroundColor = Color(0xFFF4F6F8);

class EditAgentProfileScreen extends StatefulWidget {
  final Map<String, dynamic> agentData;
  const EditAgentProfileScreen({super.key, required this.agentData});

  @override
  State<EditAgentProfileScreen> createState() => _EditAgentProfileScreenState();
}

class _EditAgentProfileScreenState extends State<EditAgentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _descriptionController = TextEditingController();

  XFile? _pickedImageFile;
  String? _existingPhotoUrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.agentData['displayName'] ?? '';
    _phoneController.text = widget.agentData['phoneNumber'] ?? '';
    _descriptionController.text = widget.agentData['description'] ?? '';
    _existingPhotoUrl = widget.agentData['photoURL'];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    try {
      final XFile? image =
          await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (image != null) {
        setState(() {
          _pickedImageFile = image;
        });
      }
    } catch (e) {
      _showSnackBar('Error picking image: $e', isError: true);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("User not logged in.");
      }

      String? newPhotoUrl = _existingPhotoUrl;

      // 1. Upload new image if one was picked
      if (_pickedImageFile != null) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('agent_profile_pictures')
            .child('${user.uid}.jpg');

        await ref.putFile(File(_pickedImageFile!.path));
        newPhotoUrl = await ref.getDownloadURL();
      }

      // 2. Prepare data to update in Firestore
      final Map<String, dynamic> updatedData = {
        'displayName': _nameController.text.trim(),
        'phoneNumber': _phoneController.text.trim(),
        'description': _descriptionController.text.trim(),
        'photoURL': newPhotoUrl,
        'email': user.email // Ensure email is preserved
      };

      // 3. Update via API
      updatedData['id'] = user.uid; // Ensure ID is passed to API payload
      final success = await ApiService.updateUserProfile(updatedData);
      if (!success) throw Exception("Failed to sync profile to API");

      // 4. Update FirebaseAuth profile (optional but good practice)
      await user.updateDisplayName(_nameController.text.trim());
      if (newPhotoUrl != null) {
        await user.updatePhotoURL(newPhotoUrl);
      }

      _showSnackBar('Profile updated successfully!', isError: false);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _showSnackBar('Failed to save profile: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _lightBackgroundColor,
      appBar: AppBar(
        title: Text("Edit Profile",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: _primaryColor,
        elevation: 2,
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child:
                  Center(child: CircularProgressIndicator(color: Colors.white)),
            )
          else
            IconButton(
              icon: const Icon(Icons.save_outlined),
              onPressed: _saveProfile,
              tooltip: "Save Changes",
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // --- Profile Picture Section ---
              Stack(
                children: [
                  CircleAvatar(
                    radius: 70,
                    backgroundColor: Colors.grey.shade300,
                    backgroundImage: _pickedImageFile != null
                        ? FileImage(File(_pickedImageFile!.path))
                            as ImageProvider
                        : (_existingPhotoUrl != null
                            ? NetworkImage(_existingPhotoUrl!)
                            : null),
                    child: _pickedImageFile == null && _existingPhotoUrl == null
                        ? const Icon(Icons.person, size: 70, color: Colors.grey)
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      backgroundColor: _primaryColor,
                      child: IconButton(
                        icon: const Icon(Icons.camera_alt, color: Colors.white),
                        onPressed: _pickImage,
                      ),
                    ),
                  )
                ],
              ),
              const SizedBox(height: 32),

              // --- Form Fields ---
              _buildTextFormField(
                controller: _nameController,
                label: "Full Name",
                icon: Icons.person_outline,
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter your name'
                    : null,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _phoneController,
                label: "Phone Number",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter your phone number'
                    : null,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _descriptionController,
                label: "Short Description (max 400 chars)",
                icon: Icons.description_outlined,
                maxLines: 4,
                maxLength: 400,
              ),
              const SizedBox(height: 20),

              // --- Read-only Email Field ---
              TextFormField(
                initialValue: widget.agentData['email'] ?? 'No email found',
                readOnly: true,
                style: TextStyle(color: Colors.grey.shade600),
                decoration: InputDecoration(
                  labelText: "Email (cannot be changed)",
                  prefixIcon: const Icon(Icons.mail_outline),
                  filled: true,
                  fillColor: Colors.grey.shade200,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper widget for text form fields to reduce code duplication
  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int? maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _primaryColor),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primaryColor, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
      ),
      validator: validator,
    );
  }
}

import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

class EditAgentProfileScreen extends StatefulWidget {
  final Map<String, dynamic> agentData;
  const EditAgentProfileScreen({super.key, required this.agentData});

  @override
  State<EditAgentProfileScreen> createState() => _EditAgentProfileScreenState();
}

class _EditAgentProfileScreenState extends State<EditAgentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  
  // --- CONTROLLERS ---
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _bioController = TextEditingController();
  final _cityController = TextEditingController();
  final _addressController = TextEditingController();

  // --- MEDIA STATES ---
  XFile? _profileImageFile;
  XFile? _coverImageFile;
  String? _existingPhotoUrl;
  String? _existingCoverUrl;
  
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _initializeData() {
    final data = widget.agentData;
    
    // Read using the actual database keys with legacy fallbacks[cite: 8]
    _nameController.text = data['agencyName'] ?? data['name'] ?? data['displayName'] ?? '';
    _phoneController.text = data['phone'] ?? data['phoneNumber'] ?? '';
    _whatsappController.text = data['whatsapp'] ?? data['whatsappNumber'] ?? '';
    _bioController.text = data['bio'] ?? data['description'] ?? '';
    
    // Handle nested or flat location structures[cite: 10]
    _cityController.text = data['location']?['city'] ?? data['city'] ?? '';
    _addressController.text = data['location']?['address'] ?? data['address'] ?? '';

    _existingPhotoUrl = data['profileImageUrl'] ?? data['photoURL'] ?? data['photoUrl'];
    _existingCoverUrl = data['coverPhoto'];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _bioController.dispose();
    _cityController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isCover}) async {
    final ImagePicker picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery, 
        imageQuality: 80
      );
      if (image != null) {
        setState(() {
          if (isCover) {
            _coverImageFile = image;
          } else {
            _profileImageFile = image;
          }
        });
      }
    } catch (e) {
      _showSnackBar('Error picking image: $e', isError: true);
    }
  }

  Future<String?> _uploadImage(XFile file, String folder, String uid) async {
    final ref = FirebaseStorage.instance
        .ref()
        .child(folder)
        .child('${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    
    final metadata = SettableMetadata(contentType: 'image/jpeg');

    if (kIsWeb) {
      await ref.putData(await file.readAsBytes(), metadata);
    } else {
      await ref.putFile(File(file.path), metadata);
    }
    return await ref.getDownloadURL();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("Authentication error. Please log in again.");

      String? newPhotoUrl = _existingPhotoUrl;
      String? newCoverUrl = _existingCoverUrl;

      // 1. Upload new images if picked
      if (_profileImageFile != null) {
        newPhotoUrl = await _uploadImage(_profileImageFile!, 'agent_profile_pictures', user.uid);
      }
      if (_coverImageFile != null) {
        newCoverUrl = await _uploadImage(_coverImageFile!, 'agent_cover_pictures', user.uid);
      }

      // 2. Prepare structured data mapping
      final String updatedName = _nameController.text.trim();
      
      final Map<String, dynamic> updateData = {
        'name': updatedName,
        'agencyName': updatedName,
        'displayName': updatedName, // Legacy fallback[cite: 8]
        'phone': _phoneController.text.trim(),
        'whatsapp': _whatsappController.text.trim(),
        'bio': _bioController.text.trim(),
        'city': _cityController.text.trim(),
        'address': _addressController.text.trim(),
        'location': {
          'city': _cityController.text.trim(),
          'address': _addressController.text.trim(),
        },
        'photoUrl': newPhotoUrl,
        'profileImageUrl': newPhotoUrl, // Legacy fallback[cite: 8]
        'coverPhoto': newCoverUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // 3. Sync to both Collections (Source of Truth)[cite: 8]
      await FirebaseFirestore.instance.collection('agents').doc(user.uid).set(updateData, SetOptions(merge: true));
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(updateData, SetOptions(merge: true));

      // 4. Update core FirebaseAuth profile[cite: 8]
      await user.updateDisplayName(updatedName);
      if (newPhotoUrl != null) await user.updatePhotoURL(newPhotoUrl);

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
        content: Text(message, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: _isSaving 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
        : Form(
            key: _formKey,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildSliverHeader(),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 80), // Space for overlapping avatar
                        
                        _buildSectionHeader("Business Identity"),
                        _buildModernCard(
                          children: [
                            _ModernTextField(
                              controller: _nameController,
                              label: "Agency or Full Name",
                              icon: Icons.business_rounded,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 16),
                            _ModernTextField(
                              controller: _bioController,
                              label: "Professional Bio",
                              icon: Icons.description_outlined,
                              maxLines: 4,
                              maxLength: 500,
                            ),
                          ],
                        ),

                        const SizedBox(height: 32),
                        _buildSectionHeader("Contact Details"),
                        _buildModernCard(
                          children: [
                            _ModernTextField(
                              controller: _phoneController,
                              label: "Primary Phone",
                              icon: Icons.phone_rounded,
                              keyboardType: TextInputType.phone,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 16),
                            _ModernTextField(
                              controller: _whatsappController,
                              label: "WhatsApp Number",
                              icon: Icons.chat_bubble_outline_rounded,
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 16),
                            _ModernTextField(
                              controller: TextEditingController(text: widget.agentData['email'] ?? 'No email found'),
                              label: "Account Email (Locked)",
                              icon: Icons.lock_outline_rounded,
                              enabled: false,
                            ),
                          ],
                        ),

                        const SizedBox(height: 32),
                        _buildSectionHeader("Office Location"),
                        _buildModernCard(
                          children: [
                            _ModernTextField(
                              controller: _cityController,
                              label: "Primary City",
                              icon: Icons.location_city_rounded,
                            ),
                            const SizedBox(height: 16),
                            _ModernTextField(
                              controller: _addressController,
                              label: "Full Street Address",
                              icon: Icons.map_rounded,
                            ),
                          ],
                        ),

                        const SizedBox(height: 48),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              elevation: 8,
                              shadowColor: const Color(0xFF2563EB).withOpacity(0.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            child: Text(
                              "SAVE PROFILE",
                              style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 60),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  // ===========================================================================
  // SUPER MODERN UI BUILDERS
  // ===========================================================================

  Widget _buildSliverHeader() {
    return SliverAppBar(
      expandedHeight: 220.0,
      pinned: true,
      backgroundColor: const Color(0xFF2563EB),
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: Colors.black.withOpacity(0.3),
          child: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            // 1. Cover Photo Background[cite: 10]
            if (_coverImageFile != null)
              Image.file(File(_coverImageFile!.path), fit: BoxFit.cover)
            else if (_existingCoverUrl != null && _existingCoverUrl!.isNotEmpty)
              CachedNetworkImage(imageUrl: _existingCoverUrl!, fit: BoxFit.cover)
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF60A5FA)], begin: Alignment.bottomLeft, end: Alignment.topRight),
                ),
              ),

            // 2. Dark Overlay for Contrast
            Container(color: Colors.black.withOpacity(0.3)),

            // 3. Edit Cover Button
            Positioned(
              top: 60,
              right: 16,
              child: GestureDetector(
                onTap: () => _pickImage(isCover: true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(0.5))),
                  child: Row(
                    children: [
                      const Icon(Icons.edit, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text("Edit Cover", style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),

            // 4. Overlapping Profile Avatar[cite: 10]
            Positioned(
              bottom: -50,
              left: 24,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFF8FAFC), width: 6),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
                    ),
                    child: CircleAvatar(
                      radius: 55,
                      backgroundColor: Colors.grey[200],
                      backgroundImage: _profileImageFile != null 
                          ? FileImage(File(_profileImageFile!.path)) as ImageProvider
                          : (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty ? NetworkImage(_existingPhotoUrl!) : null),
                      child: (_profileImageFile == null && (_existingPhotoUrl == null || _existingPhotoUrl!.isEmpty))
                          ? Icon(Icons.person, size: 50, color: Colors.grey[400])
                          : null,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _pickImage(isCover: false),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 6, right: 6),
                      decoration: BoxDecoration(color: const Color(0xFF2563EB), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                      child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF64748B), letterSpacing: 1.2),
      ),
    );
  }

  Widget _buildModernCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(children: children),
    );
  }
}

// --- REUSABLE MODERN TEXT FIELD ---
class _ModernTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final int? maxLines;
  final int? maxLength;
  final bool enabled;
  final String? Function(String?)? validator;

  const _ModernTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      validator: validator,
      style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, color: enabled ? const Color(0xFF1E293B) : const Color(0xFF94A3B8)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.plusJakartaSans(color: const Color(0xFF94A3B8)),
        prefixIcon: Icon(icon, size: 22, color: enabled ? const Color(0xFF64748B) : const Color(0xFFCBD5E1)),
        filled: true,
        fillColor: enabled ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}
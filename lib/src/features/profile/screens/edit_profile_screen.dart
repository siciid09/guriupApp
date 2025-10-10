import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:country_code_picker/country_code_picker.dart';

class EditProfileScreen extends StatefulWidget {
  final String? initialName;
  final String? initialEmail;
  final String? initialPhoneNumber;

  const EditProfileScreen({
    super.key,
    this.initialName,
    this.initialEmail,
    this.initialPhoneNumber,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController(); // Display only
  final _phoneController =
      TextEditingController(); // For the new "normal" number

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;
  String? _errorMessage;
  String _countryCode = '+252'; // Default country code

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.initialName ?? '';
    _emailController.text = widget.initialEmail ?? 'No email linked';
    // We don't pre-fill the phone controller to avoid complex parsing.
    // The user will see their current number and can enter a new one to change it.
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Handles updating the user's name and phone number in Firestore.
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final user = _auth.currentUser;
    if (user == null) {
      setState(() {
        _errorMessage = 'User not logged in.';
        _isLoading = false;
      });
      return;
    }

    try {
      // A map to hold only the fields that are being changed.
      final Map<String, dynamic> updates = {};

      // --- 1. Update Display Name if it changed ---
      if (user.displayName != _nameController.text.trim()) {
        await user.updateDisplayName(_nameController.text.trim());
        updates['name'] = _nameController.text.trim();
      }

      // --- 2. Update Phone Number in Firestore if it changed ---
      // Construct the new full phone number from the picker and controller.
      // If the controller is empty, treat the new number as an empty string.
      final String newPhoneNumber = _phoneController.text.trim().isNotEmpty
          ? '$_countryCode${_phoneController.text.trim()}'
          : '';

      // Only add the phone number to the updates if it's different
      // from the initial one. This allows clearing the number.
      if (newPhoneNumber != (widget.initialPhoneNumber ?? '')) {
        updates['phoneNumber'] = newPhoneNumber;
      }

      // --- 3. Perform Firestore update only if there are changes ---
      if (updates.isNotEmpty) {
        await _firestore.collection('users').doc(user.uid).update(updates);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated successfully!')),
          );
        }
      }

      // --- 4. Navigate back ---
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on FirebaseAuthException catch (e) {
      // This error is for updating Firebase Auth display name
      setState(() {
        _errorMessage = e.message ?? 'Failed to update profile name.';
        _isLoading = false;
      });
    } catch (e) {
      // This error is for the Firestore update
      setState(() {
        _errorMessage = 'An unexpected error occurred: ${e.toString()}';
        _isLoading = false;
      });
    } finally {
      if (mounted) {
        // Ensure loading state is turned off if an error occurs.
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Edit Profile"),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Colors.grey[800]),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Update Your Information',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),

                // Name Field
                _buildCustomTextFormField(
                  controller: _nameController,
                  label: 'Full Name',
                  icon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().length < 3) {
                      return 'Please enter your full name.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Email Field (Read-only)
                _buildCustomTextFormField(
                  controller: _emailController,
                  label: 'Email Address',
                  icon: Icons.email_outlined,
                  readOnly: true,
                ),
                const SizedBox(height: 16),

                // Display current phone number
                if (widget.initialPhoneNumber != null &&
                    widget.initialPhoneNumber!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Text(
                      'Current phone: ${widget.initialPhoneNumber}',
                      style: GoogleFonts.poppins(
                          fontSize: 14, color: Colors.grey.shade700),
                    ),
                  ),

                // New Phone Number Field (now a simple, non-auth field)
                _buildCustomTextFormField(
                  controller: _phoneController,
                  label: 'New Phone Number (Optional)',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    // You can add more specific validation, e.g., for length or format.
                    if (value != null && value.trim().isNotEmpty) {
                      if (int.tryParse(value.trim()) == null) {
                        return 'Please enter a valid number.';
                      }
                    }
                    return null; // It's optional, so null is fine for empty.
                  },
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) _buildErrorMessage(),
                const SizedBox(height: 8),

                // Save Changes Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 5,
                    shadowColor:
                        Theme.of(context).primaryColor.withOpacity(0.4),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 3, color: Colors.white))
                      : Text('Save Changes',
                          style: GoogleFonts.poppins(
                              fontSize: 18, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Reusable Custom TextFormField Widget
  Widget _buildCustomTextFormField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool readOnly = false,
  }) {
    // Determine if the country code picker should be shown
    bool showCountryPicker = label.contains('Phone');

    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      decoration: InputDecoration(
        labelText: label,
        hintText: label,
        hintStyle: GoogleFonts.poppins(color: Colors.grey.shade600),
        filled: true,
        fillColor: readOnly ? Colors.grey.shade200 : Colors.grey.shade50,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        prefixIcon: Icon(icon, color: Colors.grey.shade500),
        suffixIcon: showCountryPicker && !readOnly
            ? CountryCodePicker(
                onChanged: (country) =>
                    setState(() => _countryCode = country.dialCode!),
                initialSelection: 'SO', // Somalia
                favorite: const ['+252', 'SO', '+251', 'ET', '+254', 'KE'],
                textStyle: GoogleFonts.poppins(color: Colors.black87),
                showCountryOnly: false,
                showOnlyCountryWhenClosed: false,
                alignLeft: false,
              )
            : null,
      ),
      keyboardType: keyboardType,
      validator: validator,
      textCapitalization: textCapitalization,
      style: GoogleFonts.poppins(
          color: readOnly ? Colors.grey.shade700 : Colors.black87),
    );
  }

  Widget _buildErrorMessage() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Text(
        _errorMessage!,
        textAlign: TextAlign.center,
        style:
            GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.w600),
      ),
    );
  }
}

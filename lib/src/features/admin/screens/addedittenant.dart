import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:intl/intl.dart';

class AddEditTenantScreen extends StatefulWidget {
  final String? tenantId;
  final Map<String, dynamic>? tenantData;

  /// If [tenantId] and [tenantData] are provided, the form switches to Edit Mode.
  /// If they are null, it operates in Add Mode.
  const AddEditTenantScreen({super.key, this.tenantId, this.tenantData});

  @override
  State<AddEditTenantScreen> createState() => _AddEditTenantScreenState();
}

class _AddEditTenantScreenState extends State<AddEditTenantScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  bool _isSaving = false;

  bool get _isEditMode => widget.tenantId != null && widget.tenantData != null;

  // --- CONTROLLERS: Personal Info ---
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _idNumberCtrl;

  // --- CONTROLLERS: Lease & Property Info ---
  late TextEditingController _unitNumberCtrl;
  late TextEditingController _rentAmountCtrl;
  late TextEditingController _depositAmountCtrl;

  // --- CONTROLLERS: Guarantor Info ---
  late TextEditingController _guarantorNameCtrl;
  late TextEditingController _guarantorPhoneCtrl;
  late TextEditingController _guarantorRelationCtrl;
  late TextEditingController _guarantorIdCtrl;

  late TextEditingController _notesCtrl;

  // --- STATE VARIABLES ---
  String _selectedGender = 'Male';
  String _selectedIdType = 'National ID';
  DateTime? _dob;
  DateTime? _leaseStart;
  DateTime? _leaseEnd;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _initializeData() {
    final data = widget.tenantData ?? {};
    final guarantor = data['guarantor'] as Map<String, dynamic>? ?? {};

    // Initialize Controllers
    _nameCtrl = TextEditingController(text: data['name'] ?? '');
    _phoneCtrl = TextEditingController(text: data['phone'] ?? '');
    _emailCtrl = TextEditingController(text: data['email'] ?? '');
    _idNumberCtrl = TextEditingController(text: data['idNumber'] ?? '');

    _unitNumberCtrl = TextEditingController(text: data['unitNumber'] ?? '');
    _rentAmountCtrl =
        TextEditingController(text: (data['rentAmount'] ?? '').toString());
    _depositAmountCtrl =
        TextEditingController(text: (data['depositAmount'] ?? '').toString());

    _guarantorNameCtrl = TextEditingController(text: guarantor['name'] ?? '');
    _guarantorPhoneCtrl = TextEditingController(text: guarantor['phone'] ?? '');
    _guarantorRelationCtrl =
        TextEditingController(text: guarantor['relation'] ?? '');
    _guarantorIdCtrl = TextEditingController(text: guarantor['idNumber'] ?? '');

    _notesCtrl = TextEditingController(text: data['notes'] ?? '');

    // Initialize Dropdowns and Dates
    if (data['gender'] != null &&
        ['Male', 'Female', 'Other'].contains(data['gender'])) {
      _selectedGender = data['gender'];
    }
    if (data['idType'] != null &&
        ['National ID', 'Passport', 'Driver\'s License']
            .contains(data['idType'])) {
      _selectedIdType = data['idType'];
    }

    // Parse ISO strings safely back into Dates
    _dob = data['dob'] != null ? DateTime.tryParse(data['dob'].toString()) : null;
    _leaseStart = data['leaseStart'] != null ? DateTime.tryParse(data['leaseStart'].toString()) : null;
    _leaseEnd = data['leaseEnd'] != null ? DateTime.tryParse(data['leaseEnd'].toString()) : null;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _idNumberCtrl.dispose();
    _unitNumberCtrl.dispose();
    _rentAmountCtrl.dispose();
    _depositAmountCtrl.dispose();
    _guarantorNameCtrl.dispose();
    _guarantorPhoneCtrl.dispose();
    _guarantorRelationCtrl.dispose();
    _guarantorIdCtrl.dispose();
    _notesCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // --- DATE PICKER HELPER ---
  Future<void> _selectDate(
      BuildContext context, bool isDob, bool isStart) async {
    final DateTime initialDate = isDob
        ? (_dob ?? DateTime(2000))
        : (isStart
            ? (_leaseStart ?? DateTime.now())
            : (_leaseEnd ?? DateTime.now()));

    final DateTime firstDate = isDob ? DateTime(1900) : DateTime(2000);
    final DateTime lastDate = isDob ? DateTime.now() : DateTime(2100);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: const Color(0xFF2563EB),
              onPrimary: Colors.white,
              onSurface: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isDob) {
          _dob = picked;
        } else if (isStart) {
          _leaseStart = picked;
        } else {
          _leaseEnd = picked;
        }
      });
    }
  }

  // --- SUBMIT LOGIC ---
  Future<void> _submitTenant() async {
    if (!_formKey.currentState!.validate()) {
      _scrollToTop();
      return;
    }

    // Lease date validation removed

    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final agentId = user?.uid ?? 'unknown_agent';

      // Construct Data Payload (Dates formatted for JSON API)
      final tenantData = {
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'gender': _selectedGender,
        'dob': _dob?.toIso8601String(),
        'idType': _selectedIdType,
        'idNumber': _idNumberCtrl.text.trim(),
        'unitNumber': _unitNumberCtrl.text.trim(),
        'rentAmount': num.tryParse(_rentAmountCtrl.text.trim()) ?? 0,
        'depositAmount': num.tryParse(_depositAmountCtrl.text.trim()) ?? 0,
        'leaseStart': _leaseStart?.toIso8601String(),
        'leaseEnd': _leaseEnd?.toIso8601String(),
        'guarantor': {
          'name': _guarantorNameCtrl.text.trim(),
          'phone': _guarantorPhoneCtrl.text.trim(),
          'relation': _guarantorRelationCtrl.text.trim(),
          'idNumber': _guarantorIdCtrl.text.trim(),
        },
        'notes': _notesCtrl.text.trim(),
      };

      tenantData['agentId'] = agentId;
      tenantData['status'] = 'active';

      bool success;
      if (_isEditMode) {
        tenantData['id'] = widget.tenantId;
        success = await ApiService.saveTenant(tenantData, isUpdate: true);
      } else {
        success = await ApiService.saveTenant(tenantData, isUpdate: false);
      }

      if (!mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditMode ? "Tenant Updated Successfully!" : "Tenant Added Successfully!"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to save tenant to server."), backgroundColor: Colors.red),
        );
        setState(() => _isSaving = false);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error saving tenant: $e"), backgroundColor: Colors.red),
      );
      setState(() => _isSaving = false);
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA);
    final surfaceColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: textColor),
          title: Text(
            _isEditMode ? "Edit Tenant Profile" : "Add New Tenant",
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ),
        body: Form(
          key: _formKey,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildModernSectionHeader(
                    "Personal Information", Icons.person_outline, textColor),
                _buildCardWrapper(
                  surfaceColor,
                  Column(
                    children: [
                      _buildTextField(
                          controller: _nameCtrl,
                          label: "Full Name",
                          icon: Icons.badge_outlined,
                          isDark: isDark,
                          validator: (v) => v!.isEmpty ? "Required" : null),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                              child: _buildTextField(
                                  controller: _phoneCtrl,
                                  label: "Phone Number",
                                  icon: Icons.phone_outlined,
                                  keyboardType: TextInputType.phone,
                                  isDark: isDark,
                                  validator: (v) =>
                                      v!.isEmpty ? "Required" : null)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildDropdown(
                              value: _selectedGender,
                              items: ['Male', 'Female', 'Other'],
                              label: "Gender",
                              icon: Icons.people_outline,
                              isDark: isDark,
                              onChanged: (v) =>
                                  setState(() => _selectedGender = v!),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                          controller: _emailCtrl,
                          label: "Email Address (Optional)",
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          isDark: isDark),
                      const SizedBox(height: 16),
                      _buildDatePickerField(
                          label: "Date of Birth",
                          date: _dob,
                          icon: Icons.cake_outlined,
                          isDark: isDark,
                          onTap: () => _selectDate(context, true, false)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                _buildModernSectionHeader(
                    "Identification", Icons.credit_card_outlined, textColor),
                _buildCardWrapper(
                  surfaceColor,
                  Column(
                    children: [
                      _buildDropdown(
                        value: _selectedIdType,
                        items: ['National ID', 'Passport', 'Driver\'s License'],
                        label: "Document Type",
                        icon: Icons.folder_shared_outlined,
                        isDark: isDark,
                        onChanged: (v) => setState(() => _selectedIdType = v!),
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                          controller: _idNumberCtrl,
                          label: "ID / Document Number (Optional)",
                          icon: Icons.numbers,
                          isDark: isDark),
                    ],
                  ),
                ),
                // Lease Details UI completely removed
                const SizedBox(height: 24),

                _buildModernSectionHeader(
                    "Guarantor Details", Icons.security_outlined, textColor),
                _buildCardWrapper(
                  surfaceColor,
                  Column(
                    children: [
                      _buildTextField(
                          controller: _guarantorNameCtrl,
                          label: "Guarantor Name",
                          icon: Icons.person,
                          isDark: isDark,
                          validator: (v) => v!.isEmpty ? "Required" : null),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                              child: _buildTextField(
                                  controller: _guarantorPhoneCtrl,
                                  label: "Phone",
                                  icon: Icons.phone,
                                  keyboardType: TextInputType.phone,
                                  isDark: isDark,
                                  validator: (v) =>
                                      v!.isEmpty ? "Required" : null)),
                          const SizedBox(width: 16),
                          Expanded(
                              child: _buildTextField(
                                  controller: _guarantorRelationCtrl,
                                  label: "Relation",
                                  icon: Icons.family_restroom,
                                  isDark: isDark,
                                  validator: (v) =>
                                      v!.isEmpty ? "Required" : null)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                          controller: _guarantorIdCtrl,
                          label: "Guarantor ID Number",
                          icon: Icons.badge,
                          isDark: isDark),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                _buildModernSectionHeader(
                    "Additional Information", Icons.notes, textColor),
                _buildCardWrapper(
                  surfaceColor,
                  _buildTextField(
                      controller: _notesCtrl,
                      label: "Internal Notes / Comments",
                      icon: Icons.comment_outlined,
                      maxLines: 3,
                      isDark: isDark),
                ),
                const SizedBox(height: 40),

                // --- SUBMIT BUTTON ---
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 4,
                      shadowColor: const Color(0xFF2563EB).withOpacity(0.4),
                    ),
                    onPressed: _isSaving ? null : _submitTenant,
                    child: _isSaving
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.5))
                        : Text(
                            _isEditMode ? "SAVE CHANGES" : "ONBOARD TENANT",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- UI HELPERS ---

  Widget _buildModernSectionHeader(
      String title, IconData icon, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF2563EB)),
          const SizedBox(width: 10),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardWrapper(Color surfaceColor, Widget child) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: child,
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final fillColor =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF1F5F9);
    final iconColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: GoogleFonts.plusJakartaSans(
        color: isDark ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            GoogleFonts.plusJakartaSans(color: Colors.grey[500], fontSize: 14),
        prefixIcon: Icon(icon, size: 20, color: iconColor),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required String label,
    required IconData icon,
    required bool isDark,
    required void Function(String?) onChanged,
  }) {
    final fillColor =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF1F5F9);
    final iconColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return DropdownButtonFormField<String>(
      value: value,
      dropdownColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
      style: GoogleFonts.plusJakartaSans(
        color: isDark ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            GoogleFonts.plusJakartaSans(color: Colors.grey[500], fontSize: 14),
        prefixIcon: Icon(icon, size: 20, color: iconColor),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      ),
      items:
          items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required DateTime? date,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final fillColor =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF1F5F9);
    final iconColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final displayDate =
        date != null ? DateFormat('MMM dd, yyyy').format(date) : '';

    return GestureDetector(
      onTap: onTap,
      child: AbsorbPointer(
        child: TextFormField(
          controller: TextEditingController(text: displayDate),
          style: GoogleFonts.plusJakartaSans(
            color: isDark ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: GoogleFonts.plusJakartaSans(
                color: Colors.grey[500], fontSize: 14),
            prefixIcon: Icon(icon, size: 20, color: iconColor),
            filled: true,
            fillColor: fillColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            hintText: "Select Date",
            hintStyle: GoogleFonts.plusJakartaSans(color: Colors.grey[500]),
          ),
        ),
      ),
    );
  }
}
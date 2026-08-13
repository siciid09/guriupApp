import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentPage extends StatefulWidget {
  final double amount;
  final String planId; // e.g., 'hotel_premium' or 'agent_premium'
  final String planName; // e.g., 'Hotel Pro'

  const PaymentPage({
    super.key,
    required this.amount,
    required this.planId,
    required this.planName,
  });

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  // --- STATE CONTROLLERS ---
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _businessNameController = TextEditingController();
  final TextEditingController _businessTypeController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _businessNameController.dispose();
    _businessTypeController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // 1. FETCH DATA FROM FIREBASE (AUTO-FILL)
  // ===========================================================================
  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data()!;
          final role = data['role'] ?? 'user';

          setState(() {
            _nameController.text = data['name'] ?? user.displayName ?? '';
            _phoneController.text = data['phoneNumber'] ?? data['phone'] ?? '';

            if (role == 'hoadmin') {
              _businessTypeController.text = 'Hotel / Accommodation';
              _businessNameController.text =
                  data['hotelName'] ?? data['agencyName'] ?? '';
            } else if (role == 'reagent') {
              _businessTypeController.text = 'Real Estate Agency';
              _businessNameController.text = data['agencyName'] ?? '';
            } else {
              _businessTypeController.text = 'Independent Agent';
            }

            _locationController.text = data['city'] ?? '';
          });
        }
      } catch (e) {
        debugPrint("Error loading user data: $e");
      }
    }
    setState(() => _isLoading = false);
  }

  // ===========================================================================
  // 2. SUBMIT ORDER & REDIRECT TO WHATSAPP
  // ===========================================================================
  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final user = FirebaseAuth.instance.currentUser;
    final String uid = user?.uid ?? 'guest';
    final String supportPhone = "252653227084"; // Your WhatsApp Number

    try {
      // 1. SAVE TO FIREBASE 'orders' COLLECTION
      final orderData = {
        'userId': uid,
        'planId': widget.planId,
        'planName': widget.planName,
        'amount': widget.amount,
        'customerName': _nameController.text.trim(),
        'businessName': _businessNameController.text.trim(),
        'businessType': _businessTypeController.text.trim(),
        'contactPhone': _phoneController.text.trim(),
        'location': _locationController.text.trim(),
        'status': 'pending_whatsapp',
        'createdAt': FieldValue.serverTimestamp(),
      };

      final docRef =
          await FirebaseFirestore.instance.collection('orders').add(orderData);

      // 2. FORMAT WHATSAPP MESSAGE (~100 words detailed request)
      final String message = "Hello GuriUp Support! 👋\n\n"
          "I would like to activate my Premium Plan manually. Here are my details:\n\n"
          "🛒 *ORDER SUMMARY*\n"
          "• Order ID: ${docRef.id.substring(0, 8).toUpperCase()}\n"
          "• Plan Requested: ${widget.planName}\n"
          "• Price: \$${widget.amount}\n\n"
          "👤 *MY DETAILS*\n"
          "• Name: ${_nameController.text.trim()}\n"
          "• Business Type: ${_businessTypeController.text.trim()}\n"
          "• Business Name: ${_businessNameController.text.trim()}\n"
          "• Contact Phone: ${_phoneController.text.trim()}\n"
          "• Location: ${_locationController.text.trim()}\n\n"
          "Please guide me on how to complete the payment via Zaad/eDahab so my account can be verified and unlocked immediately. Thank you!";

      final String encodedMessage = Uri.encodeComponent(message);
      final Uri whatsappUri =
          Uri.parse("https://wa.me/$supportPhone?text=$encodedMessage");

      // 3. LAUNCH WHATSAPP
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);

        // Show Success Dialog after launching
        if (mounted) {
          _showSuccessDialog();
        }
      } else {
        _showSnack("WhatsApp is not installed on this device.", isError: true);
      }
    } catch (e) {
      _showSnack("An error occurred. Please try again.", isError: true);
      debugPrint("Order Error: $e");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ===========================================================================
  // 3. UI BUILDING
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text("Manual Activation",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600, color: Colors.black)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- HEADER CARD ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0164E5), Color(0xFF004CB3)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF0164E5).withOpacity(0.3),
                        blurRadius: 15,
                        offset: const Offset(0, 5))
                  ],
                ),
                child: Column(
                  children: [
                    Text("Selected Plan",
                        style: GoogleFonts.poppins(
                            color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 5),
                    Text(widget.planName,
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                            color: Colors.white)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20)),
                      child: Text("\$${widget.amount.toStringAsFixed(2)}",
                          style: GoogleFonts.montserrat(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              Text("Confirm Your Details",
                  style: GoogleFonts.montserrat(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                  "We will send this information to our support team via WhatsApp to instantly upgrade your account.",
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: Colors.grey[600])),
              const SizedBox(height: 20),

              // --- FORM FIELDS ---
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 15,
                        offset: const Offset(0, 5))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildModernField(
                        _nameController, "Your Name", Icons.person_outline),
                    const SizedBox(height: 16),
                    _buildModernField(_businessTypeController, "Business Type",
                        Icons.category_outlined),
                    const SizedBox(height: 16),
                    _buildModernField(_businessNameController,
                        "Business / Hotel Name", Icons.business_outlined),
                    const SizedBox(height: 16),
                    _buildModernField(
                        _phoneController, "Contact Phone", Icons.phone_outlined,
                        isPhone: true),
                    const SizedBox(height: 16),
                    _buildModernField(_locationController, "City / Location",
                        Icons.location_on_outlined),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // --- SUBMIT BUTTON ---
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366), // WhatsApp Green
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 5,
                    shadowColor: const Color(0xFF25D366).withOpacity(0.4),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.chat_bubble_outline, size: 22),
                            const SizedBox(width: 10),
                            Text("Send Order via WhatsApp",
                                style: GoogleFonts.montserrat(
                                    fontSize: 15, fontWeight: FontWeight.bold)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // --- MODERN FIELD HELPER ---
  Widget _buildModernField(
      TextEditingController controller, String label, IconData icon,
      {bool isPhone = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      style: GoogleFonts.poppins(
          fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
            color: Colors.grey[600],
            fontSize: 13,
            fontWeight: FontWeight.normal),
        filled: true,
        fillColor: Colors.grey.shade50,
        prefixIcon: Icon(icon, color: Colors.grey[400], size: 20),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF0164E5), width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      validator: (value) =>
          value == null || value.isEmpty ? "Required field" : null,
    );
  }

  // --- DIALOGS ---
  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF25D366), size: 60),
            const SizedBox(height: 16),
            Text("Order Sent!",
                style: GoogleFonts.montserrat(
                    fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
                "Our support team will process your payment on WhatsApp and upgrade your account immediately.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: Colors.grey[700])),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx); // Close dialog
                  Navigator.pop(context); // Go back to previous screen
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0164E5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text("BACK TO APP",
                    style: GoogleFonts.poppins(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins()),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }
}
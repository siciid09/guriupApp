// lib/src/features/auth/screens/signup.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/auth/screens/wrapper.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:guriup/src/features/propert/screens/main_container.dart';

// Modern Vibrant Blue Constants
const Color kPrimaryBlue = Color(0xFF0062EA); // Modern vivid blue to match the theme
const Color kPrimaryBlueLight = Color(0xFFE0E7FF);
const Color kSurfaceColor = Color(0xFFF4F7FE);

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _googleCompletionFormKey = GlobalKey<FormState>();

  // --- CONTROLLERS ---
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _referralController = TextEditingController();
  final _otpController = TextEditingController();

  // --- GOOGLE COMPLETION CONTROLLERS ---
  final _agencyNameController = TextEditingController();
  final _cityController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _bioController = TextEditingController();

  // --- FIREBASE ---
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // --- STATE ---
  bool _isLoginMode = false;
  bool _isLoading = false;
  String? _errorMessage;

  // --- EMAIL VERIFICATION STATE ---
  bool _isEmailVerificationMode = false;
  String _emailSentTo = '';
  Timer? _timer;
  int _start = 60;

  // --- GOOGLE COMPLETION STATE ---
  bool _isGoogleCompletionMode = false;
  int _googleCompletionStep = 1;
  String _selectedRole = 'user';
  String _selectedSpecialty = 'Residential';
  User? _tempGoogleUser;

  @override
  void initState() {
    super.initState();
    _loadSavedReferralCode();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _referralController.dispose();
    _otpController.dispose();
    _agencyNameController.dispose();
    _cityController.dispose();
    _whatsappController.dispose();
    _bioController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // ===========================================================================
  // 1. SMART REFERRAL TRACKER (AUTO-FILL)
  // ===========================================================================
  Future<void> _loadSavedReferralCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString('saved_referral_code');
      if (savedCode != null && savedCode.isNotEmpty) {
        setState(() {
          _referralController.text = savedCode;
        });
      }
    } catch (e) {
      debugPrint("Error loading referral code: $e");
    }
  }

  Future<void> _processReferral(String newUserId, String newUserName) async {
    final String code = _referralController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    try {
      final query = await _firestore
          .collection('users')
          .where('referralCode', isEqualTo: code)
          .get();
      if (query.docs.isEmpty) return;

      final referrerId = query.docs.first.id;

      await _firestore.collection('referrals').add({
        'referrerId': referrerId,
        'inviteeId': newUserId,
        'inviteeName': newUserName,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_referral_code');
    } catch (e) {
      debugPrint("Referral Error: $e");
    }
  }

  // ===========================================================================
  // 2. CONTACT FORMATTING (PHONE)
  // ===========================================================================
  String _formatContact(String input) {
    String t = input.trim();
    if (!t.startsWith('+')) {
      if (t.startsWith('0')) t = t.substring(1);
      if (!t.startsWith('252')) t = '252$t';
      t = '+$t';
    }
    return t;
  }

  // ===========================================================================
  // 3. MAIN SUBMIT LOGIC (LOGIN vs EMAIL REGISTER)
  // ===========================================================================
  void _startTimer() {
    _start = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (_start == 0) {
        setState(() => timer.cancel());
      } else {
        setState(() => _start--);
      }
    });
  }

  Future<void> _submitAuth() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final String email = _emailController.text.trim();
    final String password = _passwordController.text;

    try {
      if (_isLoginMode) {
        UserCredential result = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        User? user = result.user;
        if (user != null) {
          if (!user.emailVerified) {
            await _auth.signOut();
            setState(() {
              _emailSentTo = email;
              _isEmailVerificationMode = true;
              _isLoading = false;
              _errorMessage = null;
            });
            _startTimer();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Account not verified. Please check your email."),
                  backgroundColor: Colors.redAccent,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
            return;
          } else {
            await ApiService.updateUserProfile({
              'id': user.uid,
              'emailVerified': true
            });
            _goToHome();
          }
        }
      } else {
        UserCredential result = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        User? user = result.user;
        if (user != null) {
          await user.updateDisplayName(_nameController.text.trim());
          await _createUserDoc(user);
          await user.sendEmailVerification();
          await _auth.signOut();

          setState(() {
            _emailSentTo = email;
            _isEmailVerificationMode = true;
            _isLoading = false;
            _errorMessage = null;
          });
          _startTimer();
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? "Authentication failed.";
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _resendVerificationEmail() async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      await result.user?.sendEmailVerification();
      await _auth.signOut();

      _startTimer();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('email_resent_success') ?? "Verification email resent!",
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: GoogleFonts.poppins(color: Colors.white)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // 5. FIRESTORE & GOOGLE
  // ===========================================================================
  Future<void> _createUserDoc(User user) async {
    String displayName = _nameController.text.trim();
    if (displayName.isEmpty) displayName = user.displayName ?? "User";

    String phone = _phoneController.text.trim().isNotEmpty
        ? _formatContact(_phoneController.text)
        : (user.phoneNumber ?? "");

    final payload = {
      'firebaseUid': user.uid,
      'email': _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : (user.email ?? ""),
      'phone': phone,
      'fullName': displayName,
      'role': 'user',
      'authMethod': 'email_password'
    };

    await ApiService.registerUser(payload);
    await _processReferral(user.uid, displayName);
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        setState(() => _isLoading = false);
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user != null) {
        final userData = await ApiService.getUserProfile(userCredential.user!.uid);

        if (userData == null) {
          if (!mounted) return;
          setState(() {
            _tempGoogleUser = userCredential.user;
            _isGoogleCompletionMode = true;
            _isLoading = false;
          });
        } else {
          if (!mounted) return;
          // FIX: Stop the infinite loading spinner for returning users
          setState(() {
             _isLoading = false; 
          });
          _goToHome();
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _submitGoogleProfile() async {
    if (!_googleCompletionFormKey.currentState!.validate()) return;

    if (_selectedRole == 'reagent' && _googleCompletionStep == 1) {
      setState(() => _googleCompletionStep = 2);
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_tempGoogleUser == null) throw Exception("Session expired.");

      if (_passwordController.text.isNotEmpty && _tempGoogleUser!.email != null) {
        try {
          final emailCred = EmailAuthProvider.credential(
            email: _tempGoogleUser!.email!,
            password: _passwordController.text,
          );
          await _tempGoogleUser!.linkWithCredential(emailCred);
        } catch (e) {
          debugPrint("Note: Password link failed or already linked: $e");
        }
      }

      final phone = _formatContact(_phoneController.text);
      final agencyName = _agencyNameController.text.trim();
      final slug = _selectedRole == 'reagent'
          ? agencyName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          : '';

      final payload = {
        'firebaseUid': _tempGoogleUser!.uid,
        'email': _tempGoogleUser!.email ?? "",
        'fullName': _tempGoogleUser!.displayName ?? "User",
        'phone': phone,
        'role': _selectedRole,
        'authMethod': 'google',
        'photoUrl': _tempGoogleUser!.photoURL ?? "",
        'slug': slug,
      };

      if (_selectedRole == 'reagent') {
        payload['businessName'] = agencyName;
        payload['city'] = _cityController.text.trim();
        payload['whatsappNumber'] = _formatContact(_whatsappController.text);
        payload['bio'] = _bioController.text.trim();
        payload['specialty'] = _selectedSpecialty;
      }

      await ApiService.registerUser(payload);
      await _processReferral(_tempGoogleUser!.uid, _tempGoogleUser!.displayName ?? "User");
      _goToHome();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }
 
  void _goToHome() {
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  // ===========================================================================
  // 6. FORGOT PASSWORD FLOW
  // ===========================================================================
  void _showEmailResetDialog() {
    final tc = TextEditingController(text: _emailController.text);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            shape: BoxShape.rectangle,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Reset Password",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: isDarkMode ? Colors.grey[400] : Colors.grey),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                "Enter your email address and we'll send you a link to reset your password.",
                style: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[400] : Colors.grey[600], fontSize: 14),
              ),
              const SizedBox(height: 24),
              _buildTextField(
                controller: tc,
                hint: "Email Address",
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                isDarkMode: isDarkMode,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: () async {
                    if (tc.text.isEmpty || !tc.text.contains('@')) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Please enter a valid email"), backgroundColor: Colors.red),
                      );
                      return;
                    }
                    try {
                      await _auth.sendPasswordResetEmail(email: tc.text.trim());
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Reset link sent!"), backgroundColor: Colors.green),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    "Send Link",
                    style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 7. BUILD UI (ROUTER & MODERN LAYOUT)
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF121212) : kSurfaceColor,
      body: Stack(
        children: [
          // 🎨 MODERN BACKGROUND: Uses the requested vivid blue aesthetic
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight * 0.45,
            child: Container(
              decoration: const BoxDecoration(
                color: kPrimaryBlue,
                image: DecorationImage(
                  image: AssetImage('image_1001a2.png'),
                  fit: BoxFit.cover,
                  opacity: 0.9, // Blend seamlessly with primary blue
                ),
              ),
            ),
          ),
          
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Custom App Bar Over Blue Background
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                    onPressed: () async {
                      if (_isGoogleCompletionMode && _googleCompletionStep == 2) {
                        setState(() => _googleCompletionStep = 1);
                      } else if (_isGoogleCompletionMode) {
                        await _auth.signOut();
                        await _googleSignIn.signOut();
                        setState(() {
                          _isGoogleCompletionMode = false;
                          _tempGoogleUser = null;
                          _isLoading = false;
                          _errorMessage = null;
                        });
                      } else if (_isEmailVerificationMode) {
                        setState(() {
                          _isEmailVerificationMode = false;
                          _isLoading = false;
                          _errorMessage = null;
                        });
                      } else {
                        Navigator.pop(context);
                      }
                    },
                  ),
                ),
                
                // Header Text over Blue
                Padding(
                  padding: const EdgeInsets.only(left: 32.0, right: 32.0, top: 10.0, bottom: 30.0),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Column(
                      key: ValueKey<bool>(_isLoginMode || _isEmailVerificationMode || _isGoogleCompletionMode),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEmailVerificationMode 
                              ? (context.tr('verify_email_title') ?? "Check Email") 
                              : _isGoogleCompletionMode 
                                  ? (_googleCompletionStep == 1 ? "Complete Profile 🚀" : "Agency Details 🏢")
                                  : _isLoginMode
                                      ? "${context.tr('welcome_back') ?? 'Welcome Back'}"
                                      : "${context.tr('create_account') ?? 'Create Account'}",
                          style: GoogleFonts.poppins(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isEmailVerificationMode 
                              ? "We've sent a link to secure your account."
                              : _isGoogleCompletionMode 
                                  ? "Just a few more details to get started."
                                  : _isLoginMode
                                      ? (context.tr('login_subtitle') ?? "Login to manage your listings & bookings")
                                      : (context.tr('signup_subtitle') ?? "Join the premium platform for homes & hotels"),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.white.withOpacity(0.85),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Modern Floating Card Container
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 32.0),
                    decoration: BoxDecoration(
                      color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(40),
                        topRight: Radius.circular(40),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 30,
                          offset: const Offset(0, -10),
                        ),
                      ],
                    ),
                    child: _isEmailVerificationMode
                        ? _buildEmailVerificationScreen(isDarkMode)
                        : _isGoogleCompletionMode
                            ? _buildGoogleCompletionScreen(isDarkMode)
                            : _buildMainAuthScreen(isDarkMode),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- GOOGLE COMPLETION SCREEN ---
  Widget _buildGoogleCompletionScreen(bool isDarkMode) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 10.0),
      child: Form(
        key: _googleCompletionFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_googleCompletionStep == 1) ...[
              Row(
                children: [
                  _buildRoleCard("User", Icons.person_outline, 'user', isDarkMode),
                  const SizedBox(width: 12),
                  _buildRoleCard("Agent", Icons.business_center_outlined, 'reagent', isDarkMode),
                  const SizedBox(width: 12),
                  _buildRoleCard("Hotel", Icons.domain, 'hoadmin', isDarkMode),
                ],
              ),
              const SizedBox(height: 32),

              _buildTextField(
                controller: _phoneController,
                hint: context.tr('phone_number_hint') ?? "Phone Number",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                isDarkMode: isDarkMode,
              ),
              const SizedBox(height: 20),

              _buildTextField(
                controller: _passwordController,
                hint: context.tr('password') ?? "Create Password",
                icon: Icons.lock_outline,
                isPassword: true,
                isDarkMode: isDarkMode,
              ),
            ],
            if (_googleCompletionStep == 2) ...[
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 110,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.withOpacity(0.2)),
                        borderRadius: BorderRadius.circular(20),
                        color: isDarkMode ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt_outlined, color: Colors.grey[400], size: 28),
                          const SizedBox(height: 8),
                          Text("Profile Photo *", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Container(
                      height: 110,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.withOpacity(0.2)),
                        borderRadius: BorderRadius.circular(20),
                        color: isDarkMode ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.image_outlined, color: Colors.grey[400], size: 28),
                          const SizedBox(height: 8),
                          Text("Cover Photo", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildTextField(controller: _agencyNameController, hint: "Agency Name *", icon: Icons.business, isDarkMode: isDarkMode),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: _buildTextField(controller: _cityController, hint: "City *", icon: Icons.location_city, isDarkMode: isDarkMode)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildTextField(controller: _whatsappController, hint: "WhatsApp *", icon: Icons.message_outlined, keyboardType: TextInputType.phone, isDarkMode: isDarkMode)),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                decoration: BoxDecoration(
                  color: isDarkMode ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDarkMode ? Colors.transparent : Colors.grey[200]!),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSpecialty,
                    isExpanded: true,
                    dropdownColor: isDarkMode ? const Color(0xFF252525) : Colors.white,
                    style: GoogleFonts.poppins(color: isDarkMode ? Colors.white : Colors.black, fontSize: 15, fontWeight: FontWeight.w500),
                    items: ['Residential', 'Commercial', 'Land', 'Luxury'].map((String value) {
                      return DropdownMenuItem<String>(value: value, child: Text(value));
                    }).toList(),
                    onChanged: (newValue) => setState(() => _selectedSpecialty = newValue!),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _bioController,
                maxLines: 4,
                style: GoogleFonts.poppins(color: isDarkMode ? Colors.white : Colors.black),
                decoration: InputDecoration(
                  hintText: "Bio / Description",
                  hintStyle: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[600] : Colors.grey[400]),
                  filled: true,
                  fillColor: isDarkMode ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                ),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
            ],
            const SizedBox(height: 30),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(_errorMessage!, style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w500)),
              ),
            _buildPrimaryButton(
              onPressed: _isLoading ? null : _submitGoogleProfile,
              text: _googleCompletionStep == 1 && _selectedRole == 'reagent' ? "Next: Agency Details" : "Launch Profile",
              isLoading: _isLoading,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleCard(String title, IconData icon, String roleId, bool isDarkMode) {
    bool isSelected = _selectedRole == roleId;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = roleId),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: isSelected ? kPrimaryBlue : (isDarkMode ? const Color(0xFF252525) : Colors.white),
            boxShadow: isSelected ? [BoxShadow(color: kPrimaryBlue.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 4))] : [],
            border: Border.all(color: isSelected ? kPrimaryBlue : (isDarkMode ? Colors.transparent : Colors.grey[200]!), width: 1.5),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? Colors.white : Colors.grey[500], size: 30),
              const SizedBox(height: 10),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- MODERN EMAIL VERIFICATION SCREEN ---
  Widget _buildEmailVerificationScreen(bool isDarkMode) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: isDarkMode ? kPrimaryBlue.withOpacity(0.15) : kPrimaryBlue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.mark_email_unread_rounded, size: 70, color: kPrimaryBlue),
          ),
          const SizedBox(height: 40),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[400] : Colors.grey[600], fontSize: 16, height: 1.6),
              children: [
                TextSpan(text: context.tr('verify_email_desc1') ?? "We've sent a secure verification link to\n"),
                TextSpan(text: _emailSentTo, style: GoogleFonts.poppins(color: isDarkMode ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontSize: 17)),
                TextSpan(text: context.tr('verify_email_desc2') ?? ".\nPlease click the link to activate your account."),
              ],
            ),
          ),
          const SizedBox(height: 50),
          _buildPrimaryButton(
            onPressed: () => setState(() { _isEmailVerificationMode = false; _isLoginMode = true; }),
            text: context.tr('proceed_to_login') ?? "Proceed to Login",
            isLoading: false,
          ),
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(context.tr('didnt_receive_email') ?? "Didn't receive the email? ", style: GoogleFonts.poppins(color: Colors.grey, fontSize: 14)),
              TextButton(
                onPressed: _start == 0 ? _resendVerificationEmail : null,
                child: Text(
                  _start == 0 ? (context.tr('resend_email') ?? "Resend") : "${context.tr('wait') ?? 'Wait'} 00:${_start.toString().padLeft(2, '0')}",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14, color: _start == 0 ? kPrimaryBlue : Colors.grey),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- MAIN AUTH SCREEN ---
  Widget _buildMainAuthScreen(bool isDarkMode) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double formWidth = screenWidth > 600 ? 500 : screenWidth;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Container(
          width: formWidth,
          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 10.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeInOutBack,
                  child: Column(
                    children: [
                      if (!_isLoginMode) ...[
                        _buildTextField(controller: _nameController, hint: context.tr('full_name') ?? "Full Name", icon: Icons.person_outline_rounded, isDarkMode: isDarkMode),
                        const SizedBox(height: 20),
                      ],
                      _buildTextField(controller: _emailController, hint: context.tr('email_address') ?? "Email Address", icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress, isDarkMode: isDarkMode),
                      const SizedBox(height: 20),
                      if (!_isLoginMode) ...[
                        _buildTextField(controller: _phoneController, hint: context.tr('phone_number_hint') ?? "Phone Number", icon: Icons.phone_outlined, keyboardType: TextInputType.phone, isDarkMode: isDarkMode),
                        const SizedBox(height: 20),
                      ],
                      _buildTextField(controller: _passwordController, hint: context.tr('password') ?? "Password", icon: Icons.lock_outline_rounded, isPassword: true, isDarkMode: isDarkMode),
                      if (!_isLoginMode) ...[
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _referralController,
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: isDarkMode ? Colors.white : Colors.black),
                          decoration: InputDecoration(
                            labelText: "Have an Invite Code? (Optional)",
                            labelStyle: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[400] : Colors.grey[700]),
                            prefixIcon: const Icon(Icons.card_giftcard_rounded, color: Colors.amber),
                            filled: true,
                            fillColor: isDarkMode ? Colors.amber.withOpacity(0.05) : Colors.amber.withOpacity(0.05),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Colors.amber.withOpacity(0.3), width: 1.5)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Colors.amber.withOpacity(0.3), width: 1.5)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Colors.amber, width: 2)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_isLoginMode)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8.0, bottom: 12.0),
                      child: TextButton(
                        onPressed: _showEmailResetDialog,
                        style: TextButton.styleFrom(splashFactory: NoSplash.splashFactory),
                        child: Text("Forgot Password?", style: GoogleFonts.poppins(color: kPrimaryBlue, fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                    ),
                  )
                else const SizedBox(height: 30),
                
                if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20.0),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.redAccent.withOpacity(0.5))),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 24),
                          const SizedBox(width: 12),
                          Expanded(child: Text(_errorMessage!, style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600))),
                        ],
                      ),
                    ),
                  ),

                _buildPrimaryButton(
                  onPressed: _isLoading ? null : _submitAuth,
                  text: _isLoginMode ? (context.tr('btn_login') ?? "Login") : (context.tr('btn_signup') ?? "Sign Up"),
                  isLoading: _isLoading,
                ),
                
                const SizedBox(height: 35),
                Row(
                  children: [
                    Expanded(child: Divider(color: isDarkMode ? Colors.grey[800] : Colors.grey[300], thickness: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text("OR CONTINUE WITH", style: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[500] : Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1)),
                    ),
                    Expanded(child: Divider(color: isDarkMode ? Colors.grey[800] : Colors.grey[300], thickness: 1)),
                  ],
                ),
                const SizedBox(height: 35),
                
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _signInWithGoogle,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: isDarkMode ? const Color(0xFF252525) : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      side: BorderSide(color: isDarkMode ? Colors.transparent : Colors.grey[200]!, width: 1.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.network("https://cdn-icons-png.flaticon.com/128/300/300221.png", height: 26),
                        const SizedBox(width: 12),
                        Text(context.tr('continue_google') ?? "Continue with Google", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: isDarkMode ? Colors.white : Colors.black87)),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 40),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isLoginMode ? "${context.tr('dont_have_account') ?? "Don't have an account?"} " : "${context.tr('already_have_account') ?? "Already have an account?"} ",
                      style: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[400] : Colors.grey[600], fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    GestureDetector(
                      onTap: () => setState(() { _isLoginMode = !_isLoginMode; _errorMessage = null; }),
                      child: Text(
                        _isLoginMode ? (context.tr('btn_signup') ?? "Sign Up") : (context.tr('btn_login') ?? "Login"),
                        style: GoogleFonts.poppins(color: kPrimaryBlue, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- REUSABLE MODERN TEXT FIELD ---
  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool isPassword = false,
    TextInputType keyboardType = TextInputType.text,
    required bool isDarkMode,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPassword,
      keyboardType: keyboardType,
      style: GoogleFonts.poppins(color: isDarkMode ? Colors.white : Colors.black, fontSize: 16, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(color: isDarkMode ? Colors.grey[600] : Colors.grey[400], fontSize: 15),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 8.0, right: 8.0),
          child: Icon(icon, color: isDarkMode ? Colors.grey[500] : Colors.grey[400], size: 24),
        ),
        filled: true,
        // Gives a very soft blue tint to the background in light mode
        fillColor: isDarkMode ? const Color(0xFF252525) : kPrimaryBlue.withOpacity(0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24), 
          // Adds a persistent, thin blue stroke
          borderSide: BorderSide(color: kPrimaryBlue.withOpacity(0.3), width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24), 
          // Keeps the thin blue stroke visible even when not clicking on it
          borderSide: BorderSide(color: kPrimaryBlue.withOpacity(0.3), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: kPrimaryBlue, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.redAccent, width: 1.5)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.redAccent, width: 2)),
        contentPadding: const EdgeInsets.symmetric(vertical: 22, horizontal: 24),
      ),
      validator: (value) => (value == null || value.isEmpty) ? "Please enter $hint" : null,
    );
  }

  // --- REUSABLE MODERN BUTTON ---
  Widget _buildPrimaryButton({required VoidCallback? onPressed, required String text, required bool isLoading}) {
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: kPrimaryBlue,
          shadowColor: kPrimaryBlue.withOpacity(0.5),
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        child: isLoading
            ? const SizedBox(height: 26, width: 26, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
            : Text(text, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5)),
      ),
    );
  }
}
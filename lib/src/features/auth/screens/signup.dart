// lib/src/features/auth/screens/signup.dart
// This version defaults to Sign Up, handles existing emails by attempting sign-in,
// and auto-completes @gmail.com if not provided.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:guriup/src/features/propert/screens/main_container.dart'; // Import MainContainerScreen

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // OLD: bool _isLoading = false;
  // NEW: Separate loading flags for each button
  bool _isEmailAuthLoading = false; // For email/password button
  bool _isGoogleAuthLoading = false; // For Google sign-in button

  String? _errorMessage;
  bool _isLoginMode = false; // Start in Sign Up mode by default
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // --- Email/Password Authentication Logic (Sign Up or Sign In) ---
  Future<void> _authenticateUserWithEmailPassword() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    setState(() {
      _isEmailAuthLoading = true; // Only set this button's loading state
      _errorMessage = null;
    });

    // NEW: Auto-append @gmail.com if not already present
    String email = _emailController.text.trim();
    if (!email.contains('@')) {
      email = '$email@gmail.com';
    }

    try {
      if (!_isLoginMode) {
        // If currently in Sign Up mode
        // Attempt to Sign Up
        UserCredential userCredential;
        try {
          userCredential = await _auth.createUserWithEmailAndPassword(
            email: email, // Use the potentially modified email
            password: _passwordController.text.trim(),
          );
          // If creation successful, store user data
          if (userCredential.user != null &&
              userCredential.additionalUserInfo?.isNewUser == true) {
            await _firestore
                .collection('users')
                .doc(userCredential.user!.uid)
                .set({
              'uid': userCredential.user!.uid,
              'name': _nameController.text.trim(),
              'email': email, // Store the full email
              'createdAt': FieldValue.serverTimestamp(),
              'role': 'user',
              'authMethod': 'email_password',

              // --- PHASE 1 ADDITIONS (NEW FIELDS ON SIGNUP) ---
              'favoriteProperties':
                  [], // Initialize empty list for property favorites
              'favoriteHotels': [], // Initialize empty list for hotel favorites
              // --- END PHASE 1 ADDITIONS ---
            });
          }
        } on FirebaseAuthException catch (e) {
          if (e.code == 'email-already-in-use') {
            // If email exists, try to sign them in instead
            try {
              userCredential = await _auth.signInWithEmailAndPassword(
                email: email, // Use the full email
                password: _passwordController.text.trim(),
              );
              // Successfully signed in with existing account.
            } on FirebaseAuthException catch (signInError) {
              if (signInError.code == 'wrong-password') {
                _errorMessage =
                    'This email already has an account, but the password was incorrect. Please try again.';
              } else {
                _errorMessage = signInError.message ??
                    'Failed to sign in with existing account.';
              }
              setState(() =>
                  _isEmailAuthLoading = false); // Clear loading for this button
              return; // Exit after handling sign-in error
            }
          } else {
            // Other sign-up errors
            _errorMessage = e.message ?? 'Sign Up failed. Please try again.';
            if (e.code == 'weak-password') {
              _errorMessage = 'The password provided is too weak.';
            }
            setState(() =>
                _isEmailAuthLoading = false); // Clear loading for this button
            return; // Exit after handling sign-up error
          }
        }
      } else {
        // If currently in Sign In mode
        await _auth.signInWithEmailAndPassword(
          email: email, // Use the potentially modified email
          password: _passwordController.text.trim(),
        );
      }

      // SUCCESS: Authentication completed, navigate directly to MainContainerScreen
      // This ensures a smooth transition on initial login/signup, bypassing
      // any transient states in the Wrapper's FutureBuilder.
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainContainerScreen()),
          (Route<dynamic> route) => false, // Clears the entire navigation stack
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isEmailAuthLoading = false; // Clear loading for this button
        if (e.code == 'user-not-found' || e.code == 'wrong-password') {
          _errorMessage = 'Invalid email or password.';
        } else {
          _errorMessage =
              e.message ?? 'Authentication failed. Please try again.';
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'An unexpected error occurred: ${e.toString()}';
        _isEmailAuthLoading = false; // Clear loading for this button
      });
    }
  }

  // --- Google Sign-In Logic ---
  Future<void> _signInWithGoogle() async {
    setState(() {
      _isGoogleAuthLoading = true; // Only set this button's loading state
      _errorMessage = null;
    });

    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        setState(() =>
            _isGoogleAuthLoading = false); // Clear loading for this button
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential =
          await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;

      if (user != null) {
        final userDoc = _firestore.collection('users').doc(user.uid);
        final docSnapshot = await userDoc.get();

        if (!docSnapshot.exists) {
          await userDoc.set({
            'uid': user.uid,
            'name': user.displayName ?? _nameController.text.trim(),
            'email': user.email,
            'phoneNumber': user.phoneNumber,
            'createdAt': FieldValue.serverTimestamp(),
            'role': 'user',
            'authMethod': 'google',

            // --- PHASE 1 ADDITIONS (NEW FIELDS ON SIGNUP) ---
            'favoriteProperties':
                [], // Initialize empty list for property favorites
            'favoriteHotels': [], // Initialize empty list for hotel favorites
            // --- END PHASE 1 ADDITIONS ---
          });
        }
      }

      // SUCCESS: Google Sign-In completed, navigate directly to MainContainerScreen
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainContainerScreen()),
          (Route<dynamic> route) => false, // Clears the entire navigation stack
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'Google Sign-In failed. Please try again.';
        _isGoogleAuthLoading = false; // Clear loading for this button
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'An unexpected error occurred: ${e.toString()}';
        _isGoogleAuthLoading = false; // Clear loading for this button
      });
    }
  }

  // --- UI Building ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Colors.grey[800]),
          onPressed: () {
            // Check if it's safe to pop (e.g., not the root route)
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              // If it's the very first screen and no other routes,
              // you might want to consider SystemNavigator.pop() or just do nothing.
              // For this flow, it implies the Wrapper pushed it, so it should be pop-able.
            }
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: _buildAuthForm(),
        ),
      ),
    );
  }

  Widget _buildAuthForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset('assets/images/loogo1.png', height: 150),
          const SizedBox(height: 32),
          Text(
            _isLoginMode ? 'Welcome Back!' : 'Create Your Account',
            textAlign: TextAlign.center,
            style:
                GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            _isLoginMode
                ? 'Sign in to continue'
                : 'Enter your details below to get started.',
            textAlign: TextAlign.center,
            style:
                GoogleFonts.poppins(fontSize: 17, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 40),

          // Name Field (Only for Sign Up Mode)
          if (!_isLoginMode) ...[
            _buildCustomTextFormField(
              controller: _nameController,
              label: 'Full Name',
              icon: Icons.person_outline_rounded,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              validator: (value) {
                if (!_isLoginMode &&
                    (value == null || value.trim().length < 3)) {
                  return 'Please enter your full name.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
          ],

          // Email Field
          _buildCustomTextFormField(
            controller: _emailController,
            label: 'Email Address',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              // RELAXED VALIDATION: Only check for emptiness here.
              // We rely on auto-append and Firebase for full email format validation.
              if (value == null || value.trim().isEmpty) {
                return 'Please enter your email address.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Password Field with Show/Hide Toggle
          TextFormField(
            controller: _passwordController,
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Password',
              hintStyle: GoogleFonts.poppins(color: Colors.grey.shade600),
              filled: true,
              fillColor: Colors.grey.shade50,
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
                borderSide:
                    const BorderSide(color: Color(0xFF6366F1), width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
              prefixIcon:
                  Icon(Icons.lock_outline_rounded, color: Colors.grey.shade500),
              suffixIcon: IconButton(
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                  color: Colors.grey.shade500,
                ),
                onPressed: () {
                  setState(() {
                    _showPassword = !_showPassword;
                  });
                },
              ),
            ),
            keyboardType: TextInputType.visiblePassword,
            obscureText: !_showPassword,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a password.';
              }
              if (value.length < 6) {
                return 'Password must be at least 6 characters long.';
              }
              return null;
            },
            style: GoogleFonts.poppins(color: Colors.black87),
          ),
          const SizedBox(height: 24),

          if (_errorMessage != null) _buildErrorMessage(),
          const SizedBox(height: 8),

          _buildPrimaryActionButton(
            title: _isLoginMode ? 'Sign In' : 'Sign Up',
            onPressed: _authenticateUserWithEmailPassword,
          ),
          const SizedBox(height: 32),

          // "Or continue with" separator
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text('Or continue with',
                    style: GoogleFonts.poppins(color: Colors.grey.shade600)),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          const SizedBox(height: 24),

          _buildGoogleSignInButton(),
          const SizedBox(height: 24),

          // Toggle between Login and Sign Up for email/password
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _isLoginMode
                    ? "Don't have an account?"
                    : "Already have an account?",
                style: GoogleFonts.poppins(color: Colors.grey.shade600),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isLoginMode = !_isLoginMode;
                    _errorMessage = null; // Clear error
                    _formKey.currentState?.reset(); // Clear form fields
                    _nameController.clear();
                    _emailController.clear();
                    _passwordController.clear();
                  });
                },
                child: Text(
                  _isLoginMode ? 'Sign Up' : 'Sign In',
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF6366F1)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Reusable Custom TextFormField Widget ---
  Widget _buildCustomTextFormField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    String? Function(String?)? validator,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: label,
        hintStyle: GoogleFonts.poppins(color: Colors.grey.shade600),
        filled: true,
        fillColor: Colors.grey.shade50,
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
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        prefixIcon: Icon(icon, color: Colors.grey.shade500),
      ),
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      textCapitalization: textCapitalization,
      style: GoogleFonts.poppins(color: Colors.black87),
    );
  }

  // --- Primary Action Button (Email/Password) ---
  Widget _buildPrimaryActionButton(
      {required String title, required VoidCallback onPressed}) {
    return ElevatedButton(
      onPressed:
          _isEmailAuthLoading ? null : onPressed, // Use _isEmailAuthLoading
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 5,
        shadowColor: const Color(0xFF6366F1).withOpacity(0.4),
      ),
      child: _isEmailAuthLoading // Use _isEmailAuthLoading
          ? const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 3, color: Colors.white))
          : Text(title,
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.w600)),
    );
  }

  // --- Google Sign-In Button with Network Image ---
  Widget _buildGoogleSignInButton() {
    return ElevatedButton.icon(
      onPressed: _isGoogleAuthLoading
          ? null
          : _signInWithGoogle, // Use _isGoogleAuthLoading
      icon: _isGoogleAuthLoading // Use _isGoogleAuthLoading
          ? const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 3, color: Colors.black))
          : Image.network(
              'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/1024px-Google_%22G%22_logo.svg.png',
              height: 24,
              width: 24,
            ),
      label: Text(
        'Sign in with Google',
        style: GoogleFonts.poppins(
            fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        elevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
      ),
    );
  }

  // --- Error Message Display ---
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

// lib/src/features/profile/screens/about.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/core/screens/wel.dart';
import 'package:guriup/src/features/about/screens/userchats.dart';

// --- Imports for all dashboards ---
import 'package:guriup/src/features/admin/screens/agent_dashboard.dart';
import 'package:guriup/src/features/admin/screens/hoteladmin.dart';
import 'package:guriup/src/features/admin/screens/newdash/dashcont.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscribe.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/propert/screens/notify.dart';
// --- End Imports ---
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/hotels/screens/mybookings.dart';
import 'package:guriup/src/features/profile/screens/edit_profile_screen.dart';
import 'package:guriup/src/features/profile/screens/about_us_screen.dart';
import 'package:guriup/src/features/auth/screens/signup.dart'; 
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen>
    with AutomaticKeepAliveClientMixin<AboutScreen> {
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  bool _hasDataLoaded = false;

  // --- INLINE EDITING STATE ---
  bool _isEditing = false;
  bool _isSaving = false;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  @override
  // ✅ FIX: Keeps the tab alive to prevent constant refreshing on every click
  bool get wantKeepAlive => true;

  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();
    // Actively listen to auth state to dynamically update UI on login/logout
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _fetchUserData();
      } else {
        if (mounted) {
          setState(() {
            _userData = null;
            _isLoading = false;
            _hasDataLoaded = true;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  /// Fetches user data from Firestore using the Firebase Auth UID.
  Future<void> _fetchUserData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      // ✅ API Fetch
      Map<String, dynamic>? userData = await ApiService.getUserProfile(user.uid);
      
      // --- SMART FALLBACK START ---
      if (userData == null || userData['role'] == null || userData['role'] == 'user') {
        userData ??= {};
        
        // 1. Check Hotels FIRST (Independent of Agents API)
        try {
          final hotelRes = await http.get(Uri.parse('https://guriup.com/api/hotels?adminId=${user.uid}'));
          if (hotelRes.statusCode == 200) {
            final hotelData = json.decode(hotelRes.body);
            if (hotelData['hotels'] != null && hotelData['hotels'].isNotEmpty) {
              userData['role'] = 'hoadmin';
            }
          }
        } catch (e) {
          debugPrint("Hotel Fallback Error: $e");
        }

        // 2. Check Agents SECOND (Only if they aren't already a Hotel Admin)
        if (userData['role'] == null || userData['role'] == 'user') {
          try {
            final agentRes = await http.get(Uri.parse('https://guriup.com/api/agents?id=${user.uid}'));
            if (agentRes.statusCode == 200) {
              final agentData = json.decode(agentRes.body);
              if (agentData != null && (agentData['id'] != null || agentData['userid'] != null)) {
                userData['role'] = 'reagent';
                userData['name'] = agentData['name'] ?? agentData['agencyName'] ?? userData['name'];
              }
            }
          } catch (e) {
            debugPrint("Agent Fallback Error: $e");
          }
        }
      }
      // --- SMART FALLBACK END ---
      
      if (mounted) {
        setState(() {
          _userData = userData;
          _nameCtrl.text = _userData?['name'] ?? user.displayName ?? '';
          _phoneCtrl.text = _userData?['phone'] ?? _userData?['phoneNumber'] ?? '';
          _isLoading = false;
          _hasDataLoaded = true;
        });
      }
    } catch (e) {
      debugPrint("Error fetching user data: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasDataLoaded = true;
        });
      }
    }
  }

// --- INLINE SAVE LOGIC ---
  Future<void> _saveProfile() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    
    try {
      final payload = {
        'uid': _auth.currentUser!.uid,
        'name': _nameCtrl.text.trim(),
      };
      
      if (_phoneCtrl.text.isNotEmpty) {
        payload['phone'] = _phoneCtrl.text.trim();
      }
      
      // ✅ Update via API
      final success = await ApiService.updateUserProfile(payload);
      if (!success) throw Exception("Server rejected profile update.");
      
      _fetchUserData(); // Refresh data
      setState(() => _isEditing = false);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error saving: $e")));
    } finally {
      setState(() => _isSaving = false);
    }
  }

  /// Handles user logout with a MODERN Custom Dialog
  Future<void> _logout() async {
    final theme = Theme.of(context);

    // Custom Modern Dialog
    final bool? confirmLogout = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Logout',
      barrierColor: Colors.black.withOpacity(0.5),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(context).size.width * 0.85,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 30,
                    offset: const Offset(0, 15),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.logout_rounded,
                        size: 36, color: Colors.red),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Log Out?',
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Are you sure you want to log out of your account?',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            backgroundColor: theme.scaffoldBackgroundColor,
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.poppins(
                              color: theme.textTheme.bodyLarge?.color,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 0,
                            backgroundColor: Colors.red,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            'Logout',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (confirmLogout == true) {
      await _auth.signOut();
      await _googleSignIn.signOut();

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const AuthScreen()),
          (Route<dynamic> route) => false,
        );
      }
    }
  }

  Future<void> _navigateToEditProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EditProfileScreen(
          initialName: _userData?['name'],
          initialEmail: _userData?['email'],
          initialPhoneNumber: _userData?['phoneNumber'],
        ),
      ),
    );
    _fetchUserData();
  }

  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $urlString')),
        );
      }
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    // Check if user is Guest
    final bool isGuest = _auth.currentUser == null;

    // Get the user's role, default to 'user'
    final String userRole = _userData?['role'] ?? 'user';

    String userName = _userData?['name'] ??
        _auth.currentUser?.displayName ??
        _auth.currentUser?.email?.split('@')[0] ??
        'Guest User';
    String userEmail =
        _userData?['email'] ?? _auth.currentUser?.email ?? 'No email linked';
    String userPhone = _userData?['phoneNumber'] ??
        _auth.currentUser?.phoneNumber ??
        'No phone number linked';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          "Profile",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.textTheme.bodyLarge?.color,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: theme.brightness == Brightness.dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: theme.brightness == Brightness.dark ? Brightness.dark : Brightness.light,
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: theme.primaryColor))
          : RefreshIndicator(
              onRefresh: _fetchUserData,
              color: theme.primaryColor,
              child: SingleChildScrollView(
                // 🔥 MUST BE AlwaysScrollable SO YOU CAN PULL-TO-REFRESH
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                child: Column(
                  children: [
                  // DUAL STATE HEADER: Guest Card or User Profile
                  if (isGuest)
                    _buildGuestHeader()
                  else
                    _buildUserProfileHeader(userName, userEmail, userPhone),

                  const SizedBox(height: 32),

                  _buildSectionTitle(context.tr('general')),

                  // NEW: Language Switcher with Modern Popup
                  _buildOptionCard(
                    icon: Icons.language_rounded,
                    title: context.tr('language'), 
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          Provider.of<LanguageProvider>(context)
                                      .currentLanguage ==
                                  'en'
                              ? 'English 🇺🇸'
                              : 'Soomaali 🇸🇴',
                          style: GoogleFonts.poppins(
                            color: theme.primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.keyboard_arrow_down_rounded,
                            color: theme.disabledColor, size: 22),
                      ],
                    ),
                    onTap: () => _showLanguageSelector(context), 
                  ),

                  // NEW: Notifications
                  if (!isGuest)
                    _buildOptionCard(
                      icon: Icons.notifications_none_rounded,
                      title: context.tr('notifications'),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const NotificationsScreen())),
                    ),

                  // NEW: Location Selector
                  _buildOptionCard(
                    icon: Icons.location_on_outlined,
                    title: context.tr('your_location'), 
                    onTap: () => LocationSelectorSheet.show(context),
                  ),

                  _buildOptionCard(
                    icon: themeProvider.themeMode == ThemeMode.dark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    title: context.tr('dark_mode'),
                    trailing: Switch.adaptive(
                      value: themeProvider.themeMode == ThemeMode.dark,
                      onChanged: (value) => themeProvider.toggleTheme(value),
                      activeColor: theme.primaryColor,
                    ),
                    onTap: () => themeProvider
                        .toggleTheme(themeProvider.themeMode != ThemeMode.dark),
                  ),

                  if (!isGuest) ...[
                    const SizedBox(height: 32),
                    
                    _buildSectionTitle('Management & Tools'),

                    // --- REORDERED: Role-Based Management Above Promote ---
                    if (userRole == 'admin')
                      _buildOptionCard(
                          icon: Icons.admin_panel_settings_rounded,
                          title: context.tr('admin_dashboard'),
                          isHighlight: true,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const DashboardScreen()))),
                    if (userRole == 'reagent')
                      _buildOptionCard(
                          icon: Icons.support_agent_rounded,
                          title: context.tr('agent_dashboard'),
                          isHighlight: true,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const AgentDashboardScreen()))),
                    if (userRole == 'hoadmin')
                      _buildOptionCard(
                          icon: Icons.hotel_rounded,
                          title: context.tr('hotel_management'),
                          isHighlight: true,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const HotelAdminScreen()))),

                    // --- NEW: Promote ---
                    _buildOptionCard(
                      icon: Icons.campaign_rounded,
                      title: "Promote",
                      isHighlight: true,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SubscriptionScreen())),
                    ),

                    // --- BRAND NEW BUTTON: Subscription Suite & History ---
                    _buildOptionCard(
                      icon: Icons.workspace_premium_rounded,
                      title: "Subscription Suite",
                      isHighlight: true,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SubscriptionScreens())),
                    ),

                   
                    _buildOptionCard(
                      icon: Icons.favorite_border_rounded,
                      title: context.tr('my_favorites'),
                      onTap: () =>
                          Provider.of<FilterProvider>(context, listen: false)
                              .changeTab(4), // ✅ Changed to 4 to target Favo()
                    ),
                    _buildOptionCard(
                      icon: Icons.receipt_long_rounded,
                      title: context.tr('my_bookings'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const MyBookingsScreen())),
                    ),
                    _buildOptionCard(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: context.tr('my_chats'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const UserChatsScreen())),
                    ),
                  ],

                  const SizedBox(height: 32),
                  _buildSectionTitle(context.tr('about')),

                  // NEW: Share App
                  _buildOptionCard(
                    icon: Icons.share_rounded,
                    title: "Share App",
                    onTap: () => Share.share(
                        'Check out GuriUp! The best property & hotel app: https://play.google.com/store/apps/details?id=com.myguri.me'),
                  ),

                  // NEW: Rate Us
                  _buildOptionCard(
                    icon: Icons.star_rate_rounded,
                    title: "Rate Us",
                    onTap: () => _launchURL(
                        'https://play.google.com/store/apps/details?id=com.myguri.me'),
                  ),

                  _buildOptionCard(
                      icon: Icons.code_rounded,
                      title: context.tr('about_developer'),
                      onTap: () => _showDeveloperInfoPopup(context)),
                  _buildOptionCard(
                      icon: Icons.info_outline_rounded,
                      title: context.tr('about_us'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const AboutUsScreen()))),
                  _buildOptionCard(
                      icon: Icons.security_rounded,
                      title: context.tr('privacy_policy'),
                      onTap: () => _launchURL(
                          'https://guriuo.github.io/privacy-policy.html')),
                  _buildOptionCard(
                      icon: Icons.gavel_rounded,
                      title: context.tr('terms_of_service'),
                      onTap: () =>
                          _launchURL('https://guriuo.github.io/terms.html')),

                  const SizedBox(height: 36),

                  if (!isGuest)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _logout,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Colors.red.withOpacity(0.15), width: 1.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.logout_rounded,
                                  color: Colors.red, size: 22),
                              const SizedBox(width: 12),
                              Text(context.tr('logout'),
                                  style: GoogleFonts.poppins(
                                      color: Colors.red,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16)),
                            ],
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 50),
                ],
              ),
            ),
    ));
  }

  // --- Helper Widgets ---

  Widget _buildGuestHeader() {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 25,
              offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child:
                Icon(Icons.login_rounded, size: 44, color: theme.primaryColor),
          ),
          const SizedBox(height: 20),
          Text(
            "Welcome to GuriUp!",
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Sign in to manage your bookings, save favorites, and chat with agents.",
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 15,
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _navigateToLogin, 
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                backgroundColor: theme.primaryColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                "Login / Sign Up",
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserProfileHeader(
      String userName, String userEmail, String userPhone) {
    final theme = Theme.of(context);
    final hasPhone =
        userPhone != 'No phone number linked' && userPhone.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 25,
              offset: const Offset(0, 10))
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: theme.primaryColor.withOpacity(0.3), width: 2.5),
            ),
            child: CircleAvatar(
              radius: 36,
              backgroundColor: theme.primaryColor,
              child: Text(
                userName.isNotEmpty ? userName[0].toUpperCase() : 'G',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(width: 20),
          // Info / Editor
          Expanded(
            child: _isEditing
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Edit Profile",
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: theme.primaryColor)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameCtrl,
                        style: GoogleFonts.poppins(fontSize: 15),
                        decoration: InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline,
                              size: 20, color: theme.primaryColor),
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16),
                        decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14)),
                        child: Row(
                          children: [
                            Icon(Icons.email_outlined,
                                size: 20, color: Colors.grey[500]),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(userEmail,
                                    style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[500]))),
                            Icon(Icons.lock_outline,
                                size: 16, color: Colors.grey[400])
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneCtrl,
                        enabled: !hasPhone,
                        style: GoogleFonts.poppins(
                            fontSize: 15,
                            color: !hasPhone ? null : Colors.grey),
                        decoration: InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_outlined,
                              size: 20,
                              color:
                                  !hasPhone ? theme.primaryColor : Colors.grey),
                          suffixIcon: hasPhone
                              ? Icon(Icons.lock_outline,
                                  size: 16, color: Colors.grey[400])
                              : null,
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                              child: OutlinedButton(
                            onPressed: () => setState(() => _isEditing = false),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              side: BorderSide(color: Colors.grey[300]!),
                            ),
                            child: Text("Cancel",
                                style: GoogleFonts.poppins(
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.bold)),
                          )),
                          const SizedBox(width: 14),
                          Expanded(
                              child: ElevatedButton(
                            onPressed: _isSaving ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5, color: Colors.white))
                                : Text("Save",
                                    style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)),
                          )),
                        ],
                      )
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      Text(userName,
                          style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.bodyLarge?.color)),
                      const SizedBox(height: 6),
                      Text(userEmail,
                          style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withOpacity(0.7))),
                      const SizedBox(height: 6),
                      if (hasPhone)
                        Text(userPhone,
                            style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withOpacity(0.7)))
                      else
                        InkWell(
                          onTap: () => setState(() => _isEditing = true),
                          child: Text('Verify Phone',
                              style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
          ),
          // Pen Icon inside Card
          if (!_isEditing)
            IconButton(
              icon: Icon(Icons.edit_rounded, color: theme.primaryColor, size: 24),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => setState(() => _isEditing = true),
            )
        ],
      ),
    );
  }

  void _showLanguageSelector(BuildContext context) {
    final theme = Theme.of(context);
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              context.tr('select_language'), 
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 28),
            _buildLangTile(ctx, 'en', 'English', '🇺🇸', langProvider, theme),
            const SizedBox(height: 16),
            _buildLangTile(ctx, 'so', 'Soomaali', '🇸🇴', langProvider, theme),
            SizedBox(
                height: MediaQuery.of(context).padding.bottom), 
          ],
        ),
      ),
    );
  }

  Widget _buildLangTile(BuildContext context, String code, String name,
      String flag, LanguageProvider provider, ThemeData theme) {
    final isSelected = provider.currentLanguage == code;
    return InkWell(
      onTap: () {
        provider.setLanguage(code);
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primaryColor.withOpacity(0.08)
              : theme.cardColor,
          border: Border.all(
              color: isSelected
                  ? theme.primaryColor.withOpacity(0.5)
                  : theme.dividerColor.withOpacity(0.1),
              width: isSelected ? 1.5 : 1.0),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                name,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? theme.primaryColor
                      : theme.textTheme.bodyLarge?.color,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: theme.primaryColor, size: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionCard(
      {required IconData icon,
      required String title,
      required VoidCallback onTap,
      Widget? trailing,
      bool isHighlight = false}) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isHighlight
            ? theme.primaryColor.withOpacity(0.06)
            : theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: isHighlight
            ? Border.all(color: theme.primaryColor.withOpacity(0.2), width: 1.5)
            : Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [
          if (!isHighlight)
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 15,
              offset: const Offset(0, 5),
            )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: theme.primaryColor.withOpacity(0.1),
          highlightColor: theme.primaryColor.withOpacity(0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isHighlight
                      ? theme.primaryColor
                      : theme.textTheme.bodyMedium?.color,
                  size: 24,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight:
                          isHighlight ? FontWeight.bold : FontWeight.w600,
                      color: isHighlight
                          ? theme.primaryColor
                          : theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                ),
                if (trailing != null)
                  trailing
                else
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                    color: theme.disabledColor.withOpacity(0.5),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 6.0, bottom: 16.0, top: 8.0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 1.5,
            color: Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }

  void _showDeveloperInfoPopup(BuildContext context) {
    final theme = Theme.of(context);

    // Modern Developer Popup
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Developer Info',
      barrierColor: Colors.black.withOpacity(0.6),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) =>
          Center(child: Container()),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(36.0),
              decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(36.0),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 40,
                        offset: const Offset(0, 20))
                  ]),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight),
                        boxShadow: [
                          BoxShadow(
                              color: const Color(0xFF6366F1).withOpacity(0.4),
                              blurRadius: 25,
                              offset: const Offset(0, 12))
                        ]),
                    child: const CircleAvatar(
                      radius: 46,
                      backgroundColor: Colors.transparent,
                      child: Text('MO',
                          style: TextStyle(
                              fontSize: 36,
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Mubarik Osman',
                      style: GoogleFonts.poppins(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(24)),
                    child: Text('Multi-IT Specialist',
                        style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: theme.primaryColor)),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Bridging robust backend development and stunning visual design to transform concepts into digital realities.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        height: 1.7,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withOpacity(0.8)),
                  ),
                  const SizedBox(height: 28),
                  Divider(color: theme.dividerColor.withOpacity(0.4), thickness: 1),
                  const SizedBox(height: 20),
                  _buildContactRow(
                      context, Icons.phone_android_rounded, '+252 63 322 7084'),
                  const SizedBox(height: 14),
                  _buildContactRow(
                      context, Icons.email_outlined, 'info@mubarikosman.com'),
                  const SizedBox(height: 14),
                  _buildContactRow(context, Icons.language_rounded, 'mubarikosman.com'),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final Uri url = Uri.parse('https://wa.me/252633227084');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url,
                              mode: LaunchMode.externalApplication);
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Could not open WhatsApp.')),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                        elevation: 4,
                        shadowColor: theme.primaryColor.withOpacity(0.4),
                      ),
                      child: Text('Hire Me',
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold, fontSize: 17)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContactRow(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: theme.primaryColor, size: 20),
        const SizedBox(width: 10),
        Text(text,
            style: GoogleFonts.poppins(
                fontSize: 15, color: theme.textTheme.bodyMedium?.color)),
      ],
    );
  }
}
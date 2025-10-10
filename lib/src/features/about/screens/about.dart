// lib/src/features/profile/screens/about.dart (CORRECTED)

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/about/screens/userchats.dart';

// --- Imports for all dashboards ---
import 'package:guriup/src/features/admin/screens/agent_dashboard.dart';
import 'package:guriup/src/features/admin/screens/hoteladmin.dart';
import 'package:guriup/src/features/admin/screens/newdash/dashcont.dart'; // <-- IMPORT THE NEW SCREEN
// --- End Imports ---

import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/admin/screens/admin_login.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/hotels/screens/mybookings.dart';
import 'package:guriup/src/features/profile/screens/edit_profile_screen.dart';
import 'package:guriup/src/features/profile/screens/about_us_screen.dart';
import 'package:guriup/src/features/auth/screens/wrapper.dart';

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

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (!_hasDataLoaded) {
      _fetchUserData();
    }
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
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && mounted) {
        setState(() => _userData = doc.data());
      } else if (mounted) {
        setState(() {
          _userData = {
            'name': user.displayName ?? user.email?.split('@')[0] ?? 'User',
            'email': user.email ?? 'Not available',
            'phoneNumber': user.phoneNumber,
            'role': 'user'
          };
        });
      }
    } catch (e) {
      print("Error fetching user data: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasDataLoaded = true; // Mark data as loaded
        });
      }
    }
  }

  /// Handles user logout by signing out from Firebase.
  Future<void> _logout() async {
    final bool? confirmLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
          content: const Text('Are you sure you want to log out?'),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Logout',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );

    if (confirmLogout == true) {
      await _auth.signOut();
      await _googleSignIn.signOut();

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const Wrapper()),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $urlString')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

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
      appBar: AppBar(
        title: const Text("Profile & Settings"),
        centerTitle: true,
        actions: [
          if (_auth.currentUser != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: _navigateToEditProfile,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
              children: [
                _buildUserProfileHeader(userName, userEmail, userPhone),
                const SizedBox(height: 30),
                _buildSectionTitle("General"),
                _buildOptionCard(
                  icon: themeProvider.themeMode == ThemeMode.dark
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined,
                  title: "Dark Mode",
                  trailing: Switch.adaptive(
                    value: themeProvider.themeMode == ThemeMode.dark,
                    onChanged: (value) => themeProvider.toggleTheme(value),
                    activeColor: theme.primaryColor,
                  ),
                  onTap: () => themeProvider
                      .toggleTheme(themeProvider.themeMode != ThemeMode.dark),
                ),
                _buildOptionCard(
                  icon: Icons.favorite_border,
                  title: "My Favorites",
                  onTap: () =>
                      Provider.of<FilterProvider>(context, listen: false)
                          .changeTab(3),
                ),
                _buildOptionCard(
                  icon: Icons.receipt_long_outlined,
                  title: "My Bookings",
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (context) => const MyBookingsScreen()),
                    );
                  },
                ),

                //######################################################
                //--- NEW WIDGET ADDED HERE ---
                //######################################################
                _buildOptionCard(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: "My Chats",
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const UserChatsScreen(),
                    ));
                  },
                ),
                //######################################################

                // --- FIX: Checking for the correct role names ---
                // Users with 'user' role will see none of these.

                // 1. Show "Admin Dashboard " button ONLY for 'admin'
                if (userRole == 'admin')
                  _buildOptionCard(
                    icon: Icons.admin_panel_settings_outlined,
                    title: "Admin Dashboard",
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => const DashboardScreen(),
                      ));
                    },
                  ),

                // 2. Show "Agent Dashboard" button ONLY for 'reagent'
                if (userRole == 'reagent') // <-- FIX: Changed from 'agent'
                  _buildOptionCard(
                    icon: Icons.support_agent,
                    title: "Agent Dashboard",
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => const AgentDashboardScreen(),
                      ));
                    },
                  ),

                // 3. Show "Hotel Management" button ONLY for 'hoadmin'
                if (userRole ==
                    'hoadmin') // <-- FIX: Changed from 'hotel_admin'
                  _buildOptionCard(
                    icon: Icons.hotel,
                    title: "Hotel Management",
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => const HotelAdminScreen(),
                      ));
                    },
                  ),
                // --- END FIX ---

                const SizedBox(height: 30),
                _buildSectionTitle("About"),
                _buildOptionCard(
                  icon: Icons.code_outlined,
                  title: "About Developer",
                  onTap: () => _showDeveloperInfoPopup(context),
                ),
                _buildOptionCard(
                  icon: Icons.info_outline,
                  title: "About Us",
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (context) => const AboutUsScreen()));
                  },
                ),
                _buildOptionCard(
                  icon: Icons.security_outlined,
                  title: "Privacy Policy",
                  onTap: () => _launchURL(
                      'https://guriuo.github.io/privacy-policy.html'),
                ),
                _buildOptionCard(
                  icon: Icons.gavel_outlined,
                  title: "Terms of Service",
                  onTap: () =>
                      _launchURL('https://guriuo.github.io/terms.html'),
                ),
                const SizedBox(height: 30),
                GestureDetector(
                  onTap: _logout,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout, color: Colors.red),
                        SizedBox(width: 10),
                        Text("Logout",
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  // --- Helper widgets ---
  // (All helper widgets _buildUserProfileHeader, _buildOptionCard, etc. remain unchanged)

  Widget _buildUserProfileHeader(
      String userName, String userEmail, String userPhone) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              spreadRadius: 1)
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 35,
            backgroundColor: theme.primaryColor,
            child: Text(
              userName.isNotEmpty ? userName[0].toUpperCase() : 'G',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(userName, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 5),
                Text(userEmail, style: theme.textTheme.bodyMedium),
                if (userPhone != 'No phone number linked' && userPhone != '')
                  Text(userPhone, style: theme.textTheme.bodyMedium),
                if (userPhone == 'No phone number linked' &&
                    _auth.currentUser != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: TextButton(
                      onPressed: () {
                        _navigateToEditProfile();
                      },
                      child: Text(
                        'Link a phone',
                        style: GoogleFonts.poppins(
                            color: Colors.blue, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionCard(
      {required IconData icon,
      required String title,
      required VoidCallback onTap,
      Widget? trailing}) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: theme.textTheme.bodyMedium?.color),
        title: Text(title, style: theme.textTheme.bodyLarge),
        trailing: trailing ??
            Icon(Icons.arrow_forward_ios,
                size: 16, color: theme.textTheme.bodyMedium?.color),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 12.0, top: 8.0),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: Colors.grey.shade500,
            ),
      ),
    );
  }

  void _showDeveloperInfoPopup(BuildContext context) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24.0)),
            child: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 45,
                      backgroundColor: Color(0xFF6366F1),
                      child: Text('MO',
                          style: TextStyle(
                              fontSize: 36,
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 16),
                    Text('Mubarik Osman',
                        style: GoogleFonts.poppins(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Multi-IT Specialist',
                        style: GoogleFonts.poppins(
                            fontSize: 16, color: theme.primaryColor)),
                    const SizedBox(height: 24),
                    Text(
                      'A passionate IT professional bridging robust backend development and stunning visual design to transform concepts into profitable digital realities.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                          height: 1.5,
                          color: theme.textTheme.bodyMedium?.color),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),
                    _buildContactRow(
                        context, Icons.phone_outlined, '+252 63 322 7084'),
                    const SizedBox(height: 12),
                    _buildContactRow(
                        context, Icons.email_outlined, 'info@garaadbixi.com'),
                    const SizedBox(height: 12),
                    _buildContactRow(
                        context, Icons.language_outlined, 'aleencreatives.com'),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () async {
                        final Uri url = Uri.parse('https://wa.me/252633227084');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url,
                              mode: LaunchMode.externalApplication);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Could not open WhatsApp.')),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 40, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30)),
                        elevation: 5,
                        shadowColor: theme.primaryColor.withOpacity(0.4),
                      ),
                      child: Text('Hire Me',
                          style:
                              GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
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
        Icon(icon, color: theme.textTheme.bodyMedium?.color, size: 18),
        const SizedBox(width: 8),
        Text(text,
            style: GoogleFonts.poppins(
                fontSize: 15, color: theme.textTheme.bodyMedium?.color)),
      ],
    );
  }
}

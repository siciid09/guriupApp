// lib/src/features/propert/screens/main_container.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/add_edit_restaurant.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/hotels/discover_reels_screen.dart';
//import 'package:guriup/src/features/hotels/discover_reels_screen.dart.dart';
import 'package:provider/provider.dart';
import 'dart:ui'; // For Blur Effect
import 'dart:math' as math;
import 'dart:async'; // ✅ ADDED: For Guest Timer
import 'package:cloud_firestore/cloud_firestore.dart';
// --- NEW IMPORTS FOR SMART CLIPBOARD TRACKING ---
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- IMPORTS ---
import 'package:guriup/src/features/about/screens/about.dart';
import 'package:guriup/src/features/auth/screens/signup.dart'; // Required for redirection
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/screens/home.dart';
import 'package:guriup/src/features/propert/screens/fav.dart';
import 'package:guriup/src/features/propert/screens/mappro.dart';
import 'package:guriup/src/features/hotels/HotelsMain.dart';

// --- DASHBOARD IMPORTS ---
import 'package:guriup/src/features/admin/screens/newdash/addhotel1.dart';
import 'package:guriup/src/features/admin/screens/agent_dashboard.dart';
import 'package:guriup/src/features/admin/screens/hoteladmin.dart';
import 'package:guriup/src/features/admin/screens/add_pro.dart';
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
import 'package:url_launcher/url_launcher.dart';

class MainContainerScreen extends StatefulWidget {
  const MainContainerScreen({super.key});

  @override
  State<MainContainerScreen> createState() => _MainContainerScreenState();
}

class _MainContainerScreenState extends State<MainContainerScreen> {
  final GlobalKey<State> _home2Key = GlobalKey();
  bool _isFabLoading = false;

  // --- ADDED: Cached user data for instant + button ---
  String? _cachedUserRole;
  bool _hasFetchedRole = false;

  Timer? _guestLoginTimer; // ✅ ADDED: Timer for guest popup

  @override
  void initState() {
    super.initState();
    // ✅ FIX: Removed the forced changeTab(0) post-frame callback.
    // This stops the PageController crash on remount and fixes the frozen tabs!

    // Call our one-time smart clipboard checker!
    _captureReferralCodeEarly();

    // --- ADDED: Pre-fetch user role for instant + button ---
    _preFetchUserRole();

    // ✅ ADDED: Run the smart update checker on launch
    _checkForUpdates();

    // ✅ ADDED: Start the 2-minute guest timer
    _startGuestLoginTimer();
  }

  void _startGuestLoginTimer() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      // If user is a guest, set a timer for 2 minutes (120 seconds)
      _guestLoginTimer = Timer(const Duration(minutes: 2), () {
        if (mounted && FirebaseAuth.instance.currentUser == null) {
          _showGuestActionSheet("Unlock Full Access",
              "Sign in to save favorites, chat directly with agents, and track your bookings!");
        }
      });
    }
  }

  @override
  void dispose() {
    _guestLoginTimer?.cancel(); // ✅ Clean up timer to prevent memory leaks
    super.dispose();
  }

  Future<void> _preFetchUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        // ✅ API Fetch
        Map<String, dynamic>? userData = await ApiService.getUserProfile(user.uid);
        
        // --- SMART FALLBACK START ---
        if (userData == null || userData['role'] == null || userData['role'] == 'user') {
          try {
            final agentRes = await http.get(Uri.parse('https://www.guriup.com/api/agents?id=${user.uid}'));
            if (agentRes.statusCode == 200) {
              final agentData = json.decode(agentRes.body);
              if (agentData != null && (agentData['id'] != null || agentData['userid'] != null)) {
                userData ??= {};
                userData['role'] = 'reagent';
              } else {
                final hotelRes = await http.get(Uri.parse('https://www.guriup.com/api/hotels?adminId=${user.uid}'));
                if (hotelRes.statusCode == 200) {
                  final hotelData = json.decode(hotelRes.body);
                  if (hotelData['hotels'] != null && hotelData['hotels'].isNotEmpty) {
                    userData ??= {};
                    userData['role'] = 'hoadmin';
                  }
                }
              }
            }
          } catch (e) {
            debugPrint("Smart Fallback Error: $e");
          }
        }
        // --- SMART FALLBACK END ---

        if (userData != null && mounted) {
          setState(() {
            _cachedUserRole = userData?['role'] ?? 'user';
            _hasFetchedRole = true;
          });
        }
      } catch (e) {
        debugPrint("Error pre-fetching role: $e");
      }
    }
  }

  // ====================================================================
  //                   SMART UPDATE CHECKER (NEW)
  // ====================================================================
  // ✅ IMPORTANT: Increase this number manually in your code every time
  // you upload a new version to the Google Play Store!
  static const int CURRENT_APP_VCODE = 1;

  Future<void> _checkForUpdates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPromptString = prefs.getString('last_update_prompt_time');
      DateTime? lastPrompt;

      if (lastPromptString != null) {
        lastPrompt = DateTime.tryParse(lastPromptString);
      }

      // ✅ Fetch version info from Supabase via Next.js API!
      final response = await http.get(Uri.parse('https://www.guriup.com/api/versions'));
      if (response.statusCode != 200) return;

      final List<dynamic> versionDocs = json.decode(response.body);
      if (versionDocs.isEmpty) return;

      final data = versionDocs.first;
      final int vcode = data['vcode'] ?? 1;
      final int minVcode = data['min_vcode'] ?? 1;
      final bool force = data['force'] ?? false;
      final String url = data['url'] ?? '';
      final String vname = data['vname'] ?? '1.0.0';

      // Check if a newer version exists in the database
      if (CURRENT_APP_VCODE < vcode) {
        // It is forced IF the DB says force = true, OR if their app is dangerously outdated
        final bool isForced = force || (CURRENT_APP_VCODE < minVcode);

        // If it's NOT forced, check if we should snooze it
        if (!isForced && lastPrompt != null) {
          final difference = DateTime.now().difference(lastPrompt).inDays;
          if (difference < 3) {
            return; // Snoozed: Less than 3 days have passed, stay silent.
          }
        }

        if (mounted) {
          _showModernUpdateDialog(isForced, url, vname);
        }
      }
    } catch (e) {
      debugPrint("Update check failed: $e");
    }
  }

  void _showModernUpdateDialog(
      bool isForced, String url, String versionString) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      barrierDismissible: !isForced, // ✅ Block tapping outside if forced
      builder: (ctx) => PopScope(
        canPop: !isForced, // ✅ Block Android back button if forced
        child: Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: theme.cardColor,
          elevation: 20,
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Glowing Rocket Icon
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.rocket_launch_rounded,
                      color: Colors.blue, size: 48),
                ),
                const SizedBox(height: 20),
                Text(
                  "Update Available!",
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Version $versionString is now available. Get the latest features, bug fixes, and improvements.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 13, color: Colors.grey[600], height: 1.5),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      // ✅ FIXED: Hardcoded your exact Play Store link!
                      final Uri launchUri = Uri.parse(
                          "https://play.google.com/store/apps/details?id=com.myguri.me");
                      if (await canLaunchUrl(launchUri)) {
                        await launchUrl(launchUri,
                            mode: LaunchMode.externalApplication);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: Text("UPDATE NOW",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold, letterSpacing: 1)),
                  ),
                ),
                // Only show "Later" if it's NOT a forced update
                if (!isForced) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () async {
                      // Save the exact time they snoozed it
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('last_update_prompt_time',
                          DateTime.now().toIso8601String());
                      if (mounted) Navigator.pop(ctx);
                    },
                    child: Text("Maybe Later",
                        style: GoogleFonts.poppins(
                            color: Colors.grey, fontWeight: FontWeight.w600)),
                  ),
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ====================================================================
  //             ONE-TIME SMART CLIPBOARD TRACKER (NEW)
  // ====================================================================
  Future<void> _captureReferralCodeEarly() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Check if we've already done this check before
      final hasChecked =
          prefs.getBool('has_checked_clipboard_for_referral') ?? false;
      if (hasChecked) return; // Exit immediately if already checked

      // 2. Mark that we are checking it now so we never check again
      await prefs.setBool('has_checked_clipboard_for_referral', true);

      // 3. Read clipboard safely
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data != null &&
          data.text != null &&
          data.text!.startsWith('GURIUP_REF:')) {
        // Extract the code
        final code = data.text!.replaceAll('GURIUP_REF:', '');

        // Save it safely to local storage for when they eventually sign up
        await prefs.setString('saved_referral_code', code);

        // Clear the clipboard so it's clean
        await Clipboard.setData(const ClipboardData(text: ''));
        debugPrint("Successfully captured referral code at launch: $code");
      }
    } catch (e) {
      debugPrint("Clipboard check error: $e");
    }
  }
  // ====================================================================

  // --- THE 6 TABS ---
  List<Widget> get _pages => <Widget>[
        Home2(key: _home2Key), // 0: Home
        const HotelsMainScreen(), // 1: Hotels
        const DiscoverReelsScreen(), // 2: Reels (Added)
        const MapScreen(), // 3: Map
        const Favo(), // 4: Favorites
        const AboutScreen(), // 5: Settings
      ];

  // ====================================================================
  //                   SMART "+" BUTTON LOGIC (UPDATED)
  // ====================================================================
  Future<void> _handleFabClick() async {
    final user = FirebaseAuth.instance.currentUser;

    // --- FIX: GUEST LOGIC WITH MODERN POPUP ---
    if (user == null) {
      _showGuestActionSheet(
          context.tr('login_to_list') ?? 'Login Required', 
          context.tr('need_login_add') ?? 'Please sign in to add listings.');
      return;
    }

    // --- INSTANT ROUTING (Uses cached role to load instantly) ---
    if (_hasFetchedRole) {
      _routeBasedOnRole(_cachedUserRole ?? 'user');
      return;
    }

    // FALLBACK: If cache isn't ready yet (e.g. they clicked it within 1 millisecond of opening the app)
    setState(() => _isFabLoading = true);

    try {
      // ✅ API Fetch
      Map<String, dynamic>? userData = await ApiService.getUserProfile(user.uid);
      
      // --- SMART FALLBACK START ---
      if (userData == null || userData['role'] == null || userData['role'] == 'user') {
        userData ??= {};
        
        // 1. Check Hotels FIRST (Independent of Agents API)
        try {
          final hotelRes = await http.get(Uri.parse('https://www.guriup.com/api/hotels?adminId=${user.uid}'));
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
              }
            }
          } catch (e) {
            debugPrint("Agent Fallback Error: $e");
          }
        }
      }
      // --- SMART FALLBACK END ---

      if (!mounted) return;

      final role = userData?['role'] ?? 'user';
      _cachedUserRole = role; // Cache it for next time
      _hasFetchedRole = true;

      _routeBasedOnRole(role);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Connection issue. Please try again.",
                  style: TextStyle(color: Colors.white)),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isFabLoading = false);
    }
  }

  // --- HELPER: Handles the actual popup logic ---
  void _routeBasedOnRole(String role) {
    if (role == 'hoadmin') {
      _showHotelAdminOptions();
    } else if (role == 'reagent') {
      _showAgentOptions();
    } else {
      _showRoleSelectionSheet();
    }
  }

  // --- FIX: MODERN GUEST POPUP ---
  // --- FIX: MODERN GUEST POPUP (Made Responsive) ---
  void _showGuestActionSheet(String title, String subtitle) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled:
          true, // ✅ FIX 1: Allows it to adjust to the screen dynamically
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        // ✅ FIX 2: Added dynamic bottom padding so it never hides behind device navigation bars
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Icon(Icons.lock_outline_rounded,
                size: 50, color: theme.primaryColor),
            const SizedBox(height: 16),
            Text(title,
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: Colors.grey)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()));
                },
                child: Text(context.tr('login_signup'),
                    style: GoogleFonts.poppins(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.tr('cancel'),
                  style: GoogleFonts.poppins(color: Colors.grey)),
            )
          ],
        ),
      ),
    );
  }

  // --- 1. HOTEL ADMIN OPTIONS (Modern) ---
// --- 1. HOTEL ADMIN OPTIONS (Modern) ---
  void _showHotelAdminOptions() {
    _showModernBottomSheet(
      title: "Hotel Management",
      children: [
        _buildActionTile(Icons.add_circle_outline, Colors.blue, "Add Room",
            "Add a new room to your hotel", () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddEditRoomPage()));
        }),
        // --- NEW: ADD RESTAURANT BUTTON ---
        _buildActionTile(Icons.restaurant_menu_rounded, Colors.red,
            "Add Restaurant", "List a dining option for your hotel", () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddEditRestaurantPage()));
        }),
        // -----------------------------------
        _buildActionTile(Icons.dashboard_customize_outlined, Colors.orange,
            "Hotel Dashboard", "Manage bookings and hotel profile", () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const HotelAdminScreen()));
        }),
      ],
    );
  }

  // --- 2. AGENT OPTIONS (Modern) ---
  void _showAgentOptions() {
    _showModernBottomSheet(
      title: "Agent Dashboard",
      children: [
        _buildActionTile(Icons.add_home_work, Colors.green, "Add Property",
            "List a new residential or commercial property", () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddPropertyScreen()));
        }),
        _buildActionTile(Icons.manage_accounts_outlined, Colors.purple,
            "Manage Profile", "Edit listings and view chat leads", () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AgentDashboardScreen()));
        }),
      ],
    );
  }

  // --- 3. ROLE SELECTION (New User) ---
  void _showRoleSelectionSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        // ✅ Dynamic Bottom Padding prevents options from hiding under OS nav bar
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor, // Dark mode ready
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text(context.tr('partner_with_us'),
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),
            Text(context.tr('select_business_type'),
                style:
                    GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12)),
            const SizedBox(height: 30),

            // OPTION A: HOTEL (Direct Navigation)
            _buildModernRoleCard(
                icon: Icons.hotel_class_rounded,
                color: Colors.orange,
                title: context.tr('hotel_owner'),
                desc: context.tr('hotel_owner_desc'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AddHotelPage()));
                  _preFetchUserRole(); // Auto-refreshes the + button state
                }),

            const SizedBox(height: 16),

            // OPTION B: AGENT (Direct Navigation to Form)
            _buildModernRoleCard(
                icon: Icons.real_estate_agent_rounded,
                color: Colors.blue,
                title: context.tr('property_agent'),
                desc: context.tr('property_agent_desc'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _showAgentRegistrationForm();
                  _preFetchUserRole(); // Auto-refreshes the + button state
                }),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // --- HELPER: MODERN SHEET ---
  void _showModernBottomSheet(
      {required String title, required List<Widget> children}) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        // ✅ Dynamic Bottom Padding fixes hidden bottom items
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor, // Dark mode ready
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text(title,
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }

  // --- HELPER: ACTION TILE ---
  Widget _buildActionTile(
      IconData icon, Color color, String title, String sub, VoidCallback tap) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: color.withOpacity(0.1), blurRadius: 5)
              ]),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(title,
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: theme.textTheme.bodyLarge?.color)),
        subtitle: Text(sub,
            style: GoogleFonts.poppins(
                fontSize: 11,
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7))),
        onTap: tap,
        trailing: Icon(Icons.arrow_forward_ios,
            size: 14, color: color.withOpacity(0.5)),
      ),
    );
  }

  // --- HELPER: ROLE CARD ---
  Widget _buildModernRoleCard(
      {required IconData icon,
      required Color color,
      required String title,
      required String desc,
      required VoidCallback onTap}) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor, // Dark mode ready
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor.withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [color.withOpacity(0.2), color.withOpacity(0.05)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: theme.textTheme.bodyLarge?.color)),
                  const SizedBox(height: 4),
                  Text(desc,
                      style: GoogleFonts.poppins(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withOpacity(0.7),
                          fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[300]),
          ],
        ),
      ),
    );
  }

  Future<void> _showAgentRegistrationForm() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _AgentRegistrationForm(),
    );
  }

  // ====================================================================
  // ====================================================================
  //                         MAIN UI BUILD
  // ====================================================================
  @override
  Widget build(BuildContext context) {
    final filterProvider = context.watch<FilterProvider>();
    final showFab =
        filterProvider.tabIndex == 0 || filterProvider.tabIndex == 1;
    final theme = Theme.of(context);

    return PopScope(
      canPop:
          filterProvider.tabIndex == 0, // Only allow system pop on the Home tab
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (filterProvider.tabIndex != 0) {
          filterProvider
              .changeTab(0); // Jump back to home if exiting from another tab
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        // ✅ FIX: Added SafeArea here so the UI doesn't bleed into the top notch
        body: SafeArea(
          top: true,
          bottom: false,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 90),
                child: PageView(
                  controller: filterProvider.pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) => filterProvider.setTabIndex(index),
                  children: _pages,
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.only(
                      top: 16,
                      bottom: 16 + MediaQuery.of(context).padding.bottom),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -5))
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNavItem(Icons.home, Icons.home_outlined,
                          context.tr('nav_home'), 0, filterProvider),
                      _buildNavItem(Icons.hotel, Icons.hotel_outlined,
                          context.tr('nav_hotels'), 1, filterProvider),
                      _buildNavItem(
                          Icons.play_circle_filled_rounded,
                          Icons.play_circle_outline_rounded,
                          context.tr('nav_reels') ?? 'Reels',
                          2,
                          filterProvider),
                      _buildNavItem(Icons.map, Icons.map_outlined,
                          context.tr('nav_map'), 3, filterProvider),
                      _buildNavItem(Icons.favorite, Icons.favorite_border,
                          context.tr('nav_favorites'), 4, filterProvider),
                      _buildNavItem(Icons.settings, Icons.settings_outlined,
                          context.tr('nav_profile'), 5, filterProvider),
                    ],
                  ),
                ),
              ),
              if (showFab)
                Positioned(
                  bottom: 75 + MediaQuery.of(context).padding.bottom,
                  left: MediaQuery.of(context).size.width / 2 - 28,
                  child: FloatingActionButton(
                    onPressed: _isFabLoading ? null : _handleFabClick,
                    backgroundColor: theme.primaryColor,
                    elevation: 10,
                    shape: const CircleBorder(),
                    child: _isFabLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Icon(Icons.add, color: Colors.white, size: 32),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --- FIX: NAVIGATION GUEST CHECK ---
  Widget _buildNavItem(
      IconData sel, IconData unsel, String lab, int idx, FilterProvider prov) {
    final active = prov.tabIndex == idx;
    final theme = Theme.of(context);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          // --- FIX: GUEST CHECK FOR FAVORITES (Now Index 4 due to Reels insertion) ---
          if (idx == 4 && FirebaseAuth.instance.currentUser == null) {
            _showGuestActionSheet(
                context.tr('favorites_locked') ?? 'Locked',
                context.tr('signin_to_view_favs') ??
                    'Sign in to view favorites');
            return;
          }
          prov.changeTab(idx);
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ✅ Subtle size bump (24 -> 26) for better visibility without crowding
            Icon(active ? sel : unsel,
                size: 26, color: active ? theme.primaryColor : Colors.grey),
            const SizedBox(height: 4),
            Text(lab,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                    // ✅ Subtle size bump (10 -> 11) for crisp readability
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: active ? theme.primaryColor : Colors.grey)),
          ],
        ),
      ),
    );
  }
}

// ====================================================================
//                MODERN AGENT REGISTRATION FORM
// ====================================================================
class _AgentRegistrationForm extends StatefulWidget {
  const _AgentRegistrationForm();
  @override
  State<_AgentRegistrationForm> createState() => _AgentRegistrationFormState();
}

class _AgentRegistrationFormState extends State<_AgentRegistrationForm> {
  final _formKey = GlobalKey<FormState>();

  // --- CONTROLLERS ---
  final _name = TextEditingController();
  final _slug = TextEditingController();
  bool _slugManuallyEdited = false;
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _desc = TextEditingController();

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    if (!_slugManuallyEdited) {
      String autoSlug = _name.text
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'),
              '-') // Replace spaces/special chars with hyphens
          .replaceAll(
              RegExp(r'^-+|-+$'), ''); // Remove leading/trailing hyphens
      _slug.text = autoSlug;
    }
  }

  @override
  void dispose() {
    _name.removeListener(_onNameChanged);
    _slug.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final String agencyName = _name.text.trim();
      final String finalSlug = _slug.text.trim().toLowerCase();

      // Prepare payload for API Upgrade
      final payload = {
        'firebaseUid': user.uid,
        'email': user.email ?? "",
        'fullName': user.displayName ?? agencyName,
        'phone': _phone.text.trim(),
        'role': 'reagent',
        'authMethod': 'email_password',
        'photoUrl': user.photoURL ?? "",
        'slug': finalSlug,
        'businessName': agencyName,
        'city': _city.text.trim(),
        'whatsappNumber': _whatsapp.text.trim(),
        'bio': _desc.text.trim(),
        'specialty': 'Residential', // Default
      };

      // ✅ Call API to seamlessly upgrade existing user to Agent
      await ApiService.registerUser(payload);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Welcome! You are now an Agent."),
            backgroundColor: Colors.green));
        // Redirect to Dashboard
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AgentDashboardScreen()));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor, // Dark mode ready
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        // ✅ Pushes the "REGISTER NOW" button up so it doesn't get hidden
        padding: EdgeInsets.fromLTRB(
            24, 10, 24, 24 + MediaQuery.of(context).padding.bottom),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pull Handle
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 20),

              Text("Complete Profile",
                  style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.bodyLarge?.color)),
              Text("Enter your agency details to start selling",
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 25),

              _buildModernField(_name, "Agency Name *", Icons.business),
              const SizedBox(height: 15),
              _buildModernField(
                  _slug, "URL Slug (e.g. my-agency) *", Icons.link,
                  onChanged: (val) {
                _slugManuallyEdited = true;
              }),
              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                      child: _buildModernField(_phone, "Phone *", Icons.phone,
                          isPhone: true)),
                  const SizedBox(width: 15),
                  Expanded(
                      child: _buildModernField(
                          _whatsapp, "WhatsApp *", Icons.message,
                          isPhone: true)),
                ],
              ),
              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                      child: _buildModernField(
                          _city, "City *", Icons.location_city)),
                  const SizedBox(width: 15),
                  Expanded(
                      child: _buildModernField(
                          _address, "Address *", Icons.pin_drop)),
                ],
              ),
              const SizedBox(height: 15),

              TextFormField(
                controller: _desc,
                maxLength: 150,
                maxLines: 3,
                style: GoogleFonts.poppins(
                    fontSize: 14, color: theme.textTheme.bodyLarge?.color),
                decoration: InputDecoration(
                  labelText: "Bio / Description",
                  labelStyle:
                      TextStyle(color: theme.textTheme.bodyMedium?.color),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none),
                  filled: true,
                  fillColor: theme.cardColor, // Dark mode ready
                  contentPadding: const EdgeInsets.all(16),
                ),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),

              const SizedBox(height: 25),

              SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor, // Matching Home Blue
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 5,
                      shadowColor: theme.primaryColor.withOpacity(0.3),
                    ),
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text("REGISTER NOW",
                            style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1)),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernField(TextEditingController c, String l, IconData i,
      {bool isPhone = false, void Function(String)? onChanged}) {
    final theme = Theme.of(context);
    return TextFormField(
        controller: c,
        onChanged: onChanged,
        keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
        style: GoogleFonts.poppins(
            fontSize: 14, color: theme.textTheme.bodyLarge?.color),
        decoration: InputDecoration(
          labelText: l,
          labelStyle: TextStyle(color: theme.textTheme.bodyMedium?.color),
          prefixIcon: Icon(i, size: 20, color: Colors.grey[600]),
          filled: true,
          fillColor: theme.cardColor, // Dark mode ready
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        validator: (v) => v!.isEmpty ? "Required" : null);
  }
}

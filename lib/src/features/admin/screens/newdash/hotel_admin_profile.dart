import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:guriup/src/core/language_provider.dart'; // For translations

// IMPORTANT: Update these imports to match your actual file structure
import 'package:guriup/src/features/admin/screens/newdash/edithotel1.dart';
import 'package:guriup/src/features/admin/screens/newdash/add_edit_room.dart';
import 'package:guriup/src/features/admin/screens/newdash/hotel_settings.dart';
import 'package:guriup/src/features/admin/screens/newdash/restaurantman.dart';
import 'package:guriup/src/features/admin/screens/newdash/roomsman.dart';

class HotelAdminProfileScreen extends StatefulWidget {
  final String hotelId;
  final Map<String, dynamic> hotelData;

  const HotelAdminProfileScreen({
    super.key,
    required this.hotelId,
    required this.hotelData,
  });

  @override
  State<HotelAdminProfileScreen> createState() =>
      _HotelAdminProfileScreenState();
}

class _HotelAdminProfileScreenState extends State<HotelAdminProfileScreen> {
  bool _isDeleting = false;
  bool _isArchived = false;

  @override
  void initState() {
    super.initState();
    _isArchived = widget.hotelData['isArchived'] ?? false;
  }

  Future<void> _toggleArchive(bool value) async {
    setState(() => _isArchived = value);
    try {
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .update({'isArchived': value});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(value
              ? "Hotel hidden from app (Archived)"
              : "Hotel is now visible to customers"),
          backgroundColor: value ? Colors.orange : Colors.green,
        ));
      }
    } catch (e) {
      setState(() => _isArchived = !value); // Revert on error
      debugPrint("Error updating archive status: $e");
    }
  }

  // =====================================================================
  // 🔴 THE ULTIMATE SAFE DELETE ENGINE
  // =====================================================================
  Future<void> _deleteImageSafely(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) return;
    try {
      final ref = FirebaseStorage.instance.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      debugPrint("Could not delete image: $imageUrl. Error: $e");
    }
  }

  Future<void> _executeFullDeletion() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        (user.uid != widget.hotelData['ownerId'] &&
            user.uid != widget.hotelData['hotelAdminId'])) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Unauthorized: You do not own this hotel.'),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isDeleting = true);

    try {
      final db = FirebaseFirestore.instance;
      final hotelRef = db.collection('hotels').doc(widget.hotelId);
      final batch = db.batch();

      // 1. Delete Hotel Images from Storage safely (checking for nulls)
      List<dynamic> hotelImages = widget.hotelData['images'] ?? [];
      for (var img in hotelImages) {
        if (img != null) await _deleteImageSafely(img.toString());
      }

      // 2. Fetch & Delete Rooms (Images + Docs)
      final roomsSnap = await hotelRef.collection('rooms').get();
      for (var doc in roomsSnap.docs) {
        List<dynamic> roomImages = doc.data()['images'] ?? [];
        for (var img in roomImages) {
          if (img != null) await _deleteImageSafely(img.toString());
        }
        batch.delete(doc.reference);
      }

      // 3. Fetch & Delete Restaurants (Images + Docs)
      final restSnap = await hotelRef.collection('restaurants').get();
      for (var doc in restSnap.docs) {
        List<dynamic> restImages = doc.data()['images'] ?? [];
        for (var img in restImages) {
          if (img != null) await _deleteImageSafely(img.toString());
        }
        batch.delete(doc.reference);
      }

      // 4. Delete associated Bookings (Fixed Cascade Target)
      final bookingsSnap = await db
          .collection('bookings')
          .where('hotelId', isEqualTo: widget.hotelId)
          .get();
      for (var doc in bookingsSnap.docs) {
        batch.delete(doc.reference);
      }

      // 5. Delete associated Subscription History (Clears upgrade logs)
      final subSnap = await db
          .collection('subscription_history')
          .where('userId', isEqualTo: widget.hotelId)
          .get();
      for (var doc in subSnap.docs) {
        batch.delete(doc.reference);
      }

      // 6. Revert Admin & Owner Roles back to normal user and remove Premium limits
      final Map<String, dynamic> userResetData = {
        'managedHotelId': FieldValue.delete(),
        'isHotelOwner': FieldValue.delete(),
        'role': 'user',
        'planTier': 'free',
        'planExpiryDate': FieldValue.delete(),
        'isVerified': false,
      };

      final String? ownerId = widget.hotelData['ownerId'];
      final String? adminId = widget.hotelData['hotelAdminId'];

      // Use SetOptions(merge: true) to safely delete fields even if the doc is missing other data
      if (ownerId != null) {
        batch.set(db.collection('users').doc(ownerId), userResetData, SetOptions(merge: true));
      }
      if (adminId != null && adminId != ownerId) {
        batch.set(db.collection('users').doc(adminId), userResetData, SetOptions(merge: true));
      }

      // 7. Finally, delete the main hotel document
      batch.delete(hotelRef);
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr('hotel_deleted_success') ??
              'Hotel completely deleted.'),
          backgroundColor: Colors.green,
        ));
        // Pop twice to go back to the main dashboard
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${context.tr('error_deleting') ?? 'Error'}: $e'),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  // =====================================================================
  // 🛑 THE CONFIRMATION DIALOG (Type to Delete)
  // =====================================================================
  void _showDeleteConfirmation() {
    final TextEditingController confirmController = TextEditingController();
    final String expectedWord = context.tr('delete_keyword') ?? 'DELETE';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final bool isMatch = confirmController.text.trim() == expectedWord;

            return AlertDialog(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.red, size: 28),
                  const SizedBox(width: 8),
                  Text(
                    context.tr('danger_zone') ?? 'Danger Zone',
                    style: GoogleFonts.poppins(
                        color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('delete_hotel_warning') ??
                        'This will permanently delete this hotel, all its rooms, restaurants, and images. This cannot be undone.',
                    style: GoogleFonts.poppins(fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "${context.tr('type_to_confirm') ?? 'Type'} '$expectedWord' ${context.tr('to_confirm') ?? 'to confirm'}:",
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: confirmController,
                    onChanged: (val) =>
                        setDialogState(() {}), // Refresh dialog UI
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(context).cardColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red, width: 2)),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(context.tr('cancel') ?? 'Cancel',
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isMatch ? Colors.red : Colors.grey,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isMatch
                      ? () {
                          Navigator.pop(ctx);
                          _executeFullDeletion();
                        }
                      : null,
                  child: Text(
                      context.tr('delete_permanently') ?? 'Delete Permanently',
                      style: GoogleFonts.poppins(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // =====================================================================
  // 🎨 THE SUPER MODERN UI BUILDER
  // =====================================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final String hotelName = widget.hotelData['name'] ?? 'My Hotel';
    final String imageUrl = (widget.hotelData['images'] != null &&
            widget.hotelData['images'].isNotEmpty)
        ? widget.hotelData['images'][0]
        : '';

    return Stack(
      children: [
        Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: CustomScrollView(
            slivers: [
              // --- SLEEK PARALLAX HEADER ---
              SliverAppBar(
                expandedHeight: 220.0,
                pinned: true,
                backgroundColor: theme.primaryColor,
                systemOverlayStyle: SystemUiOverlayStyle.light,
                iconTheme: const IconThemeData(color: Colors.white),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding:
                      const EdgeInsets.only(left: 50, bottom: 16, right: 16),
                  title: Text(
                    hotelName,
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 18,
                        shadows: [
                          const Shadow(color: Colors.black87, blurRadius: 10)
                        ]),
                  ),
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      imageUrl.isNotEmpty
                          ? Image.network(imageUrl, fit: BoxFit.cover)
                          : Container(
                              color: Colors.grey[800],
                              child: const Icon(Icons.hotel,
                                  size: 50, color: Colors.white24)),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.8)
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- DASHBOARD CONTENT ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('hotel_management') ?? "Hotel Management",
                          style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.bodyLarge?.color)),
                      const SizedBox(height: 16),

                      // --- 1. EDIT HOTEL INFO ---
                      _buildModernMenuCard(
                        theme: theme,
                        isDark: isDark,
                        icon: Icons.edit_note_rounded,
                        color: const Color(0xFF3B82F6), // Modern Blue
                        title: context.tr('edit_hotel_info') ??
                            "Edit Hotel Information",
                        subtitle: context.tr('edit_hotel_sub') ??
                            "Update name, location, photos, and policies.",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AddEditHotelScreen(
                                hotelId: widget.hotelId,
                                hotelData: widget.hotelData,
                              ),
                            ),
                          );
                        },
                      ),

                      // --- 2. MANAGE ROOMS ---
                      _buildModernMenuCard(
                        theme: theme,
                        isDark: isDark,
                        icon: Icons.king_bed_rounded,
                        color: const Color(0xFF10B981), // Modern Green
                        title: context.tr('manage_rooms') ?? "Manage Rooms",
                        subtitle: context.tr('manage_rooms_sub') ??
                            "Manage your room inventory and bookings.",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              // FIX: Successfully routes to the Master Room Dashboard
                              builder: (_) =>
                                  RoomManagementScreen(hotelId: widget.hotelId),
                            ),
                          );
                        },
                      ),

                      // --- 3. MANAGE RESTAURANTS ---
                      _buildModernMenuCard(
                        theme: theme,
                        isDark: isDark,
                        icon: Icons.restaurant_menu_rounded,
                        color: const Color(0xFFF59E0B), // Modern Amber
                        title: context.tr('manage_dining') ?? "Manage Dining",
                        subtitle: context.tr('manage_dining_sub') ??
                            "Update restaurant menus and live orders.",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RestaurantManScreen(),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // --- SHOW/HIDE HOTEL IN APP (ARCHIVE TOGGLE) ---
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color:
                              isDark ? const Color(0xFF1E1E1E) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? Colors.white10
                                : Colors.black.withOpacity(0.05),
                            width: 1.5,
                          ),
                          boxShadow: [
                            if (!isDark)
                              BoxShadow(
                                color: Colors.blue.withOpacity(0.05),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              )
                          ],
                        ),
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          activeColor: Colors.blue,
                          secondary: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                shape: BoxShape.circle),
                            child: Icon(
                                _isArchived
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: Colors.blue,
                                size: 26),
                          ),
                          title: Text(
                            "Show Hotel in App",
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          subtitle: Text(
                            _isArchived
                                ? "Currently hidden from customers."
                                : "Visible and accepting bookings.",
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                          // If it is NOT archived, the switch is ON (True)
                          value: !_isArchived,
                          // If user turns switch OFF (false), we want to Archive it (true)
                          onChanged: (val) => _toggleArchive(!val),
                        ),
                      ),

                      const SizedBox(height: 32),
                      Text(
                          context.tr('settings_and_support') ??
                              "Settings & Danger Zone",
                          style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.bodyLarge?.color)),
                      const SizedBox(height: 16),

                      // --- 4. SETTINGS ---
                      _buildModernMenuCard(
                        theme: theme,
                        isDark: isDark,
                        icon: Icons.settings_rounded,
                        color: Colors.grey.shade600,
                        title: context.tr('account_settings') ??
                            "Account Settings",
                        subtitle: context.tr('account_settings_sub') ??
                            "Manage visibility, alerts, and more.",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => HotelSettingsScreen(
                                hotelId: widget.hotelId,
                                hotelData: widget.hotelData,
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // --- 5. DELETE BUTTON ---
                      _buildModernMenuCard(
                        theme: theme,
                        isDark: isDark,
                        icon: Icons.delete_forever_rounded,
                        color: const Color(0xFFEF4444), // Modern Red
                        title: context.tr('delete_hotel') ?? "Delete Hotel",
                        subtitle: context.tr('delete_hotel_sub') ??
                            "Permanently wipe this hotel and all data.",
                        isDanger: true,
                        onTap: _showDeleteConfirmation,
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // --- FULL SCREEN LOADING OVERLAY ---
        if (_isDeleting)
          Container(
            color: Colors.black.withOpacity(0.7),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: Colors.redAccent),
                  const SizedBox(height: 20),
                  Text(
                    context.tr('deleting_all_data') ??
                        "Scrubbing all data and images...\nPlease do not close the app.",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // Beautiful modern cards that automatically adjust to dark mode
  Widget _buildModernMenuCard({
    required ThemeData theme,
    required bool isDark,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDanger
              ? color.withOpacity(0.3)
              : (isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
          width: 1.5,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: color.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 8),
            )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          splashColor: color.withOpacity(0.1),
          highlightColor: color.withOpacity(0.05),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                // Glowing Icon Container
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: color.withOpacity(isDark ? 0.2 : 0.1),
                            blurRadius: 10,
                            spreadRadius: 1)
                      ]),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(width: 16),

                // Text Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: isDanger
                              ? color
                              : theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),

                // Arrow
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: isDanger ? color.withOpacity(0.5) : Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

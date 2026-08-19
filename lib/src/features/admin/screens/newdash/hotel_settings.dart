import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';

class HotelSettingsScreen extends StatefulWidget {
  final String hotelId;
  final Map<String, dynamic> hotelData;

  const HotelSettingsScreen({
    super.key,
    required this.hotelId,
    required this.hotelData,
  });

  @override
  State<HotelSettingsScreen> createState() => _HotelSettingsScreenState();
}

class _HotelSettingsScreenState extends State<HotelSettingsScreen> {
  bool _isVisible = true;
  bool _notificationsEnabled = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Initialize toggles based on existing data if available
    _isVisible = widget.hotelData['isVisible'] ?? true;
    _notificationsEnabled = widget.hotelData['alertsEnabled'] ?? true;
  }

  Future<void> _updateSetting(String key, bool value) async {
    setState(() => _isSaving = true);
    try {
      final response = await HotelApiService().updateHotel(widget.hotelId, {key: value});
      if (!response.isSuccess) throw Exception(response.message);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('settings_saved') ??
                'Settings updated successfully.'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('${context.tr('error_saving') ?? 'Error saving'}: $e'),
            backgroundColor: Colors.red,
          ),
        );
        // Revert toggle if failed
        setState(() {
          if (key == 'isVisible') _isVisible = !value;
          if (key == 'alertsEnabled') _notificationsEnabled = !value;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: theme.textTheme.bodyLarge?.color),
        title: Text(
          context.tr('account_settings') ?? "Account Settings",
          style: GoogleFonts.poppins(
            color: theme.textTheme.bodyLarge?.color,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: _isSaving
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4.0),
                child: LinearProgressIndicator(color: Colors.blue),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildSectionHeader(context.tr('visibility') ?? "Visibility"),
          _buildModernToggleCard(
            theme: theme,
            isDark: isDark,
            title: context.tr('show_hotel_in_app') ?? "Show Hotel in App",
            subtitle: context.tr('show_hotel_sub') ??
                "Turn off to temporarily hide this hotel from guests.",
            icon: Icons.visibility_rounded,
            color: Colors.blue,
            value: _isVisible,
            onChanged: (val) {
              setState(() => _isVisible = val);
              _updateSetting('isVisible', val);
            },
          ),

          const SizedBox(height: 24),

          _buildSectionHeader(context.tr('notifications') ?? "Notifications"),
          _buildModernToggleCard(
            theme: theme,
            isDark: isDark,
            title: context.tr('booking_alerts') ?? "Booking Alerts",
            subtitle: context.tr('booking_alerts_sub') ??
                "Receive push notifications for new bookings.",
            icon: Icons.notifications_active_rounded,
            color: Colors.orange,
            value: _notificationsEnabled,
            onChanged: (val) {
              setState(() => _notificationsEnabled = val);
              _updateSetting('alertsEnabled', val);
            },
          ),

          const SizedBox(height: 40),

          // Info Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color:
                  isDark ? Colors.blue.withOpacity(0.1) : Colors.blue.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, color: Colors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr('settings_info_note') ??
                        "To delete this hotel permanently, return to the previous screen and use the Danger Zone.",
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color:
                          isDark ? Colors.blue.shade200 : Colors.blue.shade800,
                    ),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, left: 4.0),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey[500],
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildModernToggleCard({
    required ThemeData theme,
    required bool isDark,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
          width: 1.5,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 5),
            )
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: SwitchListTile(
          activeColor: color,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          secondary: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          title: Text(
            title,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ),
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }
} // TODO Implement this library.

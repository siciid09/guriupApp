import 'dart:async';
import 'dart:ui'; // For ImageFilter
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, SystemUiOverlayStyle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/profile/agent.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart'; // ✅ ADDED VIDEO PLAYER

// --- INTERNAL IMPORTS ---
import 'package:guriup/src/features/chat/chat_screen.dart';
// --- INTERNAL IMPORTS ---
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
//import 'package:guriup/src/features/profile/agents/profile.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Property property;
  final String heroTagPrefix;

  const PropertyDetailScreen({
    super.key,
    required this.property,
    this.heroTagPrefix = 'list',
  });

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  final _pageController = PageController();
  int _selectedTabIndex = 0;
  final Completer<GoogleMapController> _mapController = Completer();
  String? _darkMapStyle;

  // --- STATE VARIABLES ---
  bool _isAgentPro = false; // To store if the agent is paid/pro
  bool _isLoadingAgent = true;

  // UI Expansion States
  bool _showAllFeatures = false;
  bool _showAllAmenities = false;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
    _fetchAgentStatus(); // Check if agent is paid
    _recordUserView(); // Track user activity
  }

  Future<void> _loadMapStyle() async {
    try {
      _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
      if (_mapController.isCompleted) {
        final controller = await _mapController.future;
        if (mounted && Theme.of(context).brightness == Brightness.dark) {
          await controller.setMapStyle(_darkMapStyle);
        }
      }
    } catch (e) {
      debugPrint("Map style load error: $e");
    }
  }

  Future<void> _recordUserView() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String viewKey = 'viewed_property_${widget.property.id}';

      // --- FIX: UNIQUE DEVICE VIEWS ONLY (SAVES DATABASE READS) ---
      if (prefs.getBool(viewKey) == true) {
        return;
      }

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        // ✅ API FIX: Track property view securely via backend
        await HotelApiService().trackEvent(
          eventType: 'view_property',
          hotelId: widget.property.agentId, // Maps to agentId natively
          roomId: widget.property.id,       // Passed securely into payload mapping
        );
      }

      // Save to local storage so they are never counted again for this device
      await prefs.setBool(viewKey, true);
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  Future<void> _fetchAgentStatus() async {
    try {
      // ✅ REPLACED: Fetching agent strictly via Supabase API
      final agentData = await ApiService.getAgent(widget.property.agentId);

      if (mounted) {
        setState(() {
          final data = agentData ?? {};
          final plan = (data['planTier'] ?? 'free').toString().toLowerCase();

          // ✅ Unified multi-tier gatekeeper logic
          final isPlanPro = plan != 'free';
          final isManuallyVerified = data['isVerified'] == true || data['agentVerified'] == true;

          _isAgentPro = isPlanPro || isManuallyVerified || widget.property.isPro;
          _isLoadingAgent = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingAgent = false);
    }
  }
  // --- ACTIONS ---

  void _shareProperty() {
    final propertyUrl = "https://www.guriup.com/properties/${widget.property.id}";
    Share.share(
      'Check out this property: ${widget.property.title}\n\nView it here: $propertyUrl',
      subject: 'Property For You: ${widget.property.title}',
    );
  }

  void _openFullScreenMap() {
    if (!_isAgentPro) {
      _showRestrictedAccessDialog(featureName: "Map Location");
      return;
    }
    if (widget.property.coordinates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location data is not available.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => FullScreenMapScreen(property: widget.property),
    ));
  }

  void _openFullScreenGallery(final int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FullScreenImageViewer(
          imageUrls: widget.property.images,
          initialIndex: initialIndex,
          heroTagPrefix: widget.heroTagPrefix,
        ),
      ),
    );
  }

  // --- CONTACT LOGIC ---

  // ✅ NEW: Smart Phone Fetcher for Actions
  Future<String> _getVerifiedPhone(String? propertyPhone) async {
    if (!_isAgentPro) return "252653227084"; // 🟢 Free always routes to GuriUp
    if (propertyPhone != null && propertyPhone.isNotEmpty) return propertyPhone;

    // 🟢 Fallback to Agent's profile phone if property phone is empty
    try {
      var agentData = await ApiService.getAgent(widget.property.agentId);
      Map<String, dynamic>? data;

      if (agentData != null && agentData['agent'] != null) {
        data = agentData['agent'];
      } else {
        data = await ApiService.getUserProfile(widget.property.agentId);
      }
      
      if (data != null) {
        final agentPhone = data['phone'] ?? data['whatsappNumber'];
        if (agentPhone != null && agentPhone.toString().isNotEmpty) {
          return agentPhone.toString();
        }
      }
    } catch (e) {
      debugPrint("Could not fetch agent phone: $e");
    }
    return "252653227084"; // Final safety fallback
  }

  void _handleCall(String? phone) async {
    _trackContactClick('call');
    final String finalPhone = await _getVerifiedPhone(phone); // ✅ FIXED
    final Uri url = Uri.parse("tel:$finalPhone");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  void _handleWhatsApp(String? phone) async {
    _trackContactClick('whatsapp');
    final String finalPhone = await _getVerifiedPhone(phone); // ✅ FIXED
    final cleanPhone = finalPhone.replaceAll(RegExp(r'\D'), '');
    final Uri url = Uri.parse(
        "https://wa.me/$cleanPhone?text=Hello, I saw this property on GuriUp: ${widget.property.title}");
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _startChatWithAgent() async {
    // Chat is always allowed (Free or Paid)
    final property = widget.property;
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to contact the agent.')),
      );
      return;
    }

    if (currentUser.uid == property.agentId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You cannot start a chat with yourself.")),
      );
      return;
    }

    final participants = [currentUser.uid, property.agentId]..sort();
    final chatId = '${participants.join('_')}_${property.id}';
    final chatDocRef =
        FirebaseFirestore.instance.collection('chats').doc(chatId);

    await chatDocRef.set({
      'participants': participants,
      'propertyId': property.id,
      'propertyTitle': property.title,
      'propertyImage': property.images.isNotEmpty ? property.images.first : '',
      'users': [currentUser.displayName ?? 'User', property.agentName],
      'userNames': {
        currentUser.uid: currentUser.displayName ?? 'Customer',
        property.agentId: property.agentName,
      },
      'lastMessageTime': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    _trackContactClick('chat');

    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => ChatScreen(
        chatId: chatId,
        recipientId: property.agentId,
        recipientName: property.agentName,
      ),
    ));
  }

  void _trackContactClick(String type) async {
    // ✅ FIX: Point to unified analytics_views and use standard keys
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        // ✅ API FIX: Track property contact clicks via backend
        await HotelApiService().trackEvent(
          eventType: 'click_$type',
          hotelId: widget.property.agentId,
          roomId: widget.property.id, // Maps to propertyId securely in the payload
        );
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  // --- DIALOGS ---

  void _showRestrictedAccessDialog({required String featureName}) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.shield_outlined, color: Colors.amber, size: 40),
              ),
              const SizedBox(height: 24),
              Text(context.tr('unverified_agent') ?? "Unverified Agent",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w900, 
                      fontSize: 22, 
                      letterSpacing: -0.5, 
                      color: isDark ? Colors.white : Colors.black)),
              const SizedBox(height: 12),
              Text(
                context
                        .tr('unverified_agent_warning')
                        ?.replaceAll('{feature}', featureName) ??
                    "For your safety, direct contact ($featureName) is disabled because this agent is not yet verified.\n\nPlease use the secure In-App Chat for all communications.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, height: 1.6, color: isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text("Understood",
                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.grey[500])),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startChatWithAgent();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        elevation: 4,
                        shadowColor: brandBlue.withOpacity(0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text("Start Chat",
                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showContactOptionsModal() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 32),
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.85) : Colors.white.withOpacity(0.9),
              border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[700] : Colors.grey[300],
                    borderRadius: BorderRadius.circular(10)
                  )
                ),
                Text(context.tr('contact_agent') ?? "Contact Agent",
                    style: GoogleFonts.poppins(
                        fontSize: 24, 
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w900, 
                        color: theme.textTheme.bodyLarge?.color)),
                const SizedBox(height: 28),

                // 1. CHAT (Primary Action)
                _buildModalContactTile(
                  theme: theme,
                  icon: Icons.chat_bubble_rounded,
                  label: context.tr('in_app_chat') ?? "In-App Chat",
                  subLabel: context.tr('secure_recommended') ?? "Secure & Recommended",
                  color: brandBlue,
                  onTap: () {
                    Navigator.pop(ctx);
                    _startChatWithAgent();
                  },
                ),
                const SizedBox(height: 16),

                // 2. WHATSAPP
                _buildModalContactTile(
                  theme: theme,
                  icon: Icons.chat_rounded,
                  label: context.tr('whatsapp') ?? "WhatsApp",
                  subLabel: _isAgentPro ? (context.tr('direct_message') ?? "Direct Message") : "GuriUp Support",
                  color: const Color(0xFF25D366),
                  isLocked: false, 
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleWhatsApp(widget.property.contactPhone);
                  },
                ),
                const SizedBox(height: 16),

                // 3. CALL
                _buildModalContactTile(
                  theme: theme,
                  icon: Icons.phone_rounded,
                  label: context.tr('phone_call') ?? "Phone Call",
                  subLabel: _isAgentPro
                      ? widget.property.contactPhone ?? (context.tr('call_agent') ?? "Call Agent")
                      : "GuriUp Support",
                  color: Colors.green,
                  isLocked: false, 
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleCall(widget.property.contactPhone);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModalContactTile({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String subLabel,
    required Color color,
    required VoidCallback onTap,
    bool isLocked = false,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isLocked ? (isDark ? Colors.grey[900] : Colors.grey[100]) : (isDark ? theme.cardColor : Colors.white),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isLocked ? (isDark ? Colors.grey[800]! : Colors.grey[300]!) : (isDark ? Colors.white10 : Colors.black.withOpacity(0.04))),
          boxShadow: isDark || isLocked ? [] : [
            BoxShadow(
              color: color.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            )
          ]
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: isLocked ? Colors.grey[400] : color.withOpacity(0.15),
                  shape: BoxShape.circle),
              child:
                  Icon(icon, color: isLocked ? Colors.grey[700] : color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          fontSize: 16,
                          color: isLocked ? Colors.grey : theme.textTheme.bodyLarge?.color)),
                  Text(subLabel,
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: Colors.grey[500], fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            if (isLocked)
              Icon(Icons.lock_rounded, color: Colors.grey[400], size: 20)
            else
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.grey[100], shape: BoxShape.circle),
                child: Icon(Icons.arrow_forward_ios_rounded, color: isDark ? Colors.grey[400] : Colors.grey[600], size: 14),
              )
          ],
        ),
      ),
    );
  }

  void _showReportModal() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    String selectedReason = '';
    final detailsController = TextEditingController();
    bool isSubmitting = false;

    final reasons = [
      "Scam or fraudulent listing",
      "Property doesn't exist / fake listing",
      "Wrong or misleading information",
      "Incorrect price",
      "Property has already been sold/rented",
      "Duplicate listing",
      "Inappropriate or offensive content",
      "Someone is impersonating the owner/agent",
      "Other"
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.85,
                padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black.withOpacity(0.85) : Colors.white.withOpacity(0.95),
                  border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(color: isDark ? Colors.grey[700] : Colors.grey[300], borderRadius: BorderRadius.circular(10))
                      ),
                    ),
                    Text("What's the problem?", style: GoogleFonts.poppins(fontSize: 24, letterSpacing: -0.5, fontWeight: FontWeight.w900, color: theme.textTheme.bodyLarge?.color)),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        children: [
                          ...reasons.map((reason) {
                            final isSelected = selectedReason == reason;
                            return GestureDetector(
                              onTap: () => setModalState(() => selectedReason = reason),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: isSelected ? Colors.redAccent.withOpacity(0.1) : (isDark ? Colors.grey[900] : Colors.grey[100]),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: isSelected ? Colors.redAccent : Colors.transparent, width: 1.5)
                                ),
                                child: Row(
                                  children: [
                                    Icon(isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: isSelected ? Colors.redAccent : Colors.grey[500], size: 20),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(reason, style: GoogleFonts.poppins(fontSize: 14, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: theme.textTheme.bodyLarge?.color))),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                          const SizedBox(height: 16),
                          Text("Additional details", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: detailsController,
                            maxLines: 3,
                            style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Tell us more (optional)...',
                              hintStyle: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 14),
                              filled: true,
                              fillColor: isDark ? Colors.grey[900] : Colors.grey[100],
                              contentPadding: const EdgeInsets.all(16),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                            child: Text("Cancel", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.grey[500])),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: (selectedReason.isEmpty || isSubmitting) ? null : () async {
                              setModalState(() => isSubmitting = true);
                              final payload = {
                                'propertyId': widget.property.id,
                                'reporterId': FirebaseAuth.instance.currentUser?.uid ?? 'guest',
                                'reason': selectedReason,
                                'additionalDetails': detailsController.text.trim(),
                              };
                              
                              // ✅ FIX: Grab the messenger BEFORE we do any async work or pop the modal
                              final messenger = ScaffoldMessenger.of(context);
                              
                              final response = await HotelApiService().createReport(payload);
                              
                              if (mounted) {
                                Navigator.pop(ctx); // Close modal
                                
                                // Show message using the cached messenger
                                if (response.isSuccess) {
                                  messenger.showSnackBar(const SnackBar(content: Text('Report submitted successfully. Thank you.'), backgroundColor: Colors.green));
                                } else {
                                  messenger.showSnackBar(SnackBar(content: Text(response.message), backgroundColor: Colors.redAccent));
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              elevation: 4,
                              shadowColor: Colors.redAccent.withOpacity(0.4),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            ),
                            child: isSubmitting 
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                : Text("Submit Report", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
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
      ),
    );
  }

  // --- BUILD UI ---

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverAppBar(theme),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16.0, vertical: 16.0),
                sliver: SliverToBoxAdapter(
                  child: _buildContentContainer(theme),
                ),
              ),
              SliverToBoxAdapter(child: _buildRelatedProperties(theme)),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
          _buildBottomBar(theme),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(ThemeData theme) {
    final bool isFreeListing = !_isAgentPro;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return SliverAppBar(
      expandedHeight: 289.0, // Reduced height to make the image smaller
      pinned: true,
      stretch: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      leading: Padding(
        padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
        child: _buildModernGlassButton(
            Icons.arrow_back_ios_new_rounded, () => Navigator.of(context).pop()),
      ),
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            // IMAGES
            Hero(
              tag: '${widget.heroTagPrefix}_image_${widget.property.id}_${DateTime.now().millisecondsSinceEpoch}',
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.property.images.isNotEmpty ? widget.property.images.length : 1,
                itemBuilder: (context, index) {
                  final imageUrl = widget.property.images.isNotEmpty
                      ? widget.property.images[index]
                      : 'https://placehold.co/600x400/grey/white?text=No+Image';
                  return GestureDetector(
                    onTap: () => widget.property.images.isNotEmpty ? _openFullScreenGallery(index) : null,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            ),

            // Ultra-modern gradient fade at the bottom
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.scaffoldBackgroundColor,
                      Colors.transparent,
                      Colors.black.withOpacity(0.4),
                    ],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const [0.0, 0.3, 1.0],
                  ),
                ),
              ),
            ),

            // WATERMARK
            if (isFreeListing)
              Center(
                child: Transform.rotate(
                  angle: -3.14 / 4,
                  child: Text(
                    "GuriUp",
                    style: GoogleFonts.poppins(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: Colors.white.withOpacity(0.2),
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),

            // MODERN INDICATOR (Max 3 Dots + Counter)
            if (widget.property.images.length > 1)
              Positioned(
                bottom: 45,
                left: 0,
                right: 0,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmoothPageIndicator(
                              controller: _pageController,
                              count: widget.property.images.length > 3 ? 3 : widget.property.images.length,
                              onDotClicked: (index) {
                                _pageController.animateToPage(
                                  index,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                              effect: ExpandingDotsEffect(
                                dotColor: Colors.white.withOpacity(0.5),
                                activeDotColor: Colors.white,
                                dotHeight: 6,
                                dotWidth: 6,
                                expansionFactor: 3,
                              ),
                            ),
                            if (widget.property.images.length > 3) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  "+${widget.property.images.length - 3}",
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 0.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildIconForGlassBar(Icons.map_rounded, _openFullScreenMap),
                    Container(width: 1, height: 20, color: Colors.white.withOpacity(0.3)),
                    _buildIconForGlassBar(Icons.ios_share_rounded, _shareProperty),
                    Container(width: 1, height: 20, color: Colors.white.withOpacity(0.3)),
                    Consumer<FavoriteProvider>(builder: (context, favProvider, child) {
                      final isFav = favProvider.isFavorited(widget.property.id);
                      return _buildIconForGlassBar(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        () => favProvider.toggleFavorite(widget.property.id),
                        color: isFav ? Colors.redAccent : Colors.white,
                      );
                    }),
                    Container(width: 1, height: 20, color: Colors.white.withOpacity(0.3)),
                    _buildIconForGlassBar(Icons.report_problem_outlined, _showReportModal, color: Colors.amber),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModernGlassButton(IconData icon, VoidCallback onPressed) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.3), width: 0.5),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildIconForGlassBar(IconData icon, VoidCallback onPressed, {Color color = Colors.white}) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildContentContainer(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return Transform.translate(
      offset: const Offset(0, -30), // Pulls the container up to overlap the image
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32.0)),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, -5),
              )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Minimalist Drag Handle
            Center(
              child: Container(
                width: 48,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            
            // TITLE & VERIFICATION
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    widget.property.title,
                    style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: textColor,
                        height: 1.1),
                  ),
                ),
                const SizedBox(width: 12),
                if (_isAgentPro)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: brandBlue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_rounded, color: brandBlue, size: 22),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
                    ),
                    child: Text(
                      "Unverified",
                      style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w700),
                    ),
                  )
              ],
            ),
            const SizedBox(height: 12),
            
            // LOCATION
            Row(
              children: [
                const Icon(Icons.location_on_rounded, color: brandBlue, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "${widget.property.area}, ${widget.property.city}",
                    style: GoogleFonts.poppins(
                        color: Colors.grey[600], 
                        fontSize: 15,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // LISTING STATUS & TYPE BADGES
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: brandBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.property.type.toLowerCase().contains('rent') ? 'For Rent' : 'For Sale',
                    style: GoogleFonts.poppins(color: brandBlue, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (widget.property.status.toLowerCase() == 'available' || widget.property.status.toLowerCase() == 'published') 
                        ? Colors.green.withOpacity(0.1) 
                        : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    (widget.property.status.toLowerCase() == 'published' || widget.property.status.toLowerCase() == 'active') 
                        ? 'Available' 
                        : widget.property.status.toUpperCase().replaceAll('_', ' '),
                    style: GoogleFonts.poppins(
                      color: (widget.property.status.toLowerCase() == 'available' || widget.property.status.toLowerCase() == 'published') 
                          ? Colors.green[700] 
                          : Colors.orange[700], 
                      fontSize: 12, 
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // PRICE
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  widget.property.displayPrice,
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w900,
                    color: brandBlue,
                  ),
                ),
                if (widget.property.hasValidDiscount) ...[
                  const SizedBox(width: 12),
                  Text(
                    widget.property.originalPriceDisplay,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 28),
            
            // Ultra-Modern Unified Action Strip
            Container(
              decoration: BoxDecoration(
                color: isDark ? theme.cardColor : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    )
                ],
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withOpacity(0.03),
                ),
              ),
              child: Row(
                children: [
                  _buildUnifiedActionButton(
                      Icons.chat_bubble_rounded, context.tr('chat') ?? "Chat", brandBlue, _startChatWithAgent, isDark, true),
                  Container(width: 1, height: 30, color: isDark ? Colors.grey[800] : Colors.grey[200]),
                  _buildUnifiedActionButton(
                      Icons.phone_rounded, context.tr('call') ?? "Call", Colors.green, () => _handleCall(widget.property.contactPhone), isDark, false),
                  Container(width: 1, height: 30, color: isDark ? Colors.grey[800] : Colors.grey[200]),
                  _buildUnifiedActionButton(
                      Icons.chat_rounded, context.tr('whatsapp') ?? "WhatsApp", const Color(0xFF25D366), () => _handleWhatsApp(widget.property.contactPhone), isDark, false),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Seamless Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _buildTabButton(theme, "About", 0),
                  const SizedBox(width: 12),
                  _buildTabButton(theme, "Gallery", 1),
                  const SizedBox(width: 12),
                  _buildTabButton(theme, "Videos", 2), 
                ],
              ),
            ),
            const SizedBox(height: 32),
            
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutQuart,
              switchOutCurve: Curves.easeInQuart,
              child: _buildTabContent(theme),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ TAB ROUTER HELPER
  Widget _buildTabContent(ThemeData theme) {
    if (_selectedTabIndex == 0) return _buildAboutContent(theme);
    if (_selectedTabIndex == 1) return _buildGalleryContent();
    return _buildVideoTab(theme);
  }

  Widget _buildUnifiedActionButton(
      IconData icon, String label, Color accentColor, VoidCallback onTap, bool isDark, bool isFirst) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.horizontal(
          left: isFirst ? const Radius.circular(20) : Radius.zero,
          right: !isFirst && label.contains("WhatsApp") ? const Radius.circular(20) : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: accentColor, size: 22), // Unlocked by default in properties now
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton(ThemeData theme, String text, int index) {
    bool isSelected = _selectedTabIndex == index;
    bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutQuart,
        padding: EdgeInsets.symmetric(
            horizontal: isSelected ? 24 : 18, 
            vertical: 12
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? brandBlue
              : (isDark ? Colors.white.withOpacity(0.06) : Colors.grey[100]),
          borderRadius: BorderRadius.circular(30), // Maximum pill shape
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: brandBlue.withOpacity(0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  )
                ]
              : [],
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutQuart,
          style: GoogleFonts.poppins(
            color: isSelected 
                ? Colors.white 
                : (isDark ? Colors.grey[400] : Colors.grey[600]),
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 14,
            letterSpacing: isSelected ? 0.3 : 0.0,
          ),
          child: Text(text),
        ),
      ),
    );
  }

  Widget _buildAboutContent(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    
    // Custom modern divider (soft and elegant)
    final Widget customDivider = Padding(
      padding: const EdgeInsets.symmetric(vertical: 32.0),
      child: Container(
        height: 1,
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
      ),
    );

    return Padding(
      key: const ValueKey('about_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Property Highlights",
              style: GoogleFonts.poppins(
                  fontSize: 20, 
                  fontWeight: FontWeight.w800, 
                  letterSpacing: -0.3, 
                  color: textColor)),
          const SizedBox(height: 16),
          _buildUnifiedFeaturesGrid(theme),

          customDivider,

          Text("Description",
              style: GoogleFonts.poppins(
                  fontSize: 20, 
                  fontWeight: FontWeight.w800, 
                  letterSpacing: -0.3, 
                  color: textColor)),
          const SizedBox(height: 16),
          Text(widget.property.description,
              style: GoogleFonts.poppins(
                  fontSize: 15, 
                  height: 1.7, 
                  color: isDark ? Colors.grey[400] : Colors.grey[600])),
                  
          customDivider,

          Text("Location",
              style: GoogleFonts.poppins(
                  fontSize: 20, 
                  fontWeight: FontWeight.w800, 
                  letterSpacing: -0.3, 
                  color: textColor)),
          const SizedBox(height: 16),
          _buildLocationMap(theme),
          
          customDivider,

          _buildAgentInfo(theme),
        ],
      ),
    );
  }

  Widget _buildLocationMap(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    if (widget.property.coordinates == null) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
            color: isDark ? Colors.grey[800] : Colors.grey[100], 
            borderRadius: BorderRadius.circular(24)),
        child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off_rounded, color: Colors.grey[400], size: 40),
                const SizedBox(height: 12),
                Text("Location Data Unavailable",
                    style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600)),
              ],
            )),
      );
    }

    // Interactive Widget
    Widget mapWidget = GoogleMap(
      initialCameraPosition:
          CameraPosition(target: widget.property.coordinates!, zoom: 15),
      onMapCreated: (controller) async {
        if (!_mapController.isCompleted) _mapController.complete(controller);
        if (Theme.of(context).brightness == Brightness.dark &&
            _darkMapStyle != null) {
          await controller.setMapStyle(_darkMapStyle!);
        }
      },
      circles: {
        Circle(
          circleId: CircleId(widget.property.id),
          center: widget.property.coordinates!,
          radius: 150,
          strokeWidth: 3,
          strokeColor: brandBlue,
          fillColor: brandBlue.withOpacity(0.2),
        )
      },
      markers: {
        Marker(
            markerId: MarkerId(widget.property.id),
            position: widget.property.coordinates!)
      },
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
    );

    // If NOT PRO -> Blur and Lock
    if (!_isAgentPro) {
      return Stack(
        children: [
          // 1. Map (Non-interactive)
          SizedBox(
            height: 220,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AbsorbPointer(child: mapWidget),
            ),
          ),
          // 2. Premium Frosted Blur & Overlay Card
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8), 
                child: Container(
                  color: isDark ? Colors.black.withOpacity(0.4) : Colors.white.withOpacity(0.4),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black.withOpacity(0.8) : Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))
                        ]
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: brandBlue.withOpacity(0.1), shape: BoxShape.circle),
                            child: const Icon(Icons.lock_rounded, color: brandBlue, size: 24),
                          ),
                          const SizedBox(height: 12),
                          Text("Exact Location Hidden",
                              style: GoogleFonts.poppins(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text("Contact agent for details",
                              style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 3. Click handler
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () =>
                    _showRestrictedAccessDialog(featureName: "Detailed Map"),
              ),
            ),
          )
        ],
      );
    }

    // Pro View
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))
        ]
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: GestureDetector(
          onTap: _openFullScreenMap,
          child: AbsorbPointer(child: mapWidget),
        ),
      ),
    );
  }

  Widget _buildUnifiedFeaturesGrid(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    final List<Map<String, dynamic>> allItems = [];

    // Safely extract core properties avoiding 0 or nulls
    void addIfValid(IconData icon, dynamic value, String suffix) {
      if (value != null && value.toString().isNotEmpty && value.toString() != '0' && value.toString() != 'null') {
        allItems.add({'icon': icon, 'label': '${value.toString()} $suffix'.trim()});
      }
    }

    final p = widget.property;
    
    // Core features
    addIfValid(Icons.home_work_rounded, p.type, '');
    
    // Safe dynamic mapping bypassing strict compile-time checks for optional model fields
    try { addIfValid(Icons.bed_rounded, (p as dynamic).bedrooms, 'Bedrooms'); } catch (_) {}
    try { addIfValid(Icons.bathtub_rounded, (p as dynamic).bathrooms, 'Bathrooms'); } catch (_) {}
    try { addIfValid(Icons.square_foot_rounded, (p as dynamic).landSize ?? (p as dynamic).area, 'sqft'); } catch (_) {}
    
    // Dynamic Boolean feature checks
    try { if ((p as dynamic).electricity == true || (p as dynamic).hasElectricity == true) addIfValid(Icons.bolt_rounded, 'Yes', 'Electricity'); } catch (_) {}
    try { if ((p as dynamic).water == true || (p as dynamic).waterAvailable == true) addIfValid(Icons.water_drop_rounded, 'Yes', 'Water'); } catch (_) {}
    try { if ((p as dynamic).roadAccess == true || (p as dynamic).hasRoadAccess == true) addIfValid(Icons.add_road_rounded, 'Yes', 'Road Access'); } catch (_) {}
    
    try { addIfValid(Icons.description_rounded, (p as dynamic).ownership ?? (p as dynamic).titleDeed, ''); } catch (_) {}
    try { addIfValid(Icons.construction_rounded, (p as dynamic).constructionStatus, ''); } catch (_) {}

    // Explicit standard boolean fallbacks from the object
    try { if (p.hasParking) allItems.add({'icon': Icons.directions_car_rounded, 'label': 'Parking'}); } catch (_) {}
    try { if (p.waterAvailable) allItems.add({'icon': Icons.water_drop_rounded, 'label': 'Water'}); } catch (_) {}

    // Merge any remaining standard features from featuresForUI, preventing duplicates
    for (var f in p.featuresForUI) {
      if (!allItems.any((item) => item['label'].toString().toLowerCase() == f['label'].toString().toLowerCase())) {
        allItems.add({'icon': f['icon'], 'label': f['label']});
      }
    }

    if (allItems.isEmpty) return const SizedBox.shrink();

    final int displayCount = allItems.length > 5 ? 5 : allItems.length;
    final bool hasMore = allItems.length > 5;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        ...allItems.take(displayCount).map((f) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[800] : brandBlue.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.transparent)
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(f['icon'], color: brandBlue, size: 18),
              const SizedBox(width: 8),
              Text(f['label'], style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87)),
            ],
          ),
        )),
        if (hasMore)
          GestureDetector(
            onTap: () => _showAllFeaturesBottomSheet(theme, allItems),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white : Colors.black,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: (isDark ? Colors.white : Colors.black).withOpacity(0.15), blurRadius: 10, offset: const Offset(0, 4))]
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("+${allItems.length - 5} More", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.black : Colors.white)),
                ],
              ),
            ),
          )
      ],
    );
  }

  void _showAllFeaturesBottomSheet(ThemeData theme, List<Map<String, dynamic>> allItems) {
    final bool isDark = theme.brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.7,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.85) : Colors.white.withOpacity(0.95),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 48, height: 5, margin: const EdgeInsets.only(bottom: 24), decoration: BoxDecoration(color: Colors.grey[500], borderRadius: BorderRadius.circular(10)))),
                Text("All Property Features", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: isDark ? Colors.white : Colors.black)),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    itemCount: allItems.length,
                    separatorBuilder: (_, __) => Divider(color: isDark ? Colors.white24 : Colors.grey[300], height: 24),
                    itemBuilder: (ctx, i) {
                      return Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12), 
                            decoration: BoxDecoration(color: const Color(0xFF0B65E3).withOpacity(0.1), shape: BoxShape.circle), 
                            child: Icon(allItems[i]['icon'], color: const Color(0xFF0B65E3), size: 24)
                          ),
                          const SizedBox(width: 16),
                          Expanded(child: Text(allItems[i]['label'], style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black))),
                        ],
                      );
                    }
                  ),
                )
              ],
            ),
          ),
        ),
      )
    );
  }

  Widget _buildGalleryContent() {
    final bool isFreeListing = !_isAgentPro;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GridView.builder(
      key: const ValueKey('gallery_tab'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: widget.property.images.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () => _openFullScreenGallery(index),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                if (!isDark)
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  )
              ]
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: widget.property.images[index], 
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: isDark ? Colors.grey[800] : Colors.grey[200]),
                  ),
                  if (isFreeListing)
                    Container(
                      color: Colors.black.withOpacity(0.2), // Slight darkening to make watermark pop
                      child: Center(
                        child: Transform.rotate(
                          angle: -3.14 / 4,
                          child: Text(
                            "GuriUp",
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: Colors.white.withOpacity(0.4),
                              letterSpacing: 3,
                            ),
                          ),
                        ),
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

  // ✅ NEW: VIDEO TAB UI
  Widget _buildVideoTab(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    if (widget.property.videoUrl == null || widget.property.videoUrl!.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.grey[100], 
              borderRadius: BorderRadius.circular(24)),
          child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[700] : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.videocam_off_rounded, color: Colors.grey[400], size: 32),
                  ),
                  const SizedBox(height: 16),
                  Text(context.tr('no_video') ?? "No video tour available",
                      style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w600, fontSize: 14)),
                ],
              )),
        ),
      );
    }

    return Padding(
      key: const ValueKey('video_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('video_tour') ?? "Property Video Tour",
              style: GoogleFonts.poppins(
                  fontSize: 20, 
                  fontWeight: FontWeight.w800, 
                  letterSpacing: -0.3, 
                  color: textColor)),
          const SizedBox(height: 20),
          _PropertyVideoPlayer(videoUrl: widget.property.videoUrl!),
        ],
      ),
    );
  }

  Widget _buildAgentInfo(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Listed By",
            style: GoogleFonts.poppins(
                fontSize: 20, 
                fontWeight: FontWeight.w800, 
                letterSpacing: -0.3,
                color: textColor)),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: () {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        AgentProfileScreen(agentId: widget.property.agentId)));
          },
          child: FutureBuilder<Map<String, dynamic>?>(
            future: ApiService.getAgent(widget.property.agentId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator(color: brandBlue));

              final agentData = snapshot.data ?? {};
              final photoUrl = agentData['profileImageUrl'] ?? agentData['photoUrl'];
              final name = agentData['businessName'] ??
                  agentData['agencyName'] ??
                  agentData['name'] ??
                  widget.property.agentName;
              final initials = name.isNotEmpty ? name[0].toUpperCase() : 'A';
              final isVerified = _isAgentPro;

              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: isDark ? theme.cardColor : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
                    boxShadow: isDark ? [] : [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 24,
                          offset: const Offset(0, 8))
                    ]),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: brandBlue.withOpacity(0.1),
                        shape: BoxShape.circle,
                        image: (photoUrl != null && photoUrl.toString().isNotEmpty)
                            ? DecorationImage(image: NetworkImage(photoUrl), fit: BoxFit.cover)
                            : null,
                      ),
                      child: (photoUrl == null || photoUrl.toString().isEmpty)
                          ? Center(
                              child: Text(initials,
                                  style: GoogleFonts.poppins(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: brandBlue)),
                            )
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      letterSpacing: -0.3,
                                      color: textColor),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (isVerified)
                                const Icon(Icons.verified_rounded, color: brandBlue, size: 18)
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                              isVerified ? 'Verified Partner' : 'Independent Agent',
                              style: GoogleFonts.poppins(
                                  color: isVerified ? brandBlue : Colors.grey[500],
                                  fontWeight: isVerified ? FontWeight.w600 : FontWeight.w500,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[800] : Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    )
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- RELATED PROPERTIES ---

  Widget _buildRelatedProperties(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final futureProperties = ApiService.getProperties(
      agentId: _isAgentPro ? widget.property.agentId : null,
      city: !_isAgentPro ? widget.property.city : null,
      limit: 7, 
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
              _isAgentPro ? "More from this Agent" : "Premium Listings Nearby",
              style: GoogleFonts.poppins(
                fontSize: 20, 
                fontWeight: FontWeight.w800, 
                letterSpacing: -0.3,
                color: textColor)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 240, // Taller to accommodate the edge-to-edge layout
          child: FutureBuilder<List<Property>>(
            future: futureProperties,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Color(0xFF0B65E3)));
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Center(child: Text('No listings found.', style: GoogleFonts.poppins(color: Colors.grey)));
              }

              Iterable<Property> filteredProperties = snapshot.data!
                  .where((p) => p.id != widget.property.id);

              if (!_isAgentPro) {
                filteredProperties = filteredProperties.where((p) => p.isPremium || p.isPro);
              }

              final relatedProperties = filteredProperties.take(6).toList();

              if (relatedProperties.isEmpty)
                return Center(child: Text('No premium listings nearby.', style: GoogleFonts.poppins(color: Colors.grey)));

              return ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(left: 24),
                itemCount: relatedProperties.length,
                itemBuilder: (context, index) =>
                    _buildRelatedPropertyCard(theme, relatedProperties[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRelatedPropertyCard(ThemeData theme, Property property) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (context) => PropertyDetailScreen(
          property: property,
          heroTagPrefix: 'related',
        ),
      )),
      child: Container(
        width: 200, 
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            if (theme.brightness != Brightness.dark)
              BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 15,
                  offset: const Offset(0, 6))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'related_image_${property.id}_${DateTime.now().millisecondsSinceEpoch}',
                child: CachedNetworkImage(
                  imageUrl: property.images.isNotEmpty ? property.images.first : '',
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(color: Colors.grey[300]),
                ),
              ),
              // Dark gradient overlay to ensure text readability
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.1),
                        Colors.black.withOpacity(0.7)
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.4, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
              // Frosted Glass Footer Container
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.2), width: 0.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(property.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: Colors.white)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, size: 12, color: Colors.white70),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(property.city,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                        fontSize: 11, 
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white70)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(property.displayPrice,
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w900, 
                                  fontSize: 14,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final bool isRented = widget.property.status == 'rented_out';
    final bool isAvailable = ['published', 'active', 'available'].contains(widget.property.status.toLowerCase());
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPadding > 0 ? bottomPadding : 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36), // Extreme rounded pill shape
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.black.withOpacity(0.65) : Colors.white.withOpacity(0.75),
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: isRented
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(24)),
                      child: Text(
                        context.tr('currently_rented') ?? "Currently Rented",
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.redAccent),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: isAvailable ? _showContactOptionsModal : null,
                            icon: Icon(Icons.chat_bubble_rounded, size: 20, color: isAvailable ? brandBlue : Colors.grey),
                            label: Text(
                              context.tr('chat') ?? 'Chat',
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isAvailable ? brandBlue : Colors.grey,
                              side: BorderSide(color: isAvailable ? brandBlue.withOpacity(0.5) : Colors.grey.withOpacity(0.3), width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              backgroundColor: isAvailable ? brandBlue.withOpacity(0.05) : Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            onPressed: isAvailable ? () => _showBookingBottomSheet(context) : null,
                            icon: const Icon(Icons.event_available_rounded, size: 20),
                            label: Text(
                              isAvailable ? (context.tr('request_tour') ?? 'Request Tour') : "Unavailable",
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isAvailable ? brandBlue : Colors.grey[400],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              elevation: isAvailable ? 6 : 0,
                              shadowColor: brandBlue.withOpacity(0.4),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  void _showBookingBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (modalContext) {
          return DraggableScrollableSheet(
              initialChildSize: 0.85,
              maxChildSize: 0.85,
              minChildSize: 0.5,
              builder: (_, controller) {
                return Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: _BookingFormSheet(
                    property: widget.property,
                    scrollController: controller,
                    scaffoldContext: context,
                    isAgentPro: _isAgentPro, // ✅ FIXED: Pass pro status
                  ),
                );
              });
        });
  }
}

// --- BOOKING FORM (FIXED FOR DB SAVING & POPUP) ---
class _BookingFormSheet extends StatefulWidget {
  final Property property;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;
  final bool isAgentPro; // ✅ NEW FIELD

  const _BookingFormSheet(
      {required this.property,
      required this.scrollController,
      required this.scaffoldContext,
      required this.isAgentPro});

  @override
  State<_BookingFormSheet> createState() => _BookingFormSheetState();
}

class _BookingFormSheetState extends State<_BookingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  bool _isBooking = false;

  // --- DEBUG HELPER ---
  void _showDebugAlert(String title, String message) {
    if (!mounted) return;
    showDialog(
      context: widget.scaffoldContext,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(child: Text(message, style: const TextStyle(fontSize: 12))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CLOSE"))
        ],
      ),
    );
  }

  // --- UPDATED SUBMIT LOGIC: SAVE TO DB + DEBUG CATCHER ---
  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) {
      _showDebugAlert("DEBUG: VALIDATION", "Form validation failed. Please fill all required fields.");
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showDebugAlert("DEBUG: AUTH ERROR", "You are not logged in. Firebase Auth returned null.");
      return;
    }

    setState(() => _isBooking = true);

    // Generate a unique ID to satisfy database constraints
    final String generatedId = DateTime.now().millisecondsSinceEpoch.toRadixString(36);

    // 1. SAVE TO DATABASE (FOR BOTH PRO AND FREE)
    final requestData = {
      '_id': generatedId, 
      'idempotencyKey': generatedId, // Pass for secure backend retry handling
      // Removed 'hotelId' so the API strictly routes this to the tour_requests table
      'agentId': widget.property.agentId,
      'propertyName': widget.property.title,
      'propertyId': widget.property.id,
      'userName': _nameController.text.trim(),
      'userPhone': _phoneController.text.trim(),
      'userId': currentUser.uid,
      'date': _dateController.text,
      'time': _timeController.text,
      'timestamp': DateTime.now().toIso8601String(),
      'status': 'pending',
    };

    try {
      // ✅ API FIX: Send booking securely to Supabase via Next.js
      await ApiService.createTourRequest(requestData);
      
      if (mounted) Navigator.of(context).pop(); // Close the sheet

      // 2. ROUTE WHATSAPP DYNAMICALLY (PRO -> Agent, FREE -> GuriUp)
      String targetPhone = "252653227084"; // Default GuriUp Fallback for Free Agents

      if (widget.isAgentPro) {
        if (widget.property.contactPhone != null &&
            widget.property.contactPhone!.isNotEmpty) {
          targetPhone = widget.property.contactPhone!;
        } else {
          // Fallback to agent profile if property didn't explicitly list a number
          try {
            final data = await ApiService.getAgent(widget.property.agentId);
            if (data != null) {
              final agentPhone = data['phone'] ?? data['whatsappNumber'];
              if (agentPhone != null && agentPhone.toString().isNotEmpty) {
                targetPhone = agentPhone.toString();
              }
            }
          } catch (e) {
            debugPrint("Could not fetch agent phone: $e");
          }
        }
      }

      final message =
          "Salaam, waxan rabaa inan dalbado booqasho guri, '${widget.property.title}'.\n"
          "Taariikhda: ${_dateController.text}\n"
          "Saacada: ${_timeController.text}\n"
          "Magacaygu waa: ${_nameController.text}";

      final cleanPhone = targetPhone.replaceAll(RegExp(r'\D'), '');
      final Uri whatsappUri = Uri.parse(
          "https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}");

      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback popup only if WhatsApp is not installed on the user's phone
        _showSuccessPopup();
      }
    } catch (e) {
      _showDebugAlert("DEBUG: EXCEPTION CAUGHT", e.toString());
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }

  // MODERN SUCCESS POPUP FOR FREE AGENT TOURS
  void _showSuccessPopup() {
    final bool isDark = Theme.of(widget.scaffoldContext).brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    showDialog(
      context: widget.scaffoldContext,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 56),
              ),
              const SizedBox(height: 28),
              Text("Tour Requested!",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w900, 
                      fontSize: 24, 
                      letterSpacing: -0.5, 
                      color: isDark ? Colors.white : Colors.black)),
              const SizedBox(height: 12),
              Text(
                  "The agent has been notified and will contact you shortly regarding your visit.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 14, height: 1.6, color: isDark ? Colors.grey[400] : Colors.grey[600])),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shadowColor: brandBlue.withOpacity(0.4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(vertical: 20)),
                  child: Text("Awesome",
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue
    final keyboardSpace = MediaQuery.of(context).viewInsets.bottom;

    final inputDecoration = InputDecoration(
      filled: true,
      fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: brandBlue, width: 2.0)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      prefixIconColor: brandBlue,
      labelStyle: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w500),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardSpace),
      child: Column(
        children: [
          Center(
            child: Container(
              width: 48,
              height: 5,
              margin: const EdgeInsets.only(top: 12, bottom: 24),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[700] : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              physics: const BouncingScrollPhysics(),
              children: [
                Text("Schedule a Tour", 
                    style: GoogleFonts.poppins(
                        fontSize: 26,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w900,
                        color: textColor)),
                const SizedBox(height: 28),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                          controller: _nameController,
                          style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
                          decoration: inputDecoration.copyWith(
                              labelText: context.tr('your_name') ?? 'Your Name',
                              prefixIcon: const Icon(Icons.person_rounded)),
                          validator: (v) => v!.isEmpty ? context.tr('required') ?? 'Required' : null),
                      const SizedBox(height: 16),
                      TextFormField(
                          controller: _phoneController,
                          style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
                          decoration: inputDecoration.copyWith(
                              labelText: context.tr('phone_number') ?? 'Phone Number',
                              prefixIcon: const Icon(Icons.phone_rounded)),
                          keyboardType: TextInputType.phone,
                          validator: (v) => v!.isEmpty ? context.tr('required') ?? 'Required' : null),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _dateController,
                        style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
                        decoration: inputDecoration.copyWith(
                            labelText: 'Preferred Date',
                            prefixIcon: const Icon(Icons.calendar_today_rounded)),
                        readOnly: true,
                        onTap: () async {
                          DateTime? date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 90)));
                          if (date != null) _dateController.text = DateFormat('yyyy-MM-dd').format(date);
                        },
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _timeController,
                        style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
                        decoration: inputDecoration.copyWith(
                            labelText: 'Preferred Time',
                            prefixIcon: const Icon(Icons.access_time_rounded)),
                        readOnly: true,
                        onTap: () async {
                          TimeOfDay? time = await showTimePicker(
                              context: context, initialTime: TimeOfDay.now());
                          if (time != null) _timeController.text = time.format(context);
                        },
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isBooking ? null : _submitBooking,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: brandBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            elevation: 6,
                            shadowColor: brandBlue.withOpacity(0.4),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24)),
                          ),
                          child: _isBooking
                              ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                              : Text(widget.isAgentPro
                                  ? 'Confirm via WhatsApp'
                                  : 'Request Tour Now',
                                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- FULL SCREEN MAP ---
class FullScreenMapScreen extends StatefulWidget {
  final Property property;
  const FullScreenMapScreen({super.key, required this.property});

  @override
  State<FullScreenMapScreen> createState() => _FullScreenMapScreenState();
}

class _FullScreenMapScreenState extends State<FullScreenMapScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  String? _darkMapStyle;
  MapType _currentMapType = MapType.normal;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
  }

  Future<void> _loadMapStyle() async {
    try {
      _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
    } catch (_) {}
  }

  Future<void> _setMapStyle() async {
    final controller = await _controller.future;
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark && _darkMapStyle != null) {
      controller.setMapStyle(_darkMapStyle);
    } else {
      controller.setMapStyle(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    return Scaffold(
      body: Stack(
        children: [
          // Edge-to-Edge Map
          GoogleMap(
            mapType: _currentMapType,
            initialCameraPosition:
                CameraPosition(target: widget.property.coordinates!, zoom: 16),
            onMapCreated: (controller) {
              _controller.complete(controller);
              _setMapStyle();
            },
            markers: {
              Marker(
                  markerId: MarkerId(widget.property.id),
                  position: widget.property.coordinates!)
            },
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
          ),
          
          // Floating Top Bar (Back Button & Title)
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black.withOpacity(0.5) : Colors.white.withOpacity(0.8),
                          shape: BoxShape.circle,
                          border: Border.all(color: isDark ? Colors.white24 : Colors.black12, width: 1),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)]
                        ),
                        child: Icon(Icons.arrow_back_ios_new_rounded, color: isDark ? Colors.white : Colors.black, size: 20),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black.withOpacity(0.5) : Colors.white.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: isDark ? Colors.white24 : Colors.black12, width: 1),
                        ),
                        child: Text(
                          widget.property.title,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Floating Action Button for Map Layer
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 24,
            right: 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: GestureDetector(
                  onTap: () => setState(() => _currentMapType = _currentMapType == MapType.normal ? MapType.satellite : MapType.normal),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: brandBlue.withOpacity(0.9),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: brandBlue.withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 5))]
                    ),
                    child: const Icon(Icons.layers_rounded, color: Colors.white, size: 24),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- FULL SCREEN IMAGE VIEWER ---
class FullScreenImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String heroTagPrefix;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    required this.heroTagPrefix,
  });

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  late int currentIndex;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            const Center(child: Text("No images available", style: TextStyle(color: Colors.white))),
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              left: 16,
              child: _buildGlassCloseButton(),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Interactive Photo Viewer
          PhotoViewGallery.builder(
            itemCount: widget.imageUrls.length,
            pageController: _pageController,
            onPageChanged: (index) {
              setState(() => currentIndex = index);
            },
            builder: (context, index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: ResizeImage(
                  CachedNetworkImageProvider(widget.imageUrls[index]),
                  width: 800,
                ),
                initialScale: PhotoViewComputedScale.contained * 0.85, // Makes image 15% smaller than the whole screen
                minScale: PhotoViewComputedScale.contained * 0.85,
                maxScale: PhotoViewComputedScale.covered * 2.5,
                heroAttributes: PhotoViewHeroAttributes(tag: "${widget.heroTagPrefix}_gallery_image_$index"),
              );
            },
            scrollPhysics: const BouncingScrollPhysics(),
            backgroundDecoration: const BoxDecoration(color: Colors.black),
          ),

          // Floating Controls Overlay
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildGlassCloseButton(),
                // Glass Counter Pill
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24, width: 1),
                      ),
                      child: Text(
                        "${currentIndex + 1} / ${widget.imageUrls.length}",
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 1,
                        ),
                      ),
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

  Widget _buildGlassCloseButton() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24, width: 1),
            ),
            child: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }
}

// --- CUSTOM INLINE VIDEO PLAYER ---
class _PropertyVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const _PropertyVideoPlayer({required this.videoUrl});

  @override
  State<_PropertyVideoPlayer> createState() => _PropertyVideoPlayerState();
}

class _PropertyVideoPlayerState extends State<_PropertyVideoPlayer> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    if (!_isInitialized) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[800] : Colors.grey[100],
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Center(child: CircularProgressIndicator(color: brandBlue)),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 10))
        ]
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AspectRatio(
          aspectRatio: _controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(_controller),
              Positioned.fill(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _controller.value.isPlaying
                          ? _controller.pause()
                          : _controller.play();
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    color: _controller.value.isPlaying ? Colors.transparent : Colors.black.withOpacity(0.3),
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _controller.value.isPlaying ? 0.0 : 1.0,
                        duration: const Duration(milliseconds: 300),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(40),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.5)
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

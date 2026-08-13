import 'dart:async';
import 'dart:ui'; // For ImageFilter
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, SystemUiOverlayStyle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/core/language_provider.dart';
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
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.property.id,
          'listingType': 'property',
          'type': 'view_property',
          'agentId': widget.property.agentId,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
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
    final propertyUrl = "https://guriup.com/properties/${widget.property.id}";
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
      var doc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(widget.property.agentId)
          .get();
      if (!doc.exists) {
        doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.property.agentId)
            .get();
      }
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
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
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.property.id,
          'listingType': 'property',
          'type': 'click_$type',
          'agentId': widget.property.agentId,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  // --- DIALOGS ---

  void _showRestrictedAccessDialog({required String featureName}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.gpp_bad_outlined, color: Colors.amber, size: 28),
            const SizedBox(width: 10),
            Text(context.tr('unverified_agent') ?? "Unverified Agent",
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          context
                  .tr('unverified_agent_warning')
                  ?.replaceAll('{feature}', featureName) ??
              "For your safety, direct contact ($featureName) is disabled because this agent is not yet verified.\n\nPlease use the secure In-App Chat for all communications.",
          style: GoogleFonts.poppins(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Understood",
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _startChatWithAgent();
            },
            child: Text("Start Chat",
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor)),
          ),
        ],
      ),
    );
  }

  void _showContactOptionsModal() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor, // Dynamically picks up dark/light mode
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Text(context.tr('contact_agent') ?? "Contact Agent",
                style: GoogleFonts.poppins(
                    fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 24),

            // 1. CHAT (Always Available)
            _buildModalContactTile(
              theme: theme,
              icon: Icons.chat_bubble_rounded,
              label: context.tr('in_app_chat') ?? "In-App Chat",
              subLabel: context.tr('secure_recommended') ?? "Secure & Recommended",
              color: theme.primaryColor,
              onTap: () {
                Navigator.pop(ctx);
                _startChatWithAgent();
              },
            ),
            const SizedBox(height: 12),

            // 2. WHATSAPP (Friendly Fallback)
            _buildModalContactTile(
              theme: theme,
              icon: Icons.message_rounded,
              label: context.tr('whatsapp') ?? "WhatsApp",
              subLabel: _isAgentPro ? (context.tr('direct_message') ?? "Direct Message") : "GuriUp Support",
              color: const Color(0xFF25D366),
              isLocked: false, 
              onTap: () {
                Navigator.pop(ctx);
                _handleWhatsApp(widget.property.contactPhone);
              },
            ),
            const SizedBox(height: 12),

            // 3. CALL (Friendly Fallback)
            _buildModalContactTile(
              theme: theme,
              icon: Icons.call_rounded,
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
    
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        decoration: BoxDecoration(
          color: isLocked ? (isDark ? Colors.grey[900] : Colors.grey[100]) : color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isLocked ? (isDark ? Colors.grey[800]! : Colors.grey[300]!) : color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: isLocked ? Colors.grey[400] : color.withOpacity(0.2),
                  shape: BoxShape.circle),
              child:
                  Icon(icon, color: isLocked ? Colors.grey[700] : color, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isLocked ? Colors.grey : theme.textTheme.bodyLarge?.color)),
                  Text(subLabel,
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            if (isLocked)
              Icon(Icons.lock_outline_rounded, color: Colors.grey[600], size: 20)
            else
              Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16)
          ],
        ),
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

    return SliverAppBar(
      expandedHeight: 320.0,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.black,
      elevation: 0,
      // ✅ ADDED: Forces the phone's status bar (battery/wifi) to stay white and resets safely on back press
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // White icons (Android)
        statusBarBrightness: Brightness.dark, // White text (iOS)
      ),
      leading: Padding(
        padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
        child: _buildAppBarCircleButton(
            theme, Icons.arrow_back, () => Navigator.of(context).pop()),
      ),
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            // IMAGES
            Hero(
              // ✅ FIX: Added timestamp to guarantee a completely unique Hero tag per screen instance
              tag: '${widget.heroTagPrefix}_image_${widget.property.id}_${DateTime.now().millisecondsSinceEpoch}',
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.property.images.isNotEmpty
                    ? widget.property.images.length
                    : 1,
                itemBuilder: (context, index) {
                  final imageUrl = widget.property.images.isNotEmpty
                      ? widget.property.images[index]
                      : 'https://placehold.co/600x400/grey/white?text=No+Image';
                  return GestureDetector(
                    onTap: () => widget.property.images.isNotEmpty
                        ? _openFullScreenGallery(index)
                        : null,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      color: Colors.black.withOpacity(0.3),
                      colorBlendMode: BlendMode.darken,
                      placeholder: (context, url) =>
                          Container(color: Colors.grey[300]),
                      errorWidget: (context, url, error) => Container(
                          color: Colors.grey[300],
                          child: const Icon(Icons.apartment)),
                    ),
                  );
                },
              ),
            ),

            // WATERMARK
            if (isFreeListing)
              Center(
                child: Transform.rotate(
                  angle: -3.14 / 4,
                  child: Text(
                    "GuriUp.com",
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white.withOpacity(0.65),
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),

            // INDICATOR
            if (widget.property.images.length > 1)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: SmoothPageIndicator(
                    controller: _pageController,
                    count: widget.property.images.length,
                    effect: WormEffect(
                      dotColor: Colors.white54,
                      activeDotColor: theme.primaryColor,
                      dotHeight: 8,
                      dotWidth: 8,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        _buildAppBarCircleButton(theme, Icons.map_outlined, _openFullScreenMap),
        const SizedBox(width: 8),
        _buildAppBarCircleButton(theme, Icons.share_outlined, _shareProperty),
        const SizedBox(width: 8),
        Consumer<FavoriteProvider>(
          builder: (context, favoriteProvider, child) {
            final isFavorited =
                favoriteProvider.isFavorited(widget.property.id);
            return _buildAppBarCircleButton(
              theme,
              isFavorited ? Icons.favorite : Icons.favorite_border,
              () => favoriteProvider.toggleFavorite(widget.property.id),
              isFavorite: true,
              isFavorited: isFavorited,
            );
          },
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarCircleButton(
      ThemeData theme, IconData icon, VoidCallback onPressed,
      {bool isFavorite = false, bool isFavorited = false}) {
    return GestureDetector(
      onTap: onPressed,
      child: CircleAvatar(
        backgroundColor: Colors.black.withOpacity(0.5),
        child: Icon(
          icon,
          color: isFavorite && isFavorited ? theme.primaryColor : Colors.white,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildContentContainer(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.property.title,
                    style: theme.textTheme.headlineLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: theme.textTheme.bodyMedium?.color, size: 16),
                    const SizedBox(width: 4),
                    Text("${widget.property.area}, ${widget.property.city}",
                        style: theme.textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      widget.property.displayPrice,
                      style: theme.textTheme.headlineLarge?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold),
                    ),
                    if (widget.property.hasValidDiscount) ...[
                      const SizedBox(width: 12),
                      Text(
                        widget.property.originalPriceDisplay,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // --- 1. QUICK ACTION BUTTONS BELOW HEADER ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                // Chat (Always Free)
                Expanded(
                    child: _buildQuickActionBtn(Icons.chat_bubble_outline,
                        "Chat", Colors.blue, _startChatWithAgent)),
                const SizedBox(width: 10),
                // WhatsApp
                // WhatsApp
                Expanded(
                    child: _buildQuickActionBtn(
                        Icons.message,
                        "WhatsApp",
                        const Color(0xFF25D366),
                        () => _handleWhatsApp(widget.property.contactPhone),
                        isLocked:
                            false)), // ✅ FIXED: Always unlocked to route correctly
                const SizedBox(width: 10),
                // Call
                Expanded(
                    child: _buildQuickActionBtn(
                        Icons.call,
                        "Call",
                        Colors.green,
                        () => _handleCall(widget.property.contactPhone),
                        isLocked:
                            false)), // ✅ FIXED: Always unlocked to route correctly
              ],
            ),
          ),

          const SizedBox(height: 24),

          // TABS
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildTabButton(theme, "About", 0),
              const SizedBox(width: 16),
              _buildTabButton(theme, "Gallery", 1),
              const SizedBox(width: 16),
              _buildTabButton(theme, "Videos", 2), // ✅ NEW VIDEO TAB
            ],
          ),

          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _buildTabContent(theme), // ✅ UPDATED ROUTING
          ),
        ],
      ),
    );
  }

  // ✅ TAB ROUTER HELPER
  Widget _buildTabContent(ThemeData theme) {
    if (_selectedTabIndex == 0) return _buildAboutContent(theme);
    if (_selectedTabIndex == 1) return _buildGalleryContent();
    return _buildVideoTab(theme);
  }

  Widget _buildQuickActionBtn(
      IconData icon, String label, Color color, VoidCallback onTap,
      {bool isLocked = false}) {
    final displayColor = isLocked ? Colors.grey : color;
    return InkWell(
      onTap: isLocked
          ? () => _showRestrictedAccessDialog(featureName: label)
          : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 45,
        decoration: BoxDecoration(
          color: displayColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: displayColor.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isLocked ? Icons.lock_outline : icon,
                color: displayColor, size: 18),
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.poppins(
                    color: displayColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600))
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(ThemeData theme, String text, int index) {
    bool isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: isSelected
            ? BoxDecoration(
                color: theme.primaryColor,
                borderRadius: BorderRadius.circular(24))
            : BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: theme.primaryColor, width: 1.5)),
        child: Text(text,
            style: TextStyle(
                color: isSelected
                    ? theme.colorScheme.onPrimary
                    : theme.primaryColor,
                fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildAboutContent(ThemeData theme) {
    return Padding(
      key: const ValueKey('about_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Features",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          // --- FEATURES (Max 4, No Card) ---
          _buildFeaturesList(theme),
          const SizedBox(height: 24),

          // --- AMENITIES (Max 5, Expansion) ---
          _buildAllFeaturesList(theme),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          Text("Description",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          Text(widget.property.description,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontSize: 16, height: 1.6)),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),

          Text("Location",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),

          // --- MAP (Blurred if not pro) ---
          _buildLocationMap(theme),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),

          // --- AGENT INFO ---
          _buildAgentInfo(theme),
        ],
      ),
    );
  }

  Widget _buildLocationMap(ThemeData theme) {
    if (widget.property.coordinates == null) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
            color: Colors.grey[200], borderRadius: BorderRadius.circular(20)),
        child: Center(
            child: Text("No Location Data",
                style: GoogleFonts.poppins(color: Colors.grey))),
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
          strokeColor: theme.primaryColor,
          fillColor: theme.primaryColor.withOpacity(0.2),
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
            height: 200,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AbsorbPointer(child: mapWidget),
            ),
          ),
          // 2. Blur & Overlay
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), // 50% Blur feel
                child: Container(
                  color: Colors.black.withOpacity(0.4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: Icon(Icons.location_on,
                            color: theme.primaryColor, size: 28),
                      ),
                      const SizedBox(height: 10),
                      Text("Approximate Location",
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text("Exact location provided upon inquiry",
                          style: GoogleFonts.poppins(
                              color: Colors.white70, fontSize: 12)),
                    ],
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
                borderRadius: BorderRadius.circular(20),
                onTap: () =>
                    _showRestrictedAccessDialog(featureName: "Detailed Map"),
              ),
            ),
          )
        ],
      );
    }

    // Pro View
    return SizedBox(
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GestureDetector(
          onTap: _openFullScreenMap,
          child: AbsorbPointer(child: mapWidget),
        ),
      ),
    );
  }

  Widget _buildFeaturesList(ThemeData theme) {
    final features = widget.property.featuresForUI;
    // Rule: Max 4 items. If more, show button.
    final int displayCount = _showAllFeatures ? features.length : 4;
    final bool hasMore = features.length > 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            ...features.take(displayCount).map((f) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(f['icon'],
                      color: theme.primaryColor, size: 28), // No box
                  const SizedBox(height: 6),
                  Text(f['label'],
                      style: GoogleFonts.poppins(fontSize: 12),
                      textAlign: TextAlign.center),
                ],
              );
            }),

            // "See More" Button in the grid flow
            if (hasMore && !_showAllFeatures)
              GestureDetector(
                onTap: () => setState(() => _showAllFeatures = true),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: Colors.grey[200], shape: BoxShape.circle),
                      child: const Icon(Icons.add, size: 20),
                    ),
                    const SizedBox(height: 6),
                    Text("See More",
                        style: GoogleFonts.poppins(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              )
          ],
        ),
      ],
    );
  }

  Widget _buildAllFeaturesList(ThemeData theme) {
    // Amenities Logic
    final allFeatures = {
      'Furnished': widget.property.isFurnished,
      'Has Balcony': widget.property.hasBalcony,
      'Has Garden': widget.property.hasGarden,
      'Has Pool': widget.property.hasPool,
      'Single Floor': widget.property.isSingleFloor,
      'Has Porch': widget.property.hasPorch,
      'Has Kitchenette': widget.property.hasKitchenette,
      'Has Gate': widget.property.hasGate,
      'Water Available': widget.property.waterAvailable,
      'Has Meeting Room': widget.property.hasMeetingRoom,
      'Has Internet': widget.property.hasInternet,
      'Has Parking': widget.property.hasParking,
      'Is Fenced': widget.property.hasFence,
      'Has Shopfront': widget.property.hasShopfront,
      'Has Storage': widget.property.hasStorage,
      'Has Restroom': widget.property.hasRestroom,
      'Has Stage/Podium': widget.property.hasStage,
      'Has Air Conditioning': widget.property.hasAirConditioning,
      'Has Food Court': widget.property.hasFoodCourt,
      'Has Security': widget.property.hasSecurity,
      'Has Elevators': widget.property.hasElevators,
    };
    final availableFeatures =
        allFeatures.entries.where((entry) => entry.value == true).toList();

    if (availableFeatures.isEmpty) return const SizedBox.shrink();

    // Rule: Max 5, else "See All"
    final int showCount = _showAllAmenities ? availableFeatures.length : 5;
    final bool hasMore = availableFeatures.length > 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Amenities',
            style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12.0,
          runSpacing: 12.0,
          children: availableFeatures.take(showCount).map((feature) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: theme.dividerColor)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check, color: Colors.green, size: 16),
                  const SizedBox(width: 6),
                  Text(feature.key, style: theme.textTheme.bodyMedium),
                ],
              ),
            );
          }).toList(),
        ),
        if (hasMore && !_showAllAmenities)
          TextButton.icon(
            onPressed: () => setState(() => _showAllAmenities = true),
            icon: const Icon(Icons.expand_more),
            label: Text("Show ${availableFeatures.length - 5} More"),
          ),
      ],
    );
  }

  Widget _buildGalleryContent() {
    final bool isFreeListing = !_isAgentPro;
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                    imageUrl: widget.property.images[index], fit: BoxFit.cover),
                if (isFreeListing)
                  Center(
                    child: Transform.rotate(
                      angle: -3.14 / 4,
                      child: Text(
                        "GuriUp.com",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white.withOpacity(0.55),
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ✅ NEW: VIDEO TAB UI
  Widget _buildVideoTab(ThemeData theme) {
    if (widget.property.videoUrl == null || widget.property.videoUrl!.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              Icon(Icons.videocam_off, size: 64, color: Colors.grey[300]),
              const SizedBox(height: 16),
              Text(context.tr('no_video') ?? "No video tour available.",
                  style: GoogleFonts.poppins(color: Colors.grey)),
            ],
          ),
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
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          _PropertyVideoPlayer(videoUrl: widget.property.videoUrl!),
        ],
      ),
    );
  }

  Widget _buildAgentInfo(ThemeData theme) {
    // 1. Check if we are in Dark Mode
    final bool isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Contact Agent",
            style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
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
                return const Center(child: CircularProgressIndicator());

              final agentData = snapshot.data ?? {};
              // ✅ FIX: Prioritize profileImageUrl for agents, then photoUrl
              final photoUrl =
                  agentData['profileImageUrl'] ?? agentData['photoUrl'];
              // ✅ FIX: Prioritize Business/Agency Name over personal name
              final name = agentData['businessName'] ??
                  agentData['agencyName'] ??
                  agentData['name'] ??
                  widget.property.agentName;
              final initials = name.isNotEmpty ? name[0].toUpperCase() : 'A';
              final isVerified = _isAgentPro;

              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    // 2. Change Background Color based on Mode
                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    // 3. Change Border Color based on Mode
                    border: Border.all(
                        color: isDark ? Colors.white10 : Colors.grey[200]!),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4))
                    ]),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: theme.primaryColor.withOpacity(0.1),
                      backgroundImage:
                          (photoUrl != null && photoUrl.toString().isNotEmpty)
                              ? NetworkImage(photoUrl)
                              : null,
                      child: (photoUrl == null || photoUrl.toString().isEmpty)
                          ? Text(initials,
                              style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: theme.primaryColor))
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
                                  style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      // 4. Ensure Text Color is visible
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (isVerified)
                                const Icon(Icons.verified,
                                    color: Colors.blue, size: 18)
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                              isVerified
                                  ? 'Verified Agent'
                                  : 'Agent (Unverified)',
                              style: TextStyle(
                                  color: isVerified
                                      ? Colors.blue[700]
                                      : Colors.grey,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                    // 5. Adjust Icon color for visibility
                    Icon(Icons.arrow_forward_ios,
                        size: 16,
                        color: isDark ? Colors.grey[500] : Colors.grey[400])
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
    // ✅ REPLACED: Fetching related properties via Supabase API
    // Logic: If Pro -> Show Agent Listings. If Free -> Show Listings Nearby
    final futureProperties = ApiService.getProperties(
      agentId: _isAgentPro ? widget.property.agentId : null,
      city: !_isAgentPro ? widget.property.city : null,
      limit: 7, // Fetch 7 so we still have 6 left after filtering out the current property
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
              _isAgentPro ? "More from this Agent" : "Premium Listings Nearby",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: FutureBuilder<List<Property>>(
            future: futureProperties,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(child: Text('No listings found.'));
              }

              // Filter out the current property being viewed
              Iterable<Property> filteredProperties = snapshot.data!
                  .where((p) => p.id != widget.property.id);

              // ✅ If not viewing an Agent Pro listing, only show PREMIUM nearby properties
              if (!_isAgentPro) {
                filteredProperties = filteredProperties.where((p) => p.isPremium || p.isPro);
              }

              final relatedProperties = filteredProperties.take(6).toList();

              if (relatedProperties.isEmpty)
                return const Center(child: Text('No premium listings nearby.'));

              return ListView.builder(
                scrollDirection: Axis.horizontal,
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
        width: 180,
        margin: const EdgeInsets.only(right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              // ✅ FIX: Added timestamp to prevent collisions with the home screen cards
              tag: 'related_image_${property.id}_${DateTime.now().millisecondsSinceEpoch}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CachedNetworkImage(
                  imageUrl:
                      property.images.isNotEmpty ? property.images.first : '',
                  height: 120,
                  width: 180,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(property.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              property.featuresForUI.take(2).map((f) => f['label']).join(' | '),
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final bool isRented = widget.property.status == 'rented_out';
    // ✅ FIX: Accept 'available' as a valid, bookable status so buttons unlock!
    final bool isAvailable = ['published', 'active', 'available']
        .contains(widget.property.status.toLowerCase());
    final bottomPadding =
        MediaQuery.of(context).padding.bottom; // ✅ Safe Area Fix

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        // ✅ Removed fixed height to allow safe area expansion
        padding: EdgeInsets.fromLTRB(16, 16, 16,
            bottomPadding > 0 ? bottomPadding + 10 : 24), // ✅ Dynamic Safe Area
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30), topRight: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -5))
          ],
        ),
        child: isRented
            ? Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  decoration: BoxDecoration(
                      color: Colors.red[700],
                      borderRadius: BorderRadius.circular(16)),
                  child: Text(context.tr('currently_rented'), // ✅ Localized
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Expanded(
                    flex: 2,
                    child: Tooltip(
                      message: isAvailable ? "" : "Currently Unavailable",
                      child: OutlinedButton.icon(
                        onPressed:
                            isAvailable ? _showContactOptionsModal : null,
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: Text(context.tr('chat') ?? 'Chat'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              isAvailable ? theme.primaryColor : Colors.grey,
                          side: BorderSide(
                              color: isAvailable
                                  ? theme.primaryColor
                                  : Colors.grey),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Tooltip(
                      message: isAvailable ? "" : "Currently Unavailable",
                      child: ElevatedButton.icon(
                        onPressed: isAvailable
                            ? () => _showBookingBottomSheet(context)
                            : null,
                        icon: const Icon(Icons.event_available_outlined),
                        label: Text(isAvailable
                            ? (context.tr('request_tour') ?? 'Request Tour')
                            : "Unavailable"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isAvailable ? theme.primaryColor : Colors.grey,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
                ],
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

  // --- UPDATED SUBMIT LOGIC: SAVE TO DB + CONDITIONAL ACTION ---
  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    setState(() => _isBooking = true);

    // 1. SAVE TO DATABASE (FOR BOTH PRO AND FREE)
    final requestData = {
      'agentId': widget.property.agentId,
      'propertyName': widget.property.title,
      'propertyId': widget.property.id,
      'userName': _nameController.text.trim(),
      'userPhone': _phoneController.text.trim(),
      'userId': currentUser.uid,
      'date': _dateController.text,
      'time': _timeController.text,
      'timestamp': FieldValue.serverTimestamp(),
      'status': 'pending',
    };

    try {
      // ✅ API FIX: Send booking securely to Supabase via Next.js
      final success = await ApiService.createTourRequest(requestData);
      
      if (!success) {
        throw Exception("Failed to submit request to server.");
      }

      if (mounted) Navigator.of(context).pop(); // Close the sheet

      // 2. ROUTE WHATSAPP DYNAMICALLY (PRO -> Agent, FREE -> GuriUp)
      String targetPhone =
          "252653227084"; // Default GuriUp Fallback for Free Agents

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
      if (mounted) {
        ScaffoldMessenger.of(widget.scaffoldContext)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }

  // MODERN SUCCESS POPUP FOR FREE AGENT TOURS
  void _showSuccessPopup() {
    showDialog(
      context: widget.scaffoldContext,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 60),
            const SizedBox(height: 16),
            Text("Tour Requested!",
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text(
                "The agent has been notified and will contact you shortly regarding your visit.",
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600])),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(ctx).primaryColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text("Understood",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            )
          ],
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
    final keyboardSpace = MediaQuery.of(context).viewInsets.bottom;

    final inputDecoration = InputDecoration(
      filled: true,
      fillColor: theme.scaffoldBackgroundColor,
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.primaryColor.withOpacity(0.5))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.primaryColor, width: 2.0)),
      prefixIconColor: theme.primaryColor,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardSpace),
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.all(24.0),
        children: [
          Center(
              child: Container(
                  height: 5,
                  width: 40,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(12)))),
          const SizedBox(height: 20),
          Text("Schedule a Tour", style: theme.textTheme.headlineMedium),
          const SizedBox(height: 24),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                    controller: _nameController,
                    decoration: inputDecoration.copyWith(
                        labelText: context.tr('your_name') ?? 'Your Name',
                        prefixIcon: const Icon(Icons.person_outline)),
                    validator: (v) => v!.isEmpty
                        ? context.tr('required') ?? 'Required'
                        : null),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _phoneController,
                    decoration: inputDecoration.copyWith(
                        labelText: context.tr('phone_number') ?? 'Phone Number',
                        prefixIcon: const Icon(Icons.phone_outlined)),
                    keyboardType: TextInputType.phone,
                    validator: (v) => v!.isEmpty
                        ? context.tr('required') ?? 'Required'
                        : null),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _dateController,
                  decoration: inputDecoration.copyWith(
                      labelText: 'Preferred Date',
                      prefixIcon: const Icon(Icons.calendar_today_outlined)),
                  readOnly: true,
                  onTap: () async {
                    DateTime? date = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 90)));
                    if (date != null)
                      _dateController.text =
                          DateFormat('yyyy-MM-dd').format(date);
                  },
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _timeController,
                  decoration: inputDecoration.copyWith(
                      labelText: 'Preferred Time',
                      prefixIcon: const Icon(Icons.access_time_outlined)),
                  readOnly: true,
                  onTap: () async {
                    TimeOfDay? time = await showTimePicker(
                        context: context, initialTime: TimeOfDay.now());
                    if (time != null)
                      _timeController.text = time.format(context);
                  },
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isBooking ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: theme.colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isBooking
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(widget.isAgentPro
                            ? 'Confirm Booking via WhatsApp'
                            : 'Request Tour Now'),
                  ),
                )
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.property.title)),
      body: GoogleMap(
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
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _currentMapType =
            _currentMapType == MapType.normal
                ? MapType.satellite
                : MapType.normal),
        child: const Icon(Icons.layers),
      ),
    );
  }
}

// --- FULL SCREEN IMAGE VIEWER ---
class FullScreenImageViewer extends StatelessWidget {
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
  Widget build(BuildContext context) {
    // --- FIX: Prevent fatal crash if imageUrls is empty ---
    if (imageUrls.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: const CloseButton(color: Colors.white)),
        body: const Center(
          child: Text("No images available",
              style: TextStyle(color: Colors.white)),
        ),
      );
    }

    final pageController = PageController(initialPage: initialIndex);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: const CloseButton(color: Colors.white)),
      body: PhotoViewGallery.builder(
        itemCount: imageUrls.length,
        pageController: pageController,
        builder: (context, index) {
          return PhotoViewGalleryPageOptions(
            // ✅ THE OOM FIX: Wraps the image to strictly limit RAM usage!
            imageProvider: ResizeImage(
              CachedNetworkImageProvider(imageUrls[index]),
              width: 800,
            ),
            heroAttributes: PhotoViewHeroAttributes(
                tag: "${heroTagPrefix}_gallery_image_$index"),
          );
        },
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
    if (!_isInitialized) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[900]
              : Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_controller),
            GestureDetector(
              onTap: () {
                setState(() {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                });
              },
              child: Container(
                color: Colors.black26,
                child: Center(
                  child: Icon(
                    _controller.value.isPlaying
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_fill,
                    color: Colors.white.withOpacity(0.8),
                    size: 64,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

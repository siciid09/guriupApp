import 'dart:ui';
//import 'package:guriup/src/features/hotels/booking_service.dart.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';
//import 'package:guriup/src/features/hotels/booking_service.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
// --- APP IMPORTS ---
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/model/room_model.dart';
import 'package:video_player/video_player.dart'; // ✅ ADDED VIDEO PLAYER
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart';

class HotelDetailScreen extends StatefulWidget {
  final Hotel hotel;
  final int initialTabIndex; // ✅ FIX 3: Added for Deep Linking from main slider
  const HotelDetailScreen(
      {super.key, required this.hotel, this.initialTabIndex = 0});

  @override
  State<HotelDetailScreen> createState() => _HotelDetailScreenState();
}

class _HotelDetailScreenState extends State<HotelDetailScreen> {
  final _pageController = PageController();
  late int _selectedTabIndex; // ✅ Will grab from widget
  String? _darkMapStyle;

  final Color _brandColor = const Color(0xFF1565C0);

  bool _isVerified = false;

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex; // ✅ Set initial tab on load
    _isVerified = widget.hotel.isPro; // Baseline from hotel document
    _loadMapStyle();
    _fetchAdminStatus(); // Live check from admin profile matches web!
    _logViewEvent(); // ✅ Log profile view for analytics
  }

  // ✅ FIX: Destroy the page controller to free up RAM when the user leaves
  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ✅ NEW: Log profile view to trigger your backend viewCount increment
  void _logViewEvent() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.hotel.id,
          'listingType': 'hotel',
          'type': 'view_hotel',
          'hotelId': widget.hotel.id,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  Future<void> _fetchAdminStatus() async {
    try {
      // Check agents collection first, fallback to users (matches web)
      var doc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(widget.hotel.hotelAdminId)
          .get();
      if (!doc.exists) {
        doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.hotel.hotelAdminId)
            .get();
      }

      if (mounted) {
        setState(() {
          final data = doc.data() ?? {};
          final plan = (data['planTier'] ?? 'free').toString().toLowerCase();

          // ✅ Unified multi-tier gatekeeper logic
          final isPlanPro = plan != 'free';
          final isManuallyVerified =
              data['isVerified'] == true || data['agentVerified'] == true;

          _isVerified = isPlanPro || isManuallyVerified || widget.hotel.isPro;
        });
      }
    } catch (e) {
      debugPrint("Error fetching admin status: $e");
    }
  }

  Future<void> _loadMapStyle() async {
    try {
      _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
    } catch (e) {
      debugPrint("Could not load dark map style.");
      _darkMapStyle = null;
    }
  }

  void _shareHotel() {
    // FIXED: Plural /hotels/ matches the web route perfectly
    final hotelUrl = "https://guriup.com/hotels/${widget.hotel.id}";
    Share.share(
      '${context.tr('checkout_amazing_hotel') ?? "Check out this amazing hotel:"} ${widget.hotel.name}\n\n${context.tr('view_it_here') ?? "View it here:"} $hotelUrl',
      subject:
          '${context.tr('hotel_recommendation') ?? "Hotel Recommendation:"} ${widget.hotel.name}', // ✅ TRANSLATED
    );
  }

  void _openFullScreenMap() {
    if (!_isVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(context.tr('location_verified_only') ??
                'Location details are only available for verified hotels.')), // ✅ TRANSLATED
      );
      return;
    }
    if (widget.hotel.coordinates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location data is not available.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => FullScreenMapScreen(
        coordinates: widget.hotel.coordinates!,
        title: widget.hotel.name,
      ),
    ));
  }

  void _openFullScreenGallery(final int initialIndex) {
    if (widget.hotel.images.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FullScreenImageViewer(
          imageUrls: widget.hotel.images,
          initialIndex: initialIndex,
          heroTagPrefix: 'hotel_gallery',
        ),
      ),
    );
  }

  void _openChat() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // ✅ ANALYTICS: Log Chat Click
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.hotel.id,
          'listingType': 'hotel',
          'type': 'click_chat',
          'hotelId': widget.hotel.id,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }

    final adminId = widget.hotel.hotelAdminId;
    final userId = user.uid;

    // ✅ PHASE 4 FIX: Secure Chat Initialization
    // Queries the database to find an existing secure chat room, or creates a new random secure ID
    String chatId = '';

    try {
      final chatQuery = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: userId)
          .get();

      final existingChat = chatQuery.docs.firstWhere(
          (doc) => (doc.data()['participants'] as List).contains(adminId));

      chatId = existingChat.id;
    } catch (e) {
      // If no chat exists, generate a completely random, secure Firestore auto-ID
      chatId = FirebaseFirestore.instance.collection('chats').doc().id;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: chatId,
          recipientId: adminId,
          recipientName: widget.hotel.name,
        ),
      ),
    );
  }

  void _makePhoneCall() async {
    // ✅ ANALYTICS: Log Call Click
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.hotel.id,
          'listingType': 'hotel',
          'type': 'click_call',
          'hotelId': widget.hotel.id,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }

    String finalPhone = "252653227084"; // Default GuriUp Number

    if (_isVerified) {
      try {
        // Force grab the phone number straight from the database to bypass model errors
        final doc = await FirebaseFirestore.instance
            .collection('hotels')
            .doc(widget.hotel.id)
            .get();
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;

          // 🟢 FIX: Extract from the nested 'contact' map
          String? dbPhone;
          if (data['contact'] != null && data['contact'] is Map) {
            dbPhone = data['contact']['phoneCall'] ??
                data['contact']['phoneWhatsapp'];
          }
          dbPhone ??= data['phone'] ?? data['contactPhone'];

          if (dbPhone != null && dbPhone.toString().isNotEmpty) {
            finalPhone = dbPhone.toString();
          }
        }
      } catch (e) {
        debugPrint("Could not fetch phone: $e");
      }
    }

    // 🟢 URL INJECTION FIX: Strictly sanitize to numbers only before launching
    final cleanPhone = finalPhone.replaceAll(RegExp(r'\D'), '');
    final Uri launchUri = Uri(scheme: 'tel', path: cleanPhone);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  void _openWhatsApp() async {
    // ✅ ANALYTICS: Log WhatsApp Click
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance.collection('analytics_views').add({
          'listingId': widget.hotel.id,
          'listingType': 'hotel',
          'type': 'click_whatsapp',
          'hotelId': widget.hotel.id,
          'viewerId': currentUser.uid,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }

    String finalPhone = "252653227084"; // Default GuriUp Number

    if (_isVerified) {
      try {
        // Force grab the phone number straight from the database to bypass model errors
        final doc = await FirebaseFirestore.instance
            .collection('hotels')
            .doc(widget.hotel.id)
            .get();
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;

          // 🟢 FIX: Extract from the nested 'contact' map
          String? dbPhone;
          if (data['contact'] != null && data['contact'] is Map) {
            dbPhone = data['contact']['phoneWhatsapp'] ??
                data['contact']['phoneCall'];
          }
          dbPhone ??= data['phone'] ?? data['contactPhone'];

          if (dbPhone != null && dbPhone.toString().isNotEmpty) {
            finalPhone = dbPhone.toString();
          }
        }
      } catch (e) {
        debugPrint("Could not fetch phone: $e");
      }
    }

    final cleanPhone = finalPhone.replaceAll(RegExp(r'\D'), '');
    final url =
        "https://wa.me/$cleanPhone?text=Hello, I saw your hotel on GuriUp.";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  void _bookNow({Room? room}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(25.0)),
            ),
            child: _BookingFormSheet(
              hotel: widget.hotel,
              room: room,
              scrollController: scrollController,
              scaffoldContext: context,
              isVerified: _isVerified,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double appBarHeight = MediaQuery.of(context).size.height * 0.28;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverAppBar(appBarHeight, theme),
              SliverToBoxAdapter(
                child: _buildContentContainer(theme),
              ),
              if (_selectedTabIndex == 0)
                SliverToBoxAdapter(child: _buildRelatedHotels(theme)),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
          _buildBottomBar(theme),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(double height, ThemeData theme) {
    return SliverAppBar(
      expandedHeight: height,
      pinned: true,
      stretch: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
        child: _buildAppBarCircleButton(
            Icons.arrow_back, () => Navigator.of(context).pop()),
      ),
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: 'hotel_image_${widget.hotel.id}',
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.hotel.images.isNotEmpty
                    ? widget.hotel.images.length
                    : 1,
                itemBuilder: (context, index) {
                  final imageUrl = widget.hotel.images.isNotEmpty
                      ? widget.hotel.images[index]
                      : 'https://placehold.co/600x400/grey/white?text=No+Image';
                  return GestureDetector(
                    onTap: () => _openFullScreenGallery(index),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      color: Colors.black.withOpacity(0.2),
                      colorBlendMode: BlendMode.darken,
                    ),
                  );
                },
              ),
            ),
            if (widget.hotel.images.length > 1)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: SmoothPageIndicator(
                    controller: _pageController,
                    count: widget.hotel.images.length,
                    effect: ExpandingDotsEffect(
                      dotColor: Colors.white54,
                      activeDotColor: _brandColor,
                      dotHeight: 6,
                      dotWidth: 6,
                      expansionFactor: 3,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        _buildAppBarCircleButton(Icons.map_outlined, _openFullScreenMap),
        const SizedBox(width: 8),
        _buildAppBarCircleButton(Icons.share_outlined, _shareHotel),
        const SizedBox(width: 8),
        Consumer<FavoriteProvider>(builder: (context, favProvider, child) {
          final isFav = favProvider.isHotelFavorited(widget.hotel.id);
          return _buildAppBarCircleButton(
            isFav ? Icons.favorite : Icons.favorite_border,
            () => favProvider.toggleHotelFavorite(widget.hotel.id),
            color: isFav ? Colors.red : Colors.white,
          );
        }),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarCircleButton(IconData icon, VoidCallback onPressed,
      {Color color = Colors.white}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.25),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildContentContainer(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  widget.hotel.name,
                  style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      height: 1.2),
                ),
              ),
              const SizedBox(width: 8),
              if (_isVerified)
                const Icon(Icons.verified, color: Colors.blue, size: 24)
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.grey[200],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "Unverified",
                    style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.bold),
                  ),
                )
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.location_on, color: Colors.grey[600], size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  "${widget.hotel.area}, ${widget.hotel.city}",
                  style: GoogleFonts.poppins(
                      color: Colors.grey[600], fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildTabButton(context.tr('about') ?? "About", 0, theme),
                const SizedBox(width: 12),
                _buildTabButton(context.tr('rooms') ?? "Rooms", 1, theme),
                const SizedBox(width: 12),
                _buildTabButton(context.tr('dining') ?? "Dining", 2, theme),
                const SizedBox(width: 12),
                _buildTabButton(context.tr('reviews') ?? "Reviews", 3, theme),
                const SizedBox(width: 12),
                _buildTabButton(context.tr('videos') ?? "Videos", 4,
                    theme), // ✅ NEW VIDEO TAB
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildModernActionButton(Icons.chat_bubble_outline,
                  context.tr('chat') ?? "Chat", _brandColor, _openChat, isDark),
              _buildModernActionButton(
                  Icons.phone_outlined,
                  context.tr('call') ?? "Call",
                  Colors.green,
                  _makePhoneCall,
                  isDark),
              _buildModernActionButton(
                  Icons.message_outlined,
                  context.tr('whatsapp') ?? "WhatsApp",
                  const Color(0xFF25D366),
                  _openWhatsApp,
                  isDark),
            ],
          ),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _buildTabContent(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildModernActionButton(IconData icon, String label, Color color,
      VoidCallback onTap, bool isDark) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _isVerified
                  ? color.withOpacity(0.1)
                  : (isDark ? Colors.grey[800] : Colors.grey[100]),
              shape: BoxShape.circle,
            ),
            child:
                Icon(icon, color: _isVerified ? color : Colors.grey, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _isVerified
                  ? (isDark ? Colors.white70 : Colors.black87)
                  : Colors.grey,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTabButton(String text, int index, ThemeData theme) {
    bool isSelected = _selectedTabIndex == index;
    bool isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? _brandColor
              : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100]),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isSelected ? _brandColor.withOpacity(0.5) : Colors.transparent),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                      color: _brandColor.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ]
              : [],
        ),
        child: Text(
          text,
          style: GoogleFonts.poppins(
              color: isSelected ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[700]),
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildTabContent(ThemeData theme) {
    switch (_selectedTabIndex) {
      case 0:
        return _buildAboutTab(theme);
      case 1:
        return _buildRoomsTab(theme);
      case 2:
        return _buildRestaurantTab(theme);
      case 3:
        return _buildReviewsTab(theme);
      case 4:
        return _buildVideoTab(theme); // ✅ ROUTES TO THE VIDEO PLAYER
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAboutTab(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final bool isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Icon(Icons.star_rounded, color: Colors.amber, size: 28),
          const SizedBox(width: 8),
          Text("${widget.hotel.rating.toStringAsFixed(1)} Rating",
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
        ]),
        const SizedBox(height: 24),
        _buildPhotoGallery(),
        const SizedBox(height: 24),
        Text(context.tr('amenities') ?? "Amenities",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        _buildAmenitiesWrap(theme),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 24),
        Text(context.tr('description') ?? "Description",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 12),
        Text(widget.hotel.description,
            style: GoogleFonts.poppins(
                fontSize: 14,
                height: 1.6,
                color: isDark ? Colors.grey[300] : Colors.grey[800])),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 24),
        Text(context.tr('location') ?? "Location",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        _buildLocationMap(theme),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 24),
        
        // --- ✅ MODERN POLICIES & REFUND SECTION ---
        _HotelPoliciesSection(hotel: widget.hotel, theme: theme),
      ],
    );
  }

  Widget _buildRoomsTab(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Available Rooms",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('hotels')
              .doc(widget.hotel.id)
              .collection('rooms')
              // --- FIX 2: Only hide explicit drafts to support old/untagged rooms ---
              .where('status', isEqualTo: 'published')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Text("No rooms available.",
                          style: GoogleFonts.poppins(color: Colors.grey))));
            }
            final rooms = snapshot.data!.docs
                .map((doc) => Room.fromFirestore(doc))
                .toList();
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rooms.length,
              itemBuilder: (context, index) => _RoomCard(
                hotel: widget.hotel,
                room: rooms[index],
                scaffoldContext: context,
                isVerified: _isVerified,
                brandColor: _brandColor,
                theme: theme,
              ),
            );
          },
        ),
      ],
    );
  }
// ===========================================================================
  // ==================== PHASE 8: SUPER MODERN DINING UI ====================
  // ===========================================================================

  void _openRestaurantGallery(List<String> images, int initialIndex) {
    if (images.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => FullScreenImageViewer(
        imageUrls: images,
        initialIndex: initialIndex,
        heroTagPrefix: 'restaurant_gallery',
      ),
    ));
  }

 Widget _buildRestaurantTab(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotel.id)
          .collection('restaurants')
          .where('status', isNotEqualTo: 'archived')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: CircularProgressIndicator()));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(Icons.restaurant_menu,
                      size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text(
                      context.tr('no_dining_options') ??
                          "No dining options available yet.",
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ],
              ),
            ),
          );
        }

        final restaurants = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: restaurants.length,
          itemBuilder: (context, index) {
            final doc = restaurants[index];
            final data = doc.data() as Map<String, dynamic>;

            final String name = data['name'] ?? "Hotel Restaurant";
            final String description = data['description'] ??
                "Enjoy fresh meals, pizza, and local cuisine inside the hotel.";
            final List<dynamic> rawImages = data['images'] ?? [];
            final List<String> images =
                rawImages.map((e) => e.toString()).toList();
            final String heroImage = images.isNotEmpty
                ? images.first
                : 'https://placehold.co/600x400/grey/white?text=No+Image';

            final int currentHour = DateTime.now().hour;
            final int openHour = data['openHour'] ?? 6;
            final int closeHour = data['closeHour'] ?? 23;
            final bool isOpen =
                currentHour >= openHour && currentHour < closeHour;

            return Padding(
              padding: const EdgeInsets.only(bottom: 32.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => images.isNotEmpty
                        ? _openRestaurantGallery(images, 0)
                        : null,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          CachedNetworkImage(
                              imageUrl: heroImage,
                              height: 220,
                              width: double.infinity,
                              fit: BoxFit.cover),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.black.withOpacity(0.8),
                                    Colors.transparent
                                  ],
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                            color: isOpen
                                                ? Colors.green.withOpacity(0.9)
                                                : Colors.redAccent
                                                    .withOpacity(0.9),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.2),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              )
                                            ]),
                                        child: Text(
                                            isOpen
                                                ? "🟢 ${context.tr('open_now') ?? 'Open Now'}"
                                                : "🔴 ${context.tr('closed') ?? 'Closed'}",
                                            style: GoogleFonts.poppins(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold)),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(name,
                                          style: GoogleFonts.poppins(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white)),
                                    ],
                                  ),
                                ),
                                if (images.length > 1)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.25),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.1))),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.photo_library,
                                            color: Colors.white, size: 16),
                                        const SizedBox(width: 6),
                                        Text("${images.length} ${context.tr('photos') ?? 'Photos'}",
                                            style: GoogleFonts.poppins(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold))
                                      ],
                                    ),
                                  )
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Text(description,
                      style: GoogleFonts.poppins(
                          fontSize: 14,
                          height: 1.6,
                          color: isDark ? Colors.grey[300] : Colors.grey[800])),
                  const SizedBox(height: 24),

                  _buildModernMenuSection(doc.id, theme),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMenuCategory(String title, bool isSelected, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? _brandColor
            : (theme.brightness == Brightness.dark
                ? Colors.grey[800]
                : Colors.grey[200]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: Text(title,
            style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? Colors.white
                    : (theme.brightness == Brightness.dark
                        ? Colors.grey[300]
                        : Colors.grey[700]))),
      ),
    );
  }

  Widget _buildRestaurantServiceChip(
      IconData icon, String label, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
          color: theme.brightness == Brightness.dark
              ? Colors.grey[800]
              : Colors.grey[100],
          borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: _brandColor),
          const SizedBox(width: 8),
          Text(label,
              style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.bodyLarge?.color)),
        ],
      ),
    );
  }

  Widget _buildModernMenuSection(String restaurantId, ThemeData theme) {
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotel.id)
          .collection('restaurants')
          .doc(restaurantId)
          .collection('menuItems')
          .where('isAvailable', isEqualTo: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const CircularProgressIndicator();
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
              child: Text(context.tr('no_dining_options') ?? "Menu updating soon.",
                  style: GoogleFonts.poppins(color: Colors.grey)));
        }

        final items = snapshot.data!.docs;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.tr('popular_dishes') ?? "Popular Dishes",
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: textColor)),
                Text(context.tr('see_all') ?? "See All",
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _brandColor)),
              ],
            ),
            const SizedBox(height: 16),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index].data() as Map<String, dynamic>;
                return _buildModernFoodCard(item, theme);
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildModernFoodCard(Map<String, dynamic> item, ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final name = item['name'] ?? 'Unknown Dish';
    final desc = item['description'] ?? 'Delicious meal prepared by our chefs.';
    final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
    final image =
        item['imageUrl'] ?? 'https://placehold.co/400x400/grey/white?text=Food';

    return GestureDetector(
      onTap: () => _showFoodDetailSheet(item, theme),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? theme.cardColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: CachedNetworkImage(
                  imageUrl: image, width: 90, height: 90, fit: BoxFit.cover),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.bodyLarge?.color)),
                  const SizedBox(height: 4),
                  Text(desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("\$${price.toStringAsFixed(2)}",
                          style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _brandColor)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                            color: _brandColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(context.tr('add') ?? "ADD",
                            style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _brandColor)),
                      )
                    ],
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  void _showFoodDetailSheet(Map<String, dynamic> item, ThemeData theme) {
    int quantity = 1;
    bool notInRoom = false; 
    final TextEditingController roomCtrl = TextEditingController();
    final TextEditingController addressCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();

    final name = item['name'] ?? 'Unknown Dish';
    final desc = item['description'] ?? 'Delicious meal prepared by our chefs.';
    final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
    final image =
        item['imageUrl'] ?? 'https://placehold.co/400x400/grey/white?text=Food';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = theme.brightness == Brightness.dark;
          
          return Container(
            height: MediaQuery.of(context).size.height * 0.9,
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(30)),
                              child: CachedNetworkImage(
                                  imageUrl: image,
                                  height: 280,
                                  width: double.infinity,
                                  fit: BoxFit.cover),
                            ),
                            Positioned(
                              top: 16,
                              right: 16,
                              child: CircleAvatar(
                                backgroundColor: Colors.black.withOpacity(0.5),
                                child: IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.white),
                                    onPressed: () => Navigator.pop(ctx)),
                              ),
                            )
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                      child: Text(name,
                                          style: GoogleFonts.poppins(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w900,
                                              color: theme.textTheme.bodyLarge?.color))),
                                  const Icon(Icons.favorite_border,
                                      color: Colors.red, size: 28),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.star,
                                      color: Colors.amber, size: 20),
                                  const SizedBox(width: 4),
                                  Text("4.8  •  20-30 min",
                                      style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey[600])),
                                ],
                              ),
                              const SizedBox(height: 24),
                              Text(desc,
                                  style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      height: 1.6,
                                      color: isDark ? Colors.grey[400] : Colors.grey[700])),
                              const SizedBox(height: 32),

                              // Quantity Stepper
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    onPressed: () {
                                      if (quantity > 1)
                                        setModalState(() => quantity--);
                                    },
                                    icon: const Icon(Icons.remove_circle_outline,
                                        size: 36, color: Colors.grey),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 24),
                                    child: Text('$quantity',
                                        style: GoogleFonts.poppins(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w900,
                                            color: theme.textTheme.bodyLarge?.color)),
                                  ),
                                  IconButton(
                                    onPressed: () => setModalState(() => quantity++),
                                    icon: Icon(Icons.add_circle,
                                        size: 36, color: _brandColor),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 32, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: _brandColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    "${context.tr('total') ?? 'Total'}: \$${(price * quantity).toStringAsFixed(2)}",
                                    style: GoogleFonts.poppins(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: _brandColor),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 32),

                              Text(context.tr('delivery_details') ?? "Delivery Details",
                                  style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: theme.textTheme.bodyLarge?.color)),
                              const SizedBox(height: 16),

                              if (!notInRoom)
                                TextField(
                                  controller: roomCtrl,
                                  style: TextStyle(color: theme.textTheme.bodyLarge?.color),
                                  decoration: InputDecoration(
                                    labelText: context.tr('room_number') ?? "Room Number",
                                    labelStyle: const TextStyle(color: Colors.grey),
                                    filled: true,
                                    fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none),
                                  ),
                                ),

                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                title: Text(context.tr('not_in_hotel_room') ?? "I am not inside a hotel room",
                                    style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: theme.textTheme.bodyLarge?.color)),
                                value: notInRoom,
                                activeColor: _brandColor,
                                onChanged: (val) {
                                  setModalState(() => notInRoom = val ?? false);
                                },
                              ),

                              if (notInRoom)
                                TextField(
                                  controller: addressCtrl,
                                  style: TextStyle(color: theme.textTheme.bodyLarge?.color),
                                  decoration: InputDecoration(
                                    labelText: context.tr('delivery_address') ?? "Delivery Address",
                                    labelStyle: const TextStyle(color: Colors.grey),
                                    filled: true,
                                    fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none),
                                  ),
                                ),

                              const SizedBox(height: 12),
                              TextField(
                                controller: notesCtrl,
                                maxLines: 2,
                                style: TextStyle(color: theme.textTheme.bodyLarge?.color),
                                decoration: InputDecoration(
                                  labelText: context.tr('special_instructions') ?? "Special Instructions (Optional)",
                                  labelStyle: const TextStyle(color: Colors.grey),
                                  filled: true,
                                  fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: BorderSide.none),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Sticky Bottom Cart Button (Sends WhatsApp Order)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
                  ),
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!notInRoom && roomCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('enter_room_number') ?? "Please enter your room number.")));
                        return;
                      }
                      if (notInRoom && addressCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('enter_delivery_address') ?? "Please enter your delivery address.")));
                        return;
                      }

                      Navigator.pop(ctx);

                      final String deliveryLoc = notInRoom
                          ? "Address: ${addressCtrl.text.trim()}"
                          : "Room: ${roomCtrl.text.trim()}";
                      final String notes = notesCtrl.text.trim();

                      final result = await BookingService.placeFoodOrder(
                        hotelId: widget.hotel.id,
                        deliveryLocation: deliveryLoc,
                        notes: notes,
                        itemName: name,
                        quantity: quantity,
                        price: price,
                      );

                      if (!result.isSuccess) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(result.message, style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent));
                        return; 
                      }

                      String finalPhone = "252653227084"; 
                      try {
                        final hotelDoc = await FirebaseFirestore.instance.collection('hotels').doc(widget.hotel.id).get();
                        if (hotelDoc.exists) {
                          final hData = hotelDoc.data() as Map<String, dynamic>;
                          if (hData['contact'] != null && hData['contact'] is Map) {
                            finalPhone = hData['contact']['phoneWhatsapp'] ?? hData['contact']['phoneCall'] ?? finalPhone;
                          } else {
                            finalPhone = hData['phone'] ?? hData['contactPhone'] ?? finalPhone;
                          }
                        }
                      } catch (e) {}

                      final cleanPhone = finalPhone.replaceAll(RegExp(r'\D'), '');

                      final orderMsg = "🍽️ *NEW FOOD ORDER* 🍽️\n\n"
                          "🏨 Hotel/Restaurant: ${widget.hotel.name}\n"
                          "📍 Delivery To: $deliveryLoc\n"
                          "📝 Notes: ${notes.isEmpty ? 'None' : notes}\n"
                          "---------------------------\n"
                          "📦 Item: $name\n"
                          "🔢 Quantity: $quantity\n"
                          "💵 Total: \$${(price * quantity).toStringAsFixed(2)}\n\n"
                          "Please confirm my order!";

                      final url = Uri.parse("https://wa.me/$cleanPhone?text=${Uri.encodeComponent(orderMsg)}");

                      if (await canLaunchUrl(url)) {
                        await launchUrl(url, mode: LaunchMode.externalApplication);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('order_requested') ?? "Order requested!")));
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandColor,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      elevation: 4,
                      shadowColor: _brandColor.withOpacity(0.4),
                    ),
                    child: Text(
                      context.tr('order_food') ?? "Order Food",
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }
 
  // ===========================================================================
  Widget _buildReviewsTab(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Leave a Review",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        _ReviewForm(hotelId: widget.hotel.id, theme: theme),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 16),
        Text("Guest Reviews",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('hotels')
              .doc(widget.hotel.id)
              .collection('reviews')
              .orderBy('createdAt', descending: true)
              .limit(
                  20) // ✅ FIX: Caps document reads to protect Firebase billing
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Text("Be the first to review!",
                          style: GoogleFonts.poppins(color: Colors.grey))));
            }

            final reviews = snapshot.data!.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              Timestamp? ts = data['createdAt'] as Timestamp?;
              DateTime date = ts?.toDate() ?? DateTime.now();

              return Review(
                id: doc.id,
                userId: data['userId'] ?? '',
                userName: data['userName'] ?? 'Anonymous',
                rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
                comment: data['comment'] ?? '',
                createdAt: date,
              );
            }).toList();

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reviews.length,
              itemBuilder: (context, index) =>
                  _ReviewCard(review: reviews[index], theme: theme),
            );
          },
        ),
      ],
    );
  }

  // ✅ NEW: VIDEO TAB UI
  Widget _buildVideoTab(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    if (widget.hotel.videoUrl == null || widget.hotel.videoUrl!.isEmpty) {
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr('video_tour') ?? "Hotel Video Tour",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        const SizedBox(height: 16),
        _HotelVideoPlayer(videoUrl: widget.hotel.videoUrl!),
      ],
    );
  }

  Widget _buildPhotoGallery() {
    if (widget.hotel.images.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount:
            widget.hotel.images.length > 4 ? 4 : widget.hotel.images.length,
        itemBuilder: (context, index) {
          bool isLast = index == 3;
          int remaining = widget.hotel.images.length - 4;
          return GestureDetector(
            onTap: () => _openFullScreenGallery(index),
            child: Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: widget.hotel.images[index],
                      width: 140,
                      fit: BoxFit.cover,
                    ),
                    if (isLast && remaining > 0)
                      Container(
                        width: 140,
                        color: Colors.black.withOpacity(0.5),
                        child: Center(
                            child: Text("+$remaining",
                                style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold))),
                      )
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAmenitiesWrap(ThemeData theme) {
    final amenities = widget.hotel.featuresForUI;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    if (amenities.isEmpty)
      return Text("No specific amenities listed.",
          style: GoogleFonts.poppins(color: Colors.grey));

    int maxDisplay = 9;
    bool showMore = amenities.length > maxDisplay;

    final double screenWidth = MediaQuery.of(context).size.width;
    final double availableWidth = screenWidth - 40;
    final double itemWidth = (availableWidth - (10 * 4)) / 5;

    final displayItems =
        amenities.take(showMore ? maxDisplay : amenities.length).toList();

    return Wrap(
      alignment: WrapAlignment.start,
      spacing: 10,
      runSpacing: 16,
      children: [
        ...displayItems.map((feature) {
          return SizedBox(
            width: itemWidth,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _brandColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(feature['icon'], color: _brandColor, size: 20),
                ),
                const SizedBox(height: 6),
                Text(feature['label'],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: textColor)),
              ],
            ),
          );
        }).toList(),
        if (showMore)
          GestureDetector(
            onTap: () => _showAllAmenitiesSheet(theme),
            child: SizedBox(
              width: itemWidth,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.brightness == Brightness.dark
                          ? Colors.grey[800]
                          : Colors.grey[200],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.add,
                        color: theme.brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black,
                        size: 20),
                  ),
                  const SizedBox(height: 6),
                  Text("More",
                      style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: textColor)),
                ],
              ),
            ),
          )
      ],
    );
  }

  void _showAllAmenitiesSheet(ThemeData theme) {
    final amenities = widget.hotel.featuresForUI;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: theme.scaffoldBackgroundColor,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("All Amenities",
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.8),
                itemCount: amenities.length,
                itemBuilder: (ctx, i) => Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: _brandColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12)),
                      child: Icon(amenities[i]['icon'],
                          color: _brandColor, size: 24),
                    ),
                    const SizedBox(height: 4),
                    Text(amenities[i]['label'],
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: theme.textTheme.bodyLarge?.color)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationMap(ThemeData theme) {
    return SizedBox(
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: _isVerified
            ? GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: widget.hotel.coordinates ?? const LatLng(0, 0),
                  zoom: 15,
                ),
                markers: (widget.hotel.coordinates != null)
                    ? {
                        Marker(
                            markerId: MarkerId(widget.hotel.id),
                            position: widget.hotel.coordinates!)
                      }
                    : {},
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                liteModeEnabled: true,
                onMapCreated: (controller) {
                  if (Theme.of(context).brightness == Brightness.dark &&
                      _darkMapStyle != null) {
                    controller.setMapStyle(_darkMapStyle!);
                  }
                },
              )
            : Container(
                color: theme.brightness == Brightness.dark
                    ? Colors.grey[900]
                    : Colors.grey[200],
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child:
                            const Icon(Icons.location_on, color: Colors.blue),
                      ),
                      const SizedBox(height: 10),
                      Text("Approximate Location",
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color,
                          )),
                      const SizedBox(height: 4),
                      Text("Exact map location provided upon inquiry.",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey,
                          )),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildRelatedHotels(ThemeData theme) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Text("Similar Hotels Nearby",
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.w900, color: textColor)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 240,
          child: FutureBuilder<QuerySnapshot>(
            future: FirebaseFirestore.instance
                .collection('hotels')
                .where('location.city', isEqualTo: widget.hotel.city)
                .where(FieldPath.documentId, isNotEqualTo: widget.hotel.id)
                .limit(5)
                .get(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
                return Center(
                    child: Text('No related hotels found.',
                        style: GoogleFonts.poppins(color: Colors.grey)));
              final relatedHotels = snapshot.data!.docs
                  .map((doc) => Hotel.fromFirestore(doc))
                  .toList();
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 20),
                itemCount: relatedHotels.length,
                itemBuilder: (context, index) =>
                    _buildRelatedHotelCard(relatedHotels[index], theme),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRelatedHotelCard(Hotel hotel, ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color cardColor = isDark ? theme.cardColor : Colors.white;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 180,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5))
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'hotel_image_${hotel.id}',
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: CachedNetworkImage(
                  imageUrl: hotel.images.isNotEmpty ? hotel.images.first : '',
                  height: 120,
                  width: 180,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hotel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: textColor)),
                  const SizedBox(height: 4),
                  Text(hotel.city,
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text(hotel.displayPrice,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, color: _brandColor)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 90 + (bottomPadding > 0 ? bottomPadding : 0),
            padding: EdgeInsets.fromLTRB(
                24, 16, 24, bottomPadding > 0 ? bottomPadding + 10 : 16),
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark 
                  ? Colors.black.withOpacity(0.8) 
                  : Colors.white.withOpacity(0.9),
              border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(context.tr('start_from') ?? 'Start from',
                          style: GoogleFonts.poppins(
                              color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w600)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                            widget.hotel.displayPrice.replaceAll(
                                '/ night', context.tr('per_night') ?? '/night'),
                            style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: _brandColor)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: () => _bookNow(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    elevation: 8,
                    shadowColor: _brandColor.withOpacity(0.4),
                  ),
                  child: Text(context.tr('book_now') ?? 'Book Now',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final Hotel hotel;
  final Room room;
  final BuildContext scaffoldContext;
  final bool isVerified;
  final Color brandColor;
  final ThemeData theme;

  const _RoomCard(
      {required this.hotel,
      required this.room,
      required this.scaffoldContext,
      required this.isVerified,
      required this.brandColor,
      required this.theme});

  @override
  Widget build(BuildContext context) {
    final bool hasDiscount = room.hasDiscount;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color cardColor = isDark ? theme.cardColor : Colors.white;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => DraggableScrollableSheet(
                initialChildSize: 0.8,
                builder: (ctx, scroll) => Container(
                      decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(20))),
                      child: _RoomDetailSheet(
                          hotel: hotel,
                          room: room,
                          scrollController: scroll,
                          scaffoldContext: scaffoldContext,
                          isVerified: isVerified,
                          theme: theme),
                    )));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5))
                ],
        ),
        child: Column(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                  child: SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: CachedNetworkImage(
                      imageUrl: room.images.isNotEmpty ? room.images.first : '',
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                          color: isDark ? Colors.grey[800] : Colors.grey[100]),
                      errorWidget: (_, __, ___) => Container(
                          color: isDark ? Colors.grey[800] : Colors.grey[200],
                          child: const Icon(Icons.broken_image,
                              color: Colors.grey)),
                    ),
                  ),
                ),
                if (hasDiscount)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(8)),
                      child: Text("Promo",
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(room.roomTypeName,
                          style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textColor)),
                      Row(
                        children: [
                          const Icon(Icons.people,
                              size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text("${room.maxOccupancy} Guests",
                              style: GoogleFonts.poppins(
                                  fontSize: 12, color: Colors.grey[600])),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (room.featuresForUI.isNotEmpty)
                    Wrap(
                      spacing: 12,
                      children: room.featuresForUI
                          .take(3)
                          .map((f) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(f['icon'],
                                      size: 16, color: Colors.blue[300]),
                                  const SizedBox(width: 4),
                                  Text(f['label'],
                                      style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: Colors.grey[600]))
                                ],
                              ))
                          .toList(),
                    ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasDiscount)
                            Text("\$${room.pricePerNight}",
                                style: GoogleFonts.poppins(
                                    decoration: TextDecoration.lineThrough,
                                    color: Colors.grey,
                                    fontSize: 12)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text("\$${room.activePrice.toInt()}",
                                  style: GoogleFonts.poppins(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: textColor)),
                              Text("/night",
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.grey,
                                      height: 1.8)),
                            ],
                          )
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () {
                          showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (context) => DraggableScrollableSheet(
                                  initialChildSize: 0.9,
                                  builder: (ctx, scroll) => Container(
                                        decoration: BoxDecoration(
                                            color:
                                                theme.scaffoldBackgroundColor,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                    top: Radius.circular(20))),
                                        child: _BookingFormSheet(
                                            hotel: hotel,
                                            room: room,
                                            scrollController: scroll,
                                            scaffoldContext: scaffoldContext,
                                            isVerified: isVerified),
                                      )));
                        },
                        style: ElevatedButton.styleFrom(
                            backgroundColor: brandColor.withOpacity(0.1),
                            foregroundColor: brandColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12)),
                        child: Text(context.tr('book_now') ?? "Book",
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600)),
                      )
                    ],
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final Review review;
  final ThemeData theme;
  const _ReviewCard({required this.review, required this.theme});

  @override
  Widget build(BuildContext context) {
    String initials = "U";
    if (review.userName.isNotEmpty) {
      initials = review.userName.trim().substring(0, 1).toUpperCase();
    }
    String dateStr = DateFormat('MMM d').format(review.createdAt);
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFF1565C0).withOpacity(0.2),
            radius: 20,
            child: Text(initials,
                style: GoogleFonts.poppins(
                    color: const Color(0xFF1565C0),
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(review.userName,
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: textColor)),
                    Text(dateStr,
                        style: GoogleFonts.poppins(
                            color: Colors.grey[400], fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: List.generate(
                      5,
                      (index) => Icon(
                          index < review.rating
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                          size: 14)),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.brightness == Brightness.dark
                        ? Colors.grey[800]
                        : Colors.grey[50],
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(12),
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                  ),
                  child: Text(review.comment,
                      style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: theme.brightness == Brightness.dark
                              ? Colors.grey[300]
                              : Colors.grey[800],
                          height: 1.5)),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _RoomDetailSheet extends StatelessWidget {
  final Hotel hotel;
  final Room room;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;
  final bool isVerified;
  final ThemeData theme;

  const _RoomDetailSheet(
      {required this.hotel,
      required this.room,
      required this.scrollController,
      required this.scaffoldContext,
      required this.isVerified,
      required this.theme});

  @override
  Widget build(BuildContext context) {
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      children: [
        Container(
          width: 40,
          height: 5,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: Colors.grey[300], borderRadius: BorderRadius.circular(12)),
        ),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              if (room.images.isNotEmpty)
                SizedBox(
                  height: 300,
                  child: PhotoViewGallery.builder(
                    itemCount: room.images.length,
                    builder: (context, index) {
                      return PhotoViewGalleryPageOptions(
                        imageProvider:
                            CachedNetworkImageProvider(room.images[index]),
                        minScale: PhotoViewComputedScale.contained,
                        maxScale: PhotoViewComputedScale.covered * 2,
                      );
                    },
                    scrollPhysics: const BouncingScrollPhysics(),
                    backgroundDecoration:
                        const BoxDecoration(color: Colors.black),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.roomTypeName,
                        style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: textColor)),
                    const SizedBox(height: 16),
                    const Divider(height: 40),
                    Text("Amenities",
                        style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor)),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: room.featuresForUI
                          .map((f) => Chip(
                                avatar: Icon(f['icon'],
                                    size: 16, color: const Color(0xFF1565C0)),
                                label: Text(f['label'],
                                    style: GoogleFonts.poppins(
                                        fontSize: 12, color: textColor)),
                                backgroundColor:
                                    const Color(0xFF1565C0).withOpacity(0.1),
                                side: BorderSide.none,
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (context) => DraggableScrollableSheet(
                                  initialChildSize: 0.9,
                                  builder: (ctx, scroll) => Container(
                                        decoration: BoxDecoration(
                                            color:
                                                theme.scaffoldBackgroundColor,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                    top: Radius.circular(20))),
                                        child: _BookingFormSheet(
                                            hotel: hotel,
                                            room: room,
                                            scrollController: scroll,
                                            scaffoldContext: scaffoldContext,
                                            isVerified: isVerified),
                                      )));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1565C0),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: Text("Book This Room",
                            style: GoogleFonts.poppins(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BookingFormSheet extends StatefulWidget {
  final Hotel hotel;
  final Room? room;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;
  final bool isVerified;

  const _BookingFormSheet({
    required this.hotel,
    this.room,
    required this.scrollController,
    required this.scaffoldContext,
    required this.isVerified,
  });

  @override
  State<_BookingFormSheet> createState() => _BookingFormSheetState();
}

class _BookingFormSheetState extends State<_BookingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  int _adults = 1;
  int _children = 0;
  int _roomsCount = 1;
  DateTimeRange? _selectedDateRange;

  Room? _selectedRoom;
  List<Room> _availableRooms = [];
  bool _isLoadingRooms = false;
  bool _isBooking = false;

  String? _errorMessage;
  StreamSubscription<QuerySnapshot>? _roomSubscription;

  @override
  void initState() {
    super.initState();
    if (widget.room != null) {
      _selectedRoom = widget.room;
      _adults = 1;
    }
    // We always want to fetch real-time updates so the calendar is never stale
    _fetchAvailableRooms();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _fetchAvailableRooms() {
    setState(() => _isLoadingRooms = true);
    _roomSubscription = FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotel.id)
        .collection('rooms')
        .where('status', isEqualTo: 'published')
        .snapshots()
        .listen((snapshot) {
      final rooms =
          snapshot.docs.map((doc) => Room.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          _availableRooms = rooms;
          _isLoadingRooms = false;

          // Re-sync the currently selected room with live capacity data
          if (_selectedRoom != null) {
            try {
              _selectedRoom =
                  rooms.firstWhere((r) => r.id == _selectedRoom!.id);
            } catch (e) {
              // Room was deleted or unpublished
              _selectedRoom = rooms.isNotEmpty ? rooms.first : null;
            }
          } else if (rooms.isNotEmpty) {
            _selectedRoom = rooms.first;
            _adults = 1;
          }
        });
      }
    }, onError: (e) {
      if (mounted) setState(() => _isLoadingRooms = false);
    });
  }

  void _pickDateRange() async {
    if (_selectedRoom == null) {
      setState(() => _errorMessage = "Please select a room type first.");
      return;
    }

    // Fetch physical rooms to calculate true dynamic capacity for maintenance blocks
    final physicalRoomsSnap = await FirebaseFirestore.instance
        .collection('hotels')
        .doc(widget.hotel.id)
        .collection('physicalRooms')
        .where('roomTypeId', isEqualTo: _selectedRoom!.id)
        .get();
    
    final physicalRooms = physicalRoomsSnap.docs;
    final int baseCapacity = physicalRooms.isNotEmpty ? physicalRooms.length : _selectedRoom!.numberOfRooms;

    // ✅ TRAFFIC LIGHTS & CAPACITY: Mathematically check if a day is taken or full
    bool isDateBlocked(DateTime day) {
      final normalizedDay = DateTime(day.year, day.month, day.day);

      // 1. Calculate Maintenance Deductions dynamically
      int roomsInMaintenance = 0;
      for (var pr in physicalRooms) {
        final prData = pr.data();
        if (prData['operationalStatus'] == 'maintenance' && prData['maintenanceStart'] != null && prData['maintenanceEnd'] != null) {
          final start = (prData['maintenanceStart'] as Timestamp).toDate();
          final end = (prData['maintenanceEnd'] as Timestamp).toDate();
          final mStart = DateTime(start.year, start.month, start.day);
          final mEnd = DateTime(end.year, end.month, end.day);
          
          if ((normalizedDay.isAtSameMomentAs(mStart) || normalizedDay.isAfter(mStart)) &&
              (normalizedDay.isAtSameMomentAs(mEnd) || normalizedDay.isBefore(mEnd))) {
            roomsInMaintenance++;
          }
        }
      }
      
      final int trueCapacity = baseCapacity - roomsInMaintenance;
      if (trueCapacity <= 0) return true; // All rooms broken today

      // 2. Check Capacity Map
      final dateKey = "${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}";
      final int currentlyBooked = _selectedRoom!.dailyBookings[dateKey] ?? 0;
      if (currentlyBooked >= trueCapacity) {
        return true; 
      }

      return false; // Safely relies on dailyBookings and dynamic maintenance checks
    }

    DateTime? rangeStart = _selectedDateRange?.start;
    DateTime? rangeEnd = _selectedDateRange?.end;

    final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return StatefulBuilder(builder: (context, setDialogState) {
            // ✅ MODERN UI: Minimalist, centered floating dialog for dates
            return Dialog(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28)),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text("Select Dates",
                        style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color:
                                Theme.of(context).textTheme.bodyLarge?.color)),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.maxFinite,
                      child: TableCalendar(
                        firstDay: DateTime.now(),
                        lastDay: DateTime.now().add(const Duration(days: 365)),
                        focusedDay: rangeStart ?? DateTime.now(),
                        selectedDayPredicate: (day) =>
                            (rangeStart != null &&
                                rangeStart!.year == day.year &&
                                rangeStart!.month == day.month &&
                                rangeStart!.day == day.day) ||
                            (rangeEnd != null &&
                                rangeEnd!.year == day.year &&
                                rangeEnd!.month == day.month &&
                                rangeEnd!.day == day.day),
                        rangeStartDay: rangeStart,
                        rangeEndDay: rangeEnd,
                        rangeSelectionMode: RangeSelectionMode.enforced,
                        headerStyle: HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle:
                              GoogleFonts.poppins(fontWeight: FontWeight.bold),
                          leftChevronIcon: const Icon(Icons.chevron_left,
                              color: Color(0xFF1565C0)),
                          rightChevronIcon: const Icon(Icons.chevron_right,
                              color: Color(0xFF1565C0)),
                        ),
                        calendarStyle: CalendarStyle(
                          rangeHighlightColor:
                              const Color(0xFF1565C0).withOpacity(0.1),
                          rangeStartDecoration: const BoxDecoration(
                              color: Color(0xFF1565C0), shape: BoxShape.circle),
                          rangeEndDecoration: const BoxDecoration(
                              color: Color(0xFF1565C0), shape: BoxShape.circle),
                          todayDecoration: BoxDecoration(
                              color: const Color(0xFF1565C0).withOpacity(0.3),
                              shape: BoxShape.circle),
                        ),
                        onDaySelected: (selectedDay, focusedDay) {
                          if (isDateBlocked(selectedDay)) return;
                          setDialogState(() {
                            rangeStart = selectedDay;
                            rangeEnd = null;
                          });
                        },
                        onRangeSelected: (start, end, focusedDay) {
                          if (start != null && end != null) {
                            bool hasBlockedDatesInRange = false;
                            for (int i = 0;
                                i < end.difference(start).inDays;
                                i++) {
                              if (isDateBlocked(start.add(Duration(days: i)))) {
                                hasBlockedDatesInRange = true;
                                break;
                              }
                            }
                            if (hasBlockedDatesInRange) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          "Selected range includes unavailable dates."),
                                      backgroundColor: Colors.red));
                              return;
                            }
                          }
                          setDialogState(() {
                            rangeStart = start;
                            rangeEnd = end;
                          });
                        },
                        calendarBuilders: CalendarBuilders(
                          defaultBuilder: (context, day, focusedDay) {
                            if (isDateBlocked(day)) {
                              // Modern blocked date styling (grayed out)
                              return Center(
                                child: Container(
                                  decoration: BoxDecoration(
                                      color: Colors.grey.withOpacity(0.15),
                                      shape: BoxShape.circle),
                                  width: 35,
                                  height: 35,
                                  alignment: Alignment.center,
                                  child: Text('${day.day}',
                                      style: TextStyle(
                                          color: Colors.grey[500],
                                          decoration:
                                              TextDecoration.lineThrough)),
                                ),
                              );
                            }
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16)),
                            child: Text("Cancel",
                                style: GoogleFonts.poppins(
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: (rangeStart != null && rangeEnd != null)
                                ? () => Navigator.pop(context, true)
                                : null,
                            style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1565C0),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16))),
                            child: Text("Confirm",
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            );
          });
        });

    if (confirmed == true && rangeStart != null && rangeEnd != null) {
      setState(() {
        _selectedDateRange = DateTimeRange(start: rangeStart!, end: rangeEnd!);
        _errorMessage = null;
      });
    }
  }

  Future<void> _submitBooking() async {
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) {
      setState(() => _errorMessage = "Please fill in all required fields.");
      return;
    }
    if (_selectedRoom == null) {
      setState(() => _errorMessage = "Please select a room type.");
      return;
    }
    if (_selectedDateRange == null) {
      setState(
          () => _errorMessage = "Please select check-in and check-out dates.");
      return;
    }

    final checkIn = _selectedDateRange!.start;
    final checkOut = _selectedDateRange!.end;
    final numberOfNights = checkOut.difference(checkIn).inDays;

    if (numberOfNights <= 0) {
      setState(() => _errorMessage = "Check-out must be after check-in.");
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _errorMessage = "You must be logged in to book.");
      return;
    }

    setState(() => _isBooking = true);

    final totalAmount =
        _selectedRoom!.activePrice * numberOfNights * _roomsCount;

    // ✅ PHASE 2: Create the object, but let the Service handle the DB write
    final newBooking = Booking(
      id: '', // Will be generated securely by the service
      hotelId: widget.hotel.id,
      hotelName: widget.hotel.name,
      roomId: _selectedRoom!.id,
      roomName: _selectedRoom!.roomTypeName,
      userName: _nameController.text.trim(),
      userPhone: _phoneController.text.trim(),
      checkInDate: checkIn,
      checkOutDate: checkOut,
      adults: _adults,
      children: _children,
      roomsBooked: _roomsCount,
      totalAmount: totalAmount,
      paymentStatus: 'pending',
      createdAt: DateTime.now(),
      userId: user.uid,
    );

    // ✅ PHASE 2: Route through the secure Transaction Brain
    final result = await BookingService.processBooking(
      hotelId: widget.hotel.id,
      roomId: _selectedRoom!.id,
      newBooking: newBooking,
      roomsRequested: _roomsCount,
    );

    if (mounted) setState(() => _isBooking = false);

    if (!result.isSuccess) {
      // Show the exact reason it failed (e.g., "Room sold out")
      setState(() => _errorMessage = result.message);
      return;
    }

    // --- ONLY RUN WHATSAPP IF TRANSACTION WAS SUCCESSFUL ---
    String finalPhone = "252653227084"; // Default GuriUp Number

    if (widget.isVerified) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('hotels')
            .doc(widget.hotel.id)
            .get();
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;

          // 🟢 FIX: Extract from the nested 'contact' map
          String? dbPhone;
          if (data['contact'] != null && data['contact'] is Map) {
            dbPhone = data['contact']['phoneWhatsapp'] ??
                data['contact']['phoneCall'];
          }
          dbPhone ??= data['phone'] ?? data['contactPhone'];

          if (dbPhone != null && dbPhone.toString().isNotEmpty) {
            finalPhone = dbPhone.toString();
          }
        }
      } catch (e) {
        debugPrint("Could not fetch phone: $e");
      }
    }

    final cleanPhone = finalPhone.replaceAll(RegExp(r'\D'), '');

    final String whatsappMessage =
        "Salaam, waxaan booking gareystay hotelka ${widget.hotel.name},\n"
        "Room: ${newBooking.roomName},\n"
        "Date: ${DateFormat.yMd().format(newBooking.checkInDate)} - ${DateFormat.yMd().format(newBooking.checkOutDate)},\n"
        "Magaca: ${newBooking.userName},\n"
        "Phone: ${newBooking.userPhone},\n"
        "Total: \$${totalAmount}";

    final String encodedMessage = Uri.encodeComponent(whatsappMessage);
    final Uri whatsappUri =
        Uri.parse("https://wa.me/$cleanPhone?text=$encodedMessage");

    if (mounted) Navigator.of(context).pop();

    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
        const SnackBar(content: Text('WhatsApp not installed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Container(
              width: 40,
              height: 5,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(12))),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(24),
              children: [
                Text(context.tr('complete_booking') ?? 'Complete Your Booking',
                    style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: textColor)),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInput(_nameController, "Full Name",
                          Icons.person_outline, theme),
                      const SizedBox(height: 16),
                      _buildInput(_phoneController, "Phone Number",
                          Icons.phone_outlined, theme,
                          isPhone: true),
                      const Divider(height: 32),
                      if (widget.room == null) ...[
                        Text('Select Room Type',
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600, color: textColor)),
                        const SizedBox(height: 12),
                        if (_isLoadingRooms)
                          const Center(child: CircularProgressIndicator())
                        else
                          DropdownButtonFormField<Room>(
                            value: _selectedRoom,
                            hint: Text('Choose a room type',
                                style: TextStyle(color: textColor)),
                            decoration: _inputDeco(theme),
                            dropdownColor: theme.cardColor,
                            items: _availableRooms.map((room) {
                              return DropdownMenuItem(
                                value: room,
                                child: Text(
                                    '${room.roomTypeName} (\$${room.activePrice.toInt()})',
                                    style: TextStyle(color: textColor)),
                              );
                            }).toList(),
                            onChanged: (room) =>
                                setState(() => _selectedRoom = room),
                          ),
                        const Divider(height: 32),
                      ],
                      Text('Booking Dates',
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600, color: textColor)),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickDateRange,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16, horizontal: 16),
                          decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey[300]!),
                              borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today,
                                  color: Color(0xFF1565C0)),
                              const SizedBox(width: 12),
                              Text(
                                _selectedDateRange == null
                                    ? 'Check-in - Check-out'
                                    : '${DateFormat.yMd().format(_selectedDateRange!.start)} - ${DateFormat.yMd().format(_selectedDateRange!.end)}',
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w500,
                                    color: textColor),
                              )
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 32),
                      _buildCounterRow(
                          'Adults',
                          _adults,
                          (val) => setState(() => _adults = val),
                          _selectedRoom?.adults,
                          theme),
                      _buildCounterRow(
                          'Children',
                          _children,
                          (val) => setState(() => _children = val),
                          _selectedRoom?.children,
                          theme),
                      _buildCounterRow(
                          'Rooms',
                          _roomsCount,
                          (val) => setState(() => _roomsCount = val),
                          _selectedRoom?.numberOfRooms,
                          theme),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(8)),
                    child: Row(children: [
                      const Icon(Icons.error_outline,
                          color: Colors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_errorMessage!,
                              style: GoogleFonts.poppins(
                                  color: Colors.red, fontSize: 12)))
                    ]),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isBooking ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _isBooking
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(
                            context.tr('confirm_booking') ?? 'Confirm Booking',
                            style: GoogleFonts.poppins(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(ThemeData theme) {
    return InputDecoration(
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      filled: true,
      fillColor:
          theme.brightness == Brightness.dark ? Colors.grey[800] : Colors.white,
    );
  }

  Widget _buildInput(TextEditingController controller, String label,
      IconData icon, ThemeData theme,
      {bool isPhone = false}) {
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return TextFormField(
      controller: controller,
      style: TextStyle(color: textColor),
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      // ✅ FIX: Added strict validation so blank submissions fail
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter your $label';
        }
        return null;
      },
      decoration: _inputDeco(theme).copyWith(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey[600]),
        prefixIcon: Icon(icon, color: Colors.grey),
      ),
    );
  }

  Widget _buildCounterRow(String label, int value, ValueChanged<int> onChanged,
      int? max, ThemeData theme) {
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600, color: textColor)),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.remove_circle_outline, color: textColor),
                onPressed: value > (label == 'Children' ? 0 : 1)
                    ? () => onChanged(value - 1)
                    : null,
              ),
              Text('$value',
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: textColor)),
              IconButton(
                icon: Icon(Icons.add_circle_outline, color: textColor),
                onPressed: (max == null || value < max)
                    ? () => onChanged(value + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewForm extends StatefulWidget {
  final String hotelId;
  final ThemeData theme;
  const _ReviewForm({required this.hotelId, required this.theme});

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _commentController = TextEditingController();
  double _rating = 0;
  bool _isLoading = false;

  // ✅ FIX: Destroy the review text controller to prevent memory leaks
  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _postReview() async {
    if (_rating == 0 || _commentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add a rating and comment.')));
      return;
    }

    // Auth check is now safely handled inside the Service

    setState(() => _isLoading = true);

    // ✅ PHASE 2: Route through anti-spam, live-math Service
    final result = await BookingService.postReview(
      hotelId: widget.hotelId,
      rating: _rating,
      comment: _commentController.text,
    );

    if (mounted) setState(() => _isLoading = false);

    // Show the result (whether success or anti-spam block)
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.message),
      backgroundColor: result.isSuccess ? Colors.green : Colors.redAccent,
    ));

    if (result.isSuccess) {
      _commentController.clear();
      setState(() => _rating = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.theme.brightness == Brightness.dark;
    final Color textColor =
        widget.theme.textTheme.bodyLarge?.color ?? Colors.black;
    final Color cardColor = isDark ? widget.theme.cardColor : Colors.white;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05), blurRadius: 10)
                ]),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
                5,
                (index) => IconButton(
                      onPressed: () => setState(() => _rating = index + 1.0),
                      icon: Icon(
                          index < _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: Colors.amber,
                          size: 36),
                    )),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _commentController,
            maxLines: 3,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
                hintText: 'Share your experience...',
                hintStyle:
                    GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
                filled: true,
                fillColor: isDark ? Colors.grey[800] : Colors.grey[50],
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none)),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _postReview,
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Submit Review"),
            ),
          )
        ],
      ),
    );
  }
}

class FullScreenMapScreen extends StatelessWidget {
  final LatLng coordinates;
  final String title;
  const FullScreenMapScreen(
      {super.key, required this.coordinates, required this.title});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: GoogleMap(
        mapType: MapType.hybrid,
        initialCameraPosition: CameraPosition(target: coordinates, zoom: 16),
        // FIX: Using coordinates.toString() guarantees a unique ID
        markers: {
          Marker(
              markerId: MarkerId(coordinates.toString()), position: coordinates)
        },
        compassEnabled: true,
        zoomControlsEnabled: false,
      ),
    );
  }
}

class FullScreenImageViewer extends StatelessWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String heroTagPrefix;
  const FullScreenImageViewer(
      {super.key,
      required this.imageUrls,
      this.initialIndex = 0,
      required this.heroTagPrefix});
  @override
  Widget build(BuildContext context) {
    // --- FIX: Prevent fatal crash if imageUrls is empty ---
    if (imageUrls.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: const BackButton(color: Colors.white)),
        body: const Center(
          child: Text("No images available",
              style: TextStyle(color: Colors.white)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: const BackButton(color: Colors.white)),
      body: PhotoViewGallery.builder(
        itemCount: imageUrls.length,
        pageController: PageController(initialPage: initialIndex),
        builder: (context, index) {
          return PhotoViewGalleryPageOptions(
            imageProvider: CachedNetworkImageProvider(imageUrls[index]),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 2.5,
            heroAttributes:
                PhotoViewHeroAttributes(tag: "${heroTagPrefix}_$index"),
          );
        },
        scrollPhysics: const BouncingScrollPhysics(),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      ),
    );
  }
}

// --- CUSTOM INLINE VIDEO PLAYER ---
class _HotelVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const _HotelVideoPlayer({required this.videoUrl});

  @override
  State<_HotelVideoPlayer> createState() => _HotelVideoPlayerState();
}

class _HotelVideoPlayerState extends State<_HotelVideoPlayer> {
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
// ============================================================================
// MODERN HOTEL POLICIES & REFUND SECTION (4-Line Truncated with Read More)
// ============================================================================
class _HotelPoliciesSection extends StatefulWidget {
  final Hotel hotel;
  final ThemeData theme;

  const _HotelPoliciesSection({required this.hotel, required this.theme});

  @override
  State<_HotelPoliciesSection> createState() => _HotelPoliciesSectionState();
}

class _HotelPoliciesSectionState extends State<_HotelPoliciesSection> {
  bool _isCancellationExpanded = false;
  bool _isRefundExpanded = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.theme.brightness == Brightness.dark;
    final textColor = widget.theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Hotel Policies & Refunds",
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
        const SizedBox(height: 16),

        // --- CHECK-IN / CHECK-OUT & PAYMENT TIMELINE ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? widget.theme.cardColor : Colors.grey[100],
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildTimeChip(
                "Check-In",
                widget.hotel.checkInTime,
                Icons.login_rounded,
                Colors.green,
              ),
              Container(
                height: 30,
                width: 1,
                color: Colors.grey.withOpacity(0.3),
              ),
              _buildTimeChip(
                "Check-Out",
                widget.hotel.checkOutTime,
                Icons.logout_rounded,
                Colors.orange,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // --- 1. CANCELLATION POLICY CARD ---
        _buildPolicyCard(
          title: "Cancellation Policy",
          content: widget.hotel.cancellationPolicy,
          icon: Icons.event_busy_rounded,
          iconColor: Colors.redAccent,
          isExpanded: _isCancellationExpanded,
          onToggle: () => setState(() {
            _isCancellationExpanded = !_isCancellationExpanded;
          }),
          isDark: isDark,
          textColor: textColor,
        ),
        const SizedBox(height: 14),

        // --- 2. REFUND POLICY CARD ---
        _buildPolicyCard(
          title: "Refund & Dispute Policy",
          content: widget.hotel.refundPolicy,
          icon: Icons.verified_user_rounded,
          iconColor: Colors.blueAccent,
          isExpanded: _isRefundExpanded,
          onToggle: () => setState(() {
            _isRefundExpanded = !_isRefundExpanded;
          }),
          isDark: isDark,
          textColor: textColor,
        ),
        
        // --- ACCEPTED PAYMENT METHODS ---
        if (widget.hotel.paymentMethods.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            "Accepted Payment Methods",
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.hotel.paymentMethods.map((method) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: widget.theme.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: widget.theme.primaryColor.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.payment_rounded,
                        size: 14, color: widget.theme.primaryColor),
                    const SizedBox(width: 6),
                    Text(
                      method,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.theme.primaryColor,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildTimeChip(
      String title, String time, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.grey[500],
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              time,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPolicyCard({
    required String title,
    required String content,
    required IconData icon,
    required Color iconColor,
    required bool isExpanded,
    required VoidCallback onToggle,
    required bool isDark,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? widget.theme.cardColor : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 15,
              offset: const Offset(0, 5),
            )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            content,
            maxLines: isExpanded ? null : 4,
            overflow: isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 13,
              height: 1.6,
              color: isDark ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onToggle,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isExpanded ? "Show Less" : "Read More",
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: widget.theme.primaryColor,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: widget.theme.primaryColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
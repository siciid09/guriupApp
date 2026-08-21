import 'dart:ui';
//import 'package:guriup/src/features/hotels/booking_service.dart.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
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
//import 'package:guriup/src/core/services/api_service.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:video_player/video_player.dart';

/// Mock adapter to allow models to parse API JSON Maps directly inside this file
class FakeDocumentSnapshot implements DocumentSnapshot {
  final Map<String, dynamic> _data;
  FakeDocumentSnapshot(this._data);
  @override
  String get id => _data['_id'] ?? _data['id'] ?? '';
  @override
  Map<String, dynamic> data() => _data;
  @override
  bool get exists => true;
  @override
  dynamic get(Object field) => _data[field.toString()];
  @override
  dynamic operator [](Object field) => _data[field.toString()];
  @override
  SnapshotMetadata get metadata => throw UnimplementedError();
  @override
  DocumentReference get reference => throw UnimplementedError();
}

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

  // Exact Vibrant Blue from GuriUp Header
  final Color _brandColor = const Color(0xFF0B65E3);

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
      await HotelApiService().trackEvent(
        eventType: 'view_hotel',
        hotelId: widget.hotel.id,
      );
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  Future<void> _fetchAdminStatus() async {
    try {
      // 1. Try Agent API
      var agentData = await ApiService.getAgent(widget.hotel.hotelAdminId);
      Map<String, dynamic> data = {};

      if (agentData != null && agentData['agent'] != null) {
        data = agentData['agent'];
      } else {
        // 2. Fallback to User Profile API
        var userData = await ApiService.getUserProfile(widget.hotel.hotelAdminId);
        if (userData != null) data = userData;
      }

      if (mounted && data.isNotEmpty) {
        setState(() {
          final plan = (data['planTier'] ?? 'free').toString().toLowerCase();
          final isPlanPro = plan != 'free';
          final isManuallyVerified = data['isVerified'] == true || data['agentVerified'] == true;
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
    final hotelUrl = "https://www.guriup.com/hotels/${widget.hotel.id}";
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
      await HotelApiService().trackEvent(
        eventType: 'click_chat',
        hotelId: widget.hotel.id,
      );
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
      await HotelApiService().trackEvent(
        eventType: 'click_call',
        hotelId: widget.hotel.id,
      );
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }

    String finalPhone = "252653227084"; // Default GuriUp Number

    if (_isVerified) {
      try {
        // ✅ API FIX: Replaced Firestore get() with HotelApiService
        final response = await HotelApiService().getHotelById(widget.hotel.id);
        if (response.isSuccess && response.data != null) {
          final data = response.data!;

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
      await HotelApiService().trackEvent(
        eventType: 'click_whatsapp',
        hotelId: widget.hotel.id,
      );
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }

    String finalPhone = "252653227084"; // Default GuriUp Number

    if (_isVerified) {
      try {
        // ✅ API FIX: Replaced Firestore get() with HotelApiService
        final response = await HotelApiService().getHotelById(widget.hotel.id);
        if (response.isSuccess && response.data != null) {
          final data = response.data!;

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
                                'propertyId': widget.hotel.id,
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
      expandedHeight: height + 40, // Extended slightly for the overlap effect
      pinned: true,
      stretch: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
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
                    ),
                  );
                },
              ),
            ),
            // Ultra-modern gradient fade at the bottom to blend into the container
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
            if (widget.hotel.images.length > 1)
              Positioned(
                bottom: 45, // Moved up to account for the overlapping container
                left: 0,
                right: 0,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: SmoothPageIndicator(
                          controller: _pageController,
                          count: widget.hotel.images.length,
                          effect: ExpandingDotsEffect(
                            dotColor: Colors.white.withOpacity(0.5),
                            activeDotColor: Colors.white,
                            dotHeight: 6,
                            dotWidth: 6,
                            expansionFactor: 3,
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
                    _buildIconForGlassBar(Icons.ios_share_rounded, _shareHotel),
                    Container(width: 1, height: 20, color: Colors.white.withOpacity(0.3)),
                    Consumer<FavoriteProvider>(builder: (context, favProvider, child) {
                      final isFav = favProvider.isHotelFavorited(widget.hotel.id);
                      return _buildIconForGlassBar(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        () => favProvider.toggleHotelFavorite(widget.hotel.id),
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    widget.hotel.name,
                    style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: textColor,
                        height: 1.1),
                  ),
                ),
                const SizedBox(width: 12),
                if (_isVerified)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_rounded, color: Colors.blueAccent, size: 22),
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
            Row(
              children: [
                Icon(Icons.location_on_rounded, color: _brandColor, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "${widget.hotel.area}, ${widget.hotel.city}",
                    style: GoogleFonts.poppins(
                        color: Colors.grey[600], 
                        fontSize: 15,
                        fontWeight: FontWeight.w500),
                  ),
                ),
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
                      Icons.chat_bubble_rounded, context.tr('chat') ?? "Chat", _brandColor, _openChat, isDark, true),
                  Container(width: 1, height: 30, color: isDark ? Colors.grey[800] : Colors.grey[200]),
                  _buildUnifiedActionButton(
                      Icons.phone_rounded, context.tr('call') ?? "Call", Colors.green, _makePhoneCall, isDark, false),
                  Container(width: 1, height: 30, color: isDark ? Colors.grey[800] : Colors.grey[200]),
                  _buildUnifiedActionButton(
                      Icons.chat_rounded, context.tr('whatsapp') ?? "WhatsApp", const Color(0xFF25D366), _openWhatsApp, isDark, false),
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
                  _buildTabButton(context.tr('about') ?? "About", 0, theme),
                  const SizedBox(width: 12),
                  _buildTabButton(context.tr('rooms') ?? "Rooms", 1, theme),
                  const SizedBox(width: 12),
                  _buildTabButton(context.tr('dining') ?? "Dining", 2, theme),
                  const SizedBox(width: 12),
                  _buildTabButton(context.tr('reviews') ?? "Reviews", 3, theme),
                  const SizedBox(width: 12),
                  _buildTabButton(context.tr('videos') ?? "Videos", 4, theme), 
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
              Icon(icon, color: _isVerified ? accentColor : Colors.grey[500], size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _isVerified
                      ? (isDark ? Colors.white70 : Colors.black87)
                      : Colors.grey[500],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton(String text, int index, ThemeData theme) {
    bool isSelected = _selectedTabIndex == index;
    bool isDark = theme.brightness == Brightness.dark;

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
              ? _brandColor
              : (isDark ? Colors.white.withOpacity(0.06) : Colors.grey[100]),
          borderRadius: BorderRadius.circular(30), 
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _brandColor.withOpacity(0.4),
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
        FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
          future: HotelApiService().getRooms(widget.hotel.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Text("No rooms available.",
                          style: GoogleFonts.poppins(color: Colors.grey))));
            }
            final rooms = snapshot.data!.data!
                .where((r) => r['status'] == 'published')
                .map((data) => Room.fromFirestore(FakeDocumentSnapshot(data)))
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

    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getRestaurants(widget.hotel.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: CircularProgressIndicator()));
        }
        if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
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

        final restaurants = snapshot.data!.data!.where((r) => r['status'] != 'archived').toList();

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: restaurants.length,
          itemBuilder: (context, index) {
            final data = restaurants[index];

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

                  _buildModernMenuSection((data['_id'] ?? data['id'] ?? '').toString(), theme),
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
    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getMenuItems(hotelId: widget.hotel.id, restaurantId: restaurantId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const CircularProgressIndicator();
        if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
          return Center(
              child: Text(context.tr('no_dining_options') ?? "Menu updating soon.",
                  style: GoogleFonts.poppins(color: Colors.grey)));
        }

        final items = snapshot.data!.data!.where((item) => item['isAvailable'] == true).toList();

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
                final item = items[index];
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
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: isDark ? theme.cardColor : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
            width: 1,
          ),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 24,
                      offset: const Offset(0, 10))
                ],
        ),
        child: Row(
          children: [
            // Inner-padded App Store style image
            Container(
              padding: const EdgeInsets.all(8.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: CachedNetworkImage(
                    imageUrl: image, width: 110, height: 110, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: theme.textTheme.bodyLarge?.color)),
                    const SizedBox(height: 4),
                    Text(desc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 12, 
                            height: 1.4,
                            color: isDark ? Colors.grey[400] : Colors.grey[500])),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text("\$${price.toStringAsFixed(2)}",
                            style: GoogleFonts.poppins(
                                fontSize: 18,
                                letterSpacing: -0.5,
                                fontWeight: FontWeight.w900,
                                color: _brandColor)),
                        // Thick Blue Floating '+' Button
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              color: _brandColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: _brandColor.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4)
                                )
                              ]
                          ),
                          child: const Icon(Icons.add_rounded, 
                              size: 20, 
                              color: Colors.white),
                        )
                      ],
                    )
                  ],
                ),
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
                        final response = await HotelApiService().getHotelById(widget.hotel.id);
                        if (response.isSuccess && response.data != null) {
                          final hData = response.data!;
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
        FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
          future: HotelApiService().getReviews(widget.hotel.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Text("Be the first to review!",
                          style: GoogleFonts.poppins(color: Colors.grey))));
            }

           final reviews = snapshot.data!.data!.take(20).map((data) {
              // Safely handle API date strings or Firestore Timestamps
              DateTime date = DateTime.now();
              if (data['createdAt'] != null) {
                if (data['createdAt'] is Timestamp) {
                  date = (data['createdAt'] as Timestamp).toDate();
                } else if (data['createdAt'] is String) {
                  date = DateTime.tryParse(data['createdAt']) ?? DateTime.now();
                }
              }

              return Review(
                id: data['_id'] ?? data['id'] ?? '',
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
    final bool isDark = theme.brightness == Brightness.dark;

    if (amenities.isEmpty) {
      return Text("No specific amenities listed.",
          style: GoogleFonts.poppins(color: Colors.grey));
    }

    int maxDisplay = 6;
    bool showMore = amenities.length > maxDisplay;
    final displayItems = amenities.take(showMore ? maxDisplay : amenities.length).toList();

    return Wrap(
      alignment: WrapAlignment.start,
      spacing: 12,
      runSpacing: 12,
      children: [
        ...displayItems.map((feature) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.grey[100],
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(feature['icon'], color: isDark ? Colors.grey[300] : Colors.grey[700], size: 18),
                const SizedBox(width: 8),
                Text(feature['label'],
                    style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: isDark ? Colors.grey[200] : Colors.grey[800])),
              ],
            ),
          );
        }).toList(),
        if (showMore)
          GestureDetector(
            onTap: () => _showAllAmenitiesSheet(theme),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white : Colors.black,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.white : Colors.black).withOpacity(0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("+${amenities.length - maxDisplay} More",
                      style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.black : Colors.white)),
                ],
              ),
            ),
          )
      ],
    );
  }

  void _showAllAmenitiesSheet(ThemeData theme) {
    final amenities = widget.hotel.featuresForUI;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.7,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.7) : Colors.white.withOpacity(0.85),
              border: Border(top: BorderSide(color: Colors.white.withOpacity(0.2))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[600] : Colors.grey[300],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Text("Everything Included",
                    style: GoogleFonts.poppins(
                        fontSize: 24,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w900,
                        color: textColor)),
                const SizedBox(height: 8),
                Text("All the amenities available at ${widget.hotel.name}",
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey[500])),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    itemCount: amenities.length,
                    separatorBuilder: (context, index) => Divider(
                      color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                      height: 24,
                    ),
                    itemBuilder: (ctx, i) => Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: isDark ? Colors.grey[800] : Colors.grey[100],
                              borderRadius: BorderRadius.circular(16)),
                          child: Icon(amenities[i]['icon'],
                              color: isDark ? Colors.grey[300] : Colors.grey[800], size: 24),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(amenities[i]['label'],
                              style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: textColor)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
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
          child: FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
            future: HotelApiService().getHotels(city: widget.hotel.city, limit: 6),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty)
                return Center(
                    child: Text('No related hotels found.',
                        style: GoogleFonts.poppins(color: Colors.grey)));
              
              final relatedHotels = snapshot.data!.data!
                  .where((h) => (h['_id'] ?? h['id']) != widget.hotel.id)
                  .take(5)
                  .map((data) => Hotel.fromFirestore(FakeDocumentSnapshot(data)))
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
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 200, // Slightly wider for a better aspect ratio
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
                tag: 'hotel_image_${hotel.id}',
                child: CachedNetworkImage(
                  imageUrl: hotel.images.isNotEmpty ? hotel.images.first : '',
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
                          Text(hotel.name,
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
                                child: Text(hotel.city,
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
                          Text(hotel.displayPrice,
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
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bool isDark = theme.brightness == Brightness.dark;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        // Detaches from edges for the "floating island" look
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPadding > 0 ? bottomPadding : 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36), // Extreme rounded pill shape
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: isDark 
                    ? Colors.black.withOpacity(0.65) 
                    : Colors.white.withOpacity(0.75),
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('start_from') ?? 'Start from',
                          style: GoogleFonts.poppins(
                              color: isDark ? Colors.grey[400] : Colors.grey[600], 
                              fontSize: 12, 
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.hotel.displayPrice.replaceAll(
                                '/ night', context.tr('per_night') ?? '/night'),
                            style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: isDark ? Colors.white : Colors.black),
                          ),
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
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                      elevation: 6, 
                      shadowColor: _brandColor.withOpacity(0.4),
                    ),
                    child: Text(
                      context.tr('book_now') ?? 'Book Now',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, 
                          fontSize: 15),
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
                              top: Radius.circular(32))),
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
        padding: const EdgeInsets.all(12), // Inner padding for the "framed" App Store look
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
            width: 1,
          ),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 24,
                      offset: const Offset(0, 8))
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Framed Image Section
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: SizedBox(
                    height: 200,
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
                    top: 16,
                    left: 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                              color: Colors.redAccent.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withOpacity(0.2))),
                          child: Text("PROMO",
                              style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 10,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.people_alt_rounded,
                                size: 14, color: Colors.white),
                            const SizedBox(width: 6),
                            Text("${room.maxOccupancy} Guests",
                                style: GoogleFonts.poppins(
                                    fontSize: 12, 
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.roomTypeName,
                      style: GoogleFonts.poppins(
                          fontSize: 22,
                          letterSpacing: -0.3,
                          fontWeight: FontWeight.w900,
                          color: textColor)),
                  const SizedBox(height: 12),
                  if (room.featuresForUI.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: room.featuresForUI
                          .take(3)
                          .map((f) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey[800] : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(f['icon'],
                                        size: 14, color: isDark ? Colors.grey[300] : Colors.grey[700]),
                                    const SizedBox(width: 6),
                                    Text(f['label'],
                                        style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.grey[300] : Colors.grey[700]))
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasDiscount)
                            Text("\$${room.pricePerNight}",
                                style: GoogleFonts.poppins(
                                    decoration: TextDecoration.lineThrough,
                                    color: Colors.grey[500],
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text("\$${room.activePrice.toInt()}",
                                  style: GoogleFonts.poppins(
                                      fontSize: 26,
                                      letterSpacing: -1,
                                      fontWeight: FontWeight.w900,
                                      color: textColor)),
                              Text(" /night",
                                  style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey[500])),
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
                                            color: theme.scaffoldBackgroundColor,
                                            borderRadius: const BorderRadius.vertical(
                                                    top: Radius.circular(32))),
                                        child: _BookingFormSheet(
                                            hotel: hotel,
                                            room: room,
                                            scrollController: scroll,
                                            scaffoldContext: scaffoldContext,
                                            isVerified: isVerified),
                                      )));
                        },
                        style: ElevatedButton.styleFrom(
                            backgroundColor: brandColor,
                            foregroundColor: Colors.white,
                            elevation: 4,
                            shadowColor: brandColor.withOpacity(0.4),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 14)),
                        child: Text(context.tr('book_now') ?? "Book",
                            style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold)),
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
    String dateStr = DateFormat('MMM d, yyyy').format(review.createdAt);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? theme.cardColor : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                )
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF1565C0).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(initials,
                      style: GoogleFonts.poppins(
                          fontSize: 18,
                          color: const Color(0xFF1565C0),
                          fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.userName,
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            letterSpacing: -0.3,
                            color: textColor)),
                    const SizedBox(height: 2),
                    Text(dateStr,
                        style: GoogleFonts.poppins(
                            color: Colors.grey[500], 
                            fontWeight: FontWeight.w500,
                            fontSize: 12)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(review.rating.toStringAsFixed(1),
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.amber[700]
                        )),
                    const SizedBox(width: 4),
                    Icon(Icons.star_rounded, color: Colors.amber[700], size: 16),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(review.comment,
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: isDark ? Colors.grey[300] : Colors.grey[700],
                  height: 1.6,
                  fontWeight: FontWeight.w400)),
        ],
      ),
    );
  }
}

class _RoomDetailSheet extends StatefulWidget {
  final Hotel hotel;
  final Room room;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;
  final bool isVerified;
  final ThemeData theme;

  const _RoomDetailSheet({
    required this.hotel,
    required this.room,
    required this.scrollController,
    required this.scaffoldContext,
    required this.isVerified,
    required this.theme,
  });

  @override
  State<_RoomDetailSheet> createState() => _RoomDetailSheetState();
}

class _RoomDetailSheetState extends State<_RoomDetailSheet> {
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.theme.brightness == Brightness.dark;
    final Color textColor = widget.theme.textTheme.bodyLarge?.color ?? Colors.black;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return Stack(
      children: [
        // --- MAIN SCROLLABLE CONTENT ---
        ListView(
          controller: widget.scrollController,
          padding: const EdgeInsets.only(bottom: 120), // Extra padding for the floating bottom bar
          physics: const BouncingScrollPhysics(),
          children: [
            // 1. IMMERSIVE FULL-BLEED IMAGE HEADER
            if (widget.room.images.isNotEmpty)
              SizedBox(
                height: 340,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      itemCount: widget.room.images.length,
                      itemBuilder: (context, index) {
                        return CachedNetworkImage(
                          imageUrl: widget.room.images[index],
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                              color: isDark ? Colors.grey[900] : Colors.grey[200]),
                          errorWidget: (context, url, error) => Container(
                              color: isDark ? Colors.grey[900] : Colors.grey[200],
                              child: const Icon(Icons.broken_image, color: Colors.grey)),
                        );
                      },
                    ),
                    // Elegant dark gradient for contrast
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withOpacity(0.6),
                              Colors.transparent,
                              Colors.black.withOpacity(0.7)
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.5, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Floating Top Drag Indicator
                    Positioned(
                      top: 16,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    // Modern Page Indicator
                    if (widget.room.images.length > 1)
                      Positioned(
                        bottom: 24,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: SmoothPageIndicator(
                            controller: _pageController,
                            count: widget.room.images.length,
                            effect: ExpandingDotsEffect(
                              dotColor: Colors.white.withOpacity(0.4),
                              activeDotColor: Colors.white,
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

            // 2. DETAILED ROOM INFO SECTION
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room.roomTypeName,
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 3. QUICK INFO SQUARES (More Information!)
                  Row(
                    children: [
                      _buildQuickInfoCard(Icons.people_alt_rounded, "Capacity", "${widget.room.maxOccupancy} Guests", isDark, brandBlue),
                      const SizedBox(width: 12),
                      _buildQuickInfoCard(Icons.king_bed_rounded, "Bedding", "Premium", isDark, brandBlue),
                      const SizedBox(width: 12),
                      _buildQuickInfoCard(Icons.aspect_ratio_rounded, "Space", "Spacious", isDark, brandBlue),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // 4. ROOM OVERVIEW (More Information!)
                  Text(
                    "Room Overview",
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Experience ultimate comfort and luxury in our ${widget.room.roomTypeName}. Meticulously designed to provide a relaxing atmosphere, this room features premium furnishings, beautiful decor, and all the modern conveniences you need for an unforgettable stay.",
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      height: 1.6,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 5. PREMIUM AMENITIES LIST
                  Text(
                    "Room Features",
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (widget.room.featuresForUI.isNotEmpty)
                    Column(
                      children: widget.room.featuresForUI.map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: brandBlue.withOpacity(0.08),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(f['icon'], color: brandBlue, size: 20),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                f['label'],
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )).toList(),
                    )
                  else
                    Text("No specific features listed.", style: GoogleFonts.poppins(color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),

        // --- FLOATING GLASS BOTTOM BAR ---
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: ClipRRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black.withOpacity(0.85) : Colors.white.withOpacity(0.9),
                  border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.room.hasDiscount)
                          Text(
                            "\$${widget.room.pricePerNight}",
                            style: GoogleFonts.poppins(
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey[500],
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              "\$${widget.room.activePrice.toInt()}",
                              style: GoogleFonts.poppins(
                                fontSize: 28,
                                letterSpacing: -1,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            Text(
                              " /night",
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop(); // Close detail sheet
                        // Open booking form sheet
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (context) => DraggableScrollableSheet(
                            initialChildSize: 0.9,
                            builder: (ctx, scroll) => Container(
                              decoration: BoxDecoration(
                                color: widget.theme.scaffoldBackgroundColor,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                              ),
                              child: _BookingFormSheet(
                                hotel: widget.hotel,
                                room: widget.room,
                                scrollController: scroll,
                                scaffoldContext: widget.scaffoldContext,
                                isVerified: widget.isVerified,
                              ),
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                        elevation: 6,
                        shadowColor: brandBlue.withOpacity(0.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        "Reserve",
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Helper for the Quick Info Squares
  Widget _buildQuickInfoCard(IconData icon, String title, String value, bool isDark, Color brandBlue) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[800] : Colors.grey[50],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.03)),
        ),
        child: Column(
          children: [
            Icon(icon, color: brandBlue, size: 24),
            const SizedBox(height: 8),
            Text(title, style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(value, 
              style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w700), 
              maxLines: 1, 
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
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

  Future<void> _fetchAvailableRooms() async {
    setState(() => _isLoadingRooms = true);
    try {
      final response = await HotelApiService().getRooms(widget.hotel.id);
      
      if (response.isSuccess && response.data != null) {
        final rooms = response.data!
            .where((r) => r['status'] == 'published')
            .map((data) => Room.fromFirestore(FakeDocumentSnapshot(data)))
            .toList();
            
        if (mounted) {
          setState(() {
            _availableRooms = rooms;
            _isLoadingRooms = false;

            if (_selectedRoom != null) {
              try {
                _selectedRoom = rooms.firstWhere((r) => r.id == _selectedRoom!.id);
              } catch (e) {
                _selectedRoom = rooms.isNotEmpty ? rooms.first : null;
              }
            } else if (rooms.isNotEmpty) {
              _selectedRoom = rooms.first;
              _adults = 1;
            }
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingRooms = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingRooms = false);
    }
  }

  void _pickDateRange() async {
    if (_selectedRoom == null) {
      setState(() => _errorMessage = "Please select a room type first.");
      return;
    }

    // Fetch physical rooms to calculate true dynamic capacity for maintenance blocks
    final response = await HotelApiService().getPhysicalRooms(
      hotelId: widget.hotel.id,
      roomTypeId: _selectedRoom!.id,
    );
    
    final physicalRooms = response.data ?? [];
    final int baseCapacity = physicalRooms.isNotEmpty ? physicalRooms.length : _selectedRoom!.numberOfRooms;

    // ✅ TRAFFIC LIGHTS & CAPACITY: Mathematically check if a day is taken or full
    bool isDateBlocked(DateTime day) {
      final normalizedDay = DateTime(day.year, day.month, day.day);

      // 1. Calculate Maintenance Deductions dynamically
      int roomsInMaintenance = 0;
      for (var prData in physicalRooms) {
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
        final response = await HotelApiService().getHotelById(widget.hotel.id);
        if (response.isSuccess && response.data != null) {
          final data = response.data!;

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
    final bool isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
              padding: const EdgeInsets.symmetric(horizontal: 24),
              physics: const BouncingScrollPhysics(),
              children: [
                Text(context.tr('complete_booking') ?? 'Complete Your Booking',
                    style: GoogleFonts.poppins(
                        fontSize: 26,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w900,
                        color: textColor)),
                const SizedBox(height: 28),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInput(_nameController, "Full Name", Icons.person_rounded, theme),
                      const SizedBox(height: 16),
                      _buildInput(_phoneController, "Phone Number", Icons.phone_rounded, theme, isPhone: true),
                      const SizedBox(height: 32),
                      
                      if (widget.room == null) ...[
                        Text('Select Room Type',
                            style: GoogleFonts.poppins(
                                fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
                        const SizedBox(height: 12),
                        if (_isLoadingRooms)
                          const Center(child: CircularProgressIndicator(color: Color(0xFF0B65E3)))
                        else
                          DropdownButtonFormField<Room>(
                            value: _selectedRoom,
                            hint: Text('Choose a room type', style: GoogleFonts.poppins(color: Colors.grey[500])),
                            // Vibrant Blue Dropdown Arrow
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF0B65E3)),
                            decoration: _inputDeco(theme),
                            dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            items: _availableRooms.map((room) {
                              return DropdownMenuItem(
                                value: room,
                                child: Text('${room.roomTypeName} (\$${room.activePrice.toInt()})',
                                    style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600)),
                              );
                            }).toList(),
                            onChanged: (room) => setState(() => _selectedRoom = room),
                          ),
                        const SizedBox(height: 32),
                      ],
                      
                      Text('Booking Dates',
                          style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickDateRange,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                              color: isDark ? Colors.grey[800] : Colors.grey[100],
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: isDark ? Colors.white10 : Colors.transparent)),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey[900] : Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4)
                                    )
                                  ]
                                ),
                                // Vibrant Blue Calendar Icon inside the white circle
                                child: const Icon(Icons.calendar_month_rounded, color: Color(0xFF0B65E3), size: 20),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  _selectedDateRange == null
                                      ? 'Check-in — Check-out'
                                      : '${DateFormat('MMM d').format(_selectedDateRange!.start)}  —  ${DateFormat('MMM d').format(_selectedDateRange!.end)}',
                                  style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: _selectedDateRange == null ? Colors.grey[500] : textColor),
                                ),
                              )
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      
                      Text('Guests & Rooms',
                          style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey[800] : Colors.grey[100],
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: isDark ? Colors.white10 : Colors.transparent),
                        ),
                        child: Column(
                          children: [
                            _buildCounterRow('Adults', _adults, (val) => setState(() => _adults = val), _selectedRoom?.adults, theme),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Divider(color: isDark ? Colors.grey[700] : Colors.grey[300], height: 1),
                            ),
                            _buildCounterRow('Children', _children, (val) => setState(() => _children = val), _selectedRoom?.children, theme),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Divider(color: isDark ? Colors.grey[700] : Colors.grey[300], height: 1),
                            ),
                            _buildCounterRow('Rooms', _roomsCount, (val) => setState(() => _roomsCount = val), _selectedRoom?.numberOfRooms, theme),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      const Icon(Icons.error_rounded, color: Colors.redAccent, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(_errorMessage!,
                              style: GoogleFonts.poppins(
                                  color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13)))
                    ]),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isBooking ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0B65E3), // Exact Brand Blue
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      elevation: 6,
                      shadowColor: const Color(0xFF0B65E3).withOpacity(0.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: _isBooking
                        ? const SizedBox(
                            height: 24, width: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                        : Text(context.tr('confirm_booking') ?? 'Confirm Booking',
                            style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(ThemeData theme) {
    final bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3); // Exact Vibrant Blue

    return InputDecoration(
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none),
      // Blue Active/Focus Border
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: brandBlue, width: 2.0)), 
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      filled: true,
      fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
    );
  }

  Widget _buildInput(TextEditingController controller, String label, IconData icon, ThemeData theme, {bool isPhone = false}) {
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    const Color brandBlue = Color(0xFF0B65E3);

    return TextFormField(
      controller: controller,
      style: GoogleFonts.poppins(color: textColor, fontWeight: FontWeight.w600),
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      validator: (value) {
        if (value == null || value.trim().isEmpty) return 'Please enter your $label';
        return null;
      },
      decoration: _inputDeco(theme).copyWith(
        labelText: label,
        labelStyle: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w500),
        // Blue Icons for the inputs
        prefixIcon: Icon(icon, color: brandBlue), 
      ),
    );
  }

  Widget _buildCounterRow(String label, int value, ValueChanged<int> onChanged, int? max, ThemeData theme) {
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final bool isDark = theme.brightness == Brightness.dark;
    const Color brandBlue = Color(0xFF0B65E3);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: textColor)),
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[900] : Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))
              ]
            ),
            child: Row(
              children: [
                IconButton(
                  // Blue minus button when active
                  icon: Icon(Icons.remove_rounded, color: value > (label == 'Children' ? 0 : 1) ? brandBlue : Colors.grey[300]),
                  onPressed: value > (label == 'Children' ? 0 : 1) ? () => onChanged(value - 1) : null,
                ),
                SizedBox(
                  width: 28,
                  child: Center(
                    child: Text('$value', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: textColor)),
                  ),
                ),
                IconButton(
                  // Blue plus button when active
                  icon: Icon(Icons.add_rounded, color: (max == null || value < max) ? brandBlue : Colors.grey[300]),
                  onPressed: (max == null || value < max) ? () => onChanged(value + 1) : null,
                ),
              ],
            ),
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
    final Color textColor = widget.theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? widget.theme.cardColor : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                )
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              "How was your stay?",
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (index) => GestureDetector(
                onTap: () => setState(() => _rating = index + 1.0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: AnimatedScale(
                    scale: index < _rating ? 1.15 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      index < _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: index < _rating ? Colors.amber[500] : Colors.grey[300],
                      size: 42, // Extra large for a premium tap target
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _commentController,
            maxLines: 4,
            style: GoogleFonts.poppins(color: textColor, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Share your experience...',
              hintStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[500]),
              filled: true,
              fillColor: isDark ? Colors.grey[800] : Colors.grey[50],
              contentPadding: const EdgeInsets.all(20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20), // Deep rounded inputs
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(
                  color: isDark ? Colors.white24 : Colors.black12,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _postReview,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B65E3), // Exact Brand Blue
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: const Color(0xFF0B65E3).withOpacity(0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      "Submit Review",
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
            ),
          ),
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
    final Color brandBlue = const Color(0xFF0B65E3); // Exact Vibrant Blue

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Hotel Policies & Logistics",
          style: GoogleFonts.poppins(
            fontSize: 20,
            letterSpacing: -0.5,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
        const SizedBox(height: 20),

        // --- MODERN AIRLINE BOARDING PASS STYLE TIMELINE ---
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[800] : Colors.grey[100],
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTimeChip("Check-In", widget.hotel.checkInTime, Icons.flight_land_rounded, isDark, brandBlue: brandBlue),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      Container(width: 6, height: 6, decoration: BoxDecoration(color: brandBlue, shape: BoxShape.circle)),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Flex(
                              direction: Axis.horizontal,
                              mainAxisSize: MainAxisSize.max,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(
                                (constraints.constrainWidth() / 8).floor(),
                                (index) => SizedBox(
                                  width: 4, height: 1.5,
                                  child: DecoratedBox(decoration: BoxDecoration(color: brandBlue.withOpacity(0.4))),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Container(width: 6, height: 6, decoration: BoxDecoration(color: brandBlue, shape: BoxShape.circle)),
                    ],
                  ),
                ),
              ),
              _buildTimeChip("Check-Out", widget.hotel.checkOutTime, Icons.flight_takeoff_rounded, isDark, isEnd: true, brandBlue: brandBlue),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // --- FLOATING POLICY CARDS ---
        _buildPolicyCard(
          title: "Cancellation Policy",
          content: widget.hotel.cancellationPolicy,
          icon: Icons.event_busy_rounded,
          isExpanded: _isCancellationExpanded,
          onToggle: () => setState(() => _isCancellationExpanded = !_isCancellationExpanded),
          isDark: isDark,
          textColor: textColor,
          brandBlue: brandBlue,
        ),
        const SizedBox(height: 16),

        _buildPolicyCard(
          title: "Refund & Dispute Policy",
          content: widget.hotel.refundPolicy,
          icon: Icons.shield_rounded,
          isExpanded: _isRefundExpanded,
          onToggle: () => setState(() => _isRefundExpanded = !_isRefundExpanded),
          isDark: isDark,
          textColor: textColor,
          brandBlue: brandBlue,
        ),
        
        // --- ACCEPTED PAYMENT METHODS ---
        if (widget.hotel.paymentMethods.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            "Payment Methods",
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: widget.hotel.paymentMethods.map((method) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: brandBlue.withOpacity(0.06), // Soft blue tint
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: brandBlue.withOpacity(0.2), // Blue border
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.credit_card_rounded, size: 16, color: brandBlue),
                    const SizedBox(width: 8),
                    Text(
                      method,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: brandBlue, // Blue text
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

  Widget _buildTimeChip(String title, String time, IconData icon, bool isDark, {bool isEnd = false, required Color brandBlue}) {
    return Column(
      crossAxisAlignment: isEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isEnd) ...[
              Icon(icon, color: brandBlue, size: 16), // Blue Icon
              const SizedBox(width: 6),
            ],
            Text(
              title,
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w600),
            ),
            if (isEnd) ...[
              const SizedBox(width: 6),
              Icon(icon, color: brandBlue, size: 16), // Blue Icon
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          time,
          style: GoogleFonts.poppins(
            fontSize: 18,
            letterSpacing: -0.5,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : Colors.black
          ),
        ),
      ],
    );
  }

  Widget _buildPolicyCard({
    required String title,
    required String content,
    required IconData icon,
    required bool isExpanded,
    required VoidCallback onToggle,
    required bool isDark,
    required Color textColor,
    required Color brandBlue,
  }) {
    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutQuart,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? widget.theme.cardColor : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
          ),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 20,
                offset: const Offset(0, 8),
              )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: brandBlue.withOpacity(0.12), // Subtle Blue Background
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: brandBlue, size: 20), // Vibrant Blue Icon
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
                Icon(
                  isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: brandBlue, // Make the arrow blue too to indicate it's tappable
                ),
              ],
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: Text(
                  content,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    height: 1.6,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ),
              crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 300),
              sizeCurve: Curves.easeOutQuart,
            ),
          ],
        ),
      ),
    );
  }
}
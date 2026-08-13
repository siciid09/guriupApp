import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

// --- YOUR EXISTING IMPORTS ---
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/auth/screens/signup.dart';

class DiscoverReelsScreen extends StatefulWidget {
  const DiscoverReelsScreen({super.key});

  @override
  State<DiscoverReelsScreen> createState() => _DiscoverReelsScreenState();
}

class _DiscoverReelsScreenState extends State<DiscoverReelsScreen> {
  int _currentTab = 0; // 0 = Properties, 1 = Hotels
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isLight
          ? SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: theme.scaffoldBackgroundColor,
            )
          : SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: theme.scaffoldBackgroundColor,
            ),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          children: [
            // 1. FULLSCREEN VERTICAL REEL FEED
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: _currentTab == 0
                  ? _buildPropertyReelsFeed()
                  : _buildHotelReelsFeed(),
            ),

            // 2. LUXURY TOP HEADER (Theme-Aware Glassmorphism)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 10,
                  bottom: 20,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isLight
                        ? [
                            Colors.white.withOpacity(0.9),
                            Colors.white.withOpacity(0.5),
                            Colors.transparent,
                          ]
                        : [
                            Colors.black.withOpacity(0.9),
                            Colors.black.withOpacity(0.5),
                            Colors.transparent,
                          ],
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      context.tr('discover') ?? "Discover",
                      style: GoogleFonts.poppins(
                        color: isLight ? Colors.black87 : Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildTabButton(
                            context.tr('properties_tab') ?? "Properties", 0, isLight, theme),
                        const SizedBox(width: 30),
                        _buildTabButton(
                            context.tr('hotels_tab') ?? "Hotels", 1, isLight, theme),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(String title, int index, bool isLight, ThemeData theme) {
    final isActive = _currentTab == index;
    final activeColor = isLight ? Colors.black : Colors.white;
    final inactiveColor = isLight ? Colors.black45 : Colors.white60;

    return GestureDetector(
      onTap: () => setState(() => _currentTab = index),
      child: Column(
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              color: isActive ? activeColor : inactiveColor,
              fontSize: 15,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            height: 3,
            width: isActive ? 24 : 0,
            decoration: BoxDecoration(
              color: isActive ? theme.primaryColor : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                if (isActive)
                  BoxShadow(
                    color: theme.primaryColor.withOpacity(0.4),
                    blurRadius: 6,
                    spreadRadius: 1,
                  )
              ],
            ),
          )
        ],
      ),
    );
  }

  // --- FEED BUILDERS ---
  Widget _buildPropertyReelsFeed() {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('property')
          .where('hasVideo', isEqualTo: true)
          .where('isArchived', isEqualTo: false)
          .where('status', isEqualTo: 'available')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
              child: CircularProgressIndicator(color: Theme.of(context).primaryColor));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState("No property tours available yet.");
        }

        final properties = snapshot.data!.docs
            .map((doc) => Property.fromFirestore(doc))
            .where((p) => p.videoUrl?.isNotEmpty == true)
            .toList();

        if (properties.isEmpty) return _buildEmptyState("No video tours available.");

        return PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: properties.length,
          itemBuilder: (context, index) {
            return ReelCard(
              isProperty: true,
              itemData: properties[index],
            );
          },
        );
      },
    );
  }

  Widget _buildHotelReelsFeed() {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('hotels')
          .where('hasVideo', isEqualTo: true)
          .where('isArchived', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
              child: CircularProgressIndicator(color: Theme.of(context).primaryColor));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState("No hotel tours available yet.");
        }

        final hotels = snapshot.data!.docs
            .map((doc) => Hotel.fromFirestore(doc))
            .where((h) => h.videoUrl?.isNotEmpty == true)
            .toList();

        if (hotels.isEmpty) return _buildEmptyState("No hotel tours available.");

        return PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: hotels.length,
          itemBuilder: (context, index) {
            return ReelCard(
              isProperty: false,
              itemData: hotels[index],
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState(String message) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.video_library_outlined, 
            color: isLight ? Colors.black12 : Colors.white24, 
            size: 64
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: GoogleFonts.poppins(
              color: isLight ? Colors.black54 : Colors.white60, 
              fontSize: 15
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// INDIVIDUAL REEL CARD
// ============================================================================
class ReelCard extends StatefulWidget {
  final bool isProperty;
  final dynamic itemData;

  const ReelCard({
    super.key,
    required this.isProperty,
    required this.itemData,
  });

  @override
  State<ReelCard> createState() => _ReelCardState();
}

class _ReelCardState extends State<ReelCard> {
  VideoPlayerController? _controller;
  bool _isPlaying = true;
  bool _isInitialized = false;
  bool _hasLoggedView = false;
  DateTime _startTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  void _initializeVideo() {
    final String videoUrl = widget.isProperty
        ? (widget.itemData as Property).videoUrl!
        : (widget.itemData as Hotel).videoUrl!;

    _controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
          _controller!.setLooping(true);
          _controller!.play();
          _logPrivateView();
        }
      });
  }

  @override
  void dispose() {
    _logWatchTime();
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    setState(() {
      if (_isPlaying) {
        _controller!.pause();
      } else {
        _controller!.play();
      }
      _isPlaying = !_isPlaying;
    });
  }

  // --- PRIVATE ANALYTICS TRACKING ---
  void _logPrivateView() {
    if (_hasLoggedView) return;
    _hasLoggedView = true;
    _startTime = DateTime.now();

    final String id = widget.isProperty
        ? (widget.itemData as Property).id
        : (widget.itemData as Hotel).id;
    final String ownerId = widget.isProperty
        ? (widget.itemData as Property).agentId
        : (widget.itemData as Hotel).hotelAdminId;

    FirebaseFirestore.instance.collection('analytics_views').add({
      'listingId': id,
      'listingType': widget.isProperty ? 'property_reel' : 'hotel_reel',
      'type': 'view_reel',
      'agentId': ownerId,
      'timestamp': FieldValue.serverTimestamp(),
    });

    final docRef = FirebaseFirestore.instance
        .collection(widget.isProperty ? 'property' : 'hotels')
        .doc(id);
    docRef.update({'videoViews': FieldValue.increment(1)}).catchError((_) {});
  }

  void _logWatchTime() {
    if (!_hasLoggedView) return;
    final int watchSeconds = DateTime.now().difference(_startTime).inSeconds;
    if (watchSeconds < 2) return; 

    final String id = widget.isProperty
        ? (widget.itemData as Property).id
        : (widget.itemData as Hotel).id;
    final String ownerId = widget.isProperty
        ? (widget.itemData as Property).agentId
        : (widget.itemData as Hotel).hotelAdminId;

    FirebaseFirestore.instance.collection('analytics_views').add({
      'listingId': id,
      'listingType': widget.isProperty ? 'property_reel' : 'hotel_reel',
      'type': 'watch_time',
      'durationSeconds': watchSeconds,
      'agentId': ownerId,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  void _logPrivateAction(String action) {
    final String id = widget.isProperty
        ? (widget.itemData as Property).id
        : (widget.itemData as Hotel).id;
    final String ownerId = widget.isProperty
        ? (widget.itemData as Property).agentId
        : (widget.itemData as Hotel).hotelAdminId;

    FirebaseFirestore.instance.collection('analytics_views').add({
      'listingId': id,
      'listingType': widget.isProperty ? 'property_reel' : 'hotel_reel',
      'type': 'click_$action',
      'agentId': ownerId,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  void _handleShare() {
    _logPrivateAction('share');
    final String id = widget.isProperty
        ? (widget.itemData as Property).id
        : (widget.itemData as Hotel).id;
    final String typePath = widget.isProperty ? 'properties' : 'hotels';
    final String title = widget.isProperty
        ? (widget.itemData as Property).title
        : (widget.itemData as Hotel).name;

    Share.share(
        'Experience this amazing space: https://guriup.com/$typePath/$id',
        subject: title);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;

    final String thumbnail = widget.isProperty
        ? ((widget.itemData as Property).images.isNotEmpty
            ? (widget.itemData as Property).images.first
            : '')
        : ((widget.itemData as Hotel).images.isNotEmpty
            ? (widget.itemData as Hotel).images.first
            : '');

    return GestureDetector(
      onTap: _togglePlay,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. VIDEO PLAYER OR THUMBNAIL PLACEHOLDER
          if (_isInitialized && _controller != null)
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              ),
            )
          else
            CachedNetworkImage(
              imageUrl: thumbnail,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(color: theme.colorScheme.surfaceVariant),
              errorWidget: (context, url, error) => Container(color: theme.scaffoldBackgroundColor),
            ),

          // 2. PAUSE ICON OVERLAY
          if (!_isPlaying && _isInitialized)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 80),
              ),
            ),

          // 3. BOTTOM GRADIENT FOR TEXT READABILITY (Theme Adaptive)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 400,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: isLight
                      ? [
                          Colors.white.withOpacity(0.95),
                          Colors.white.withOpacity(0.7),
                          Colors.transparent,
                        ]
                      : [
                          Colors.black.withOpacity(0.95),
                          Colors.black.withOpacity(0.7),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),

          // 4. RIGHT SIDE ACTIONS (Glassmorphism)
          Positioned(
            right: 16,
            bottom: 40,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildFavoriteButton(isLight, theme),
                const SizedBox(height: 24),
                _buildGlassAction(Icons.bookmark_border_rounded, "Save", () => _logPrivateAction('save'), isLight),
                const SizedBox(height: 24),
                _buildGlassAction(Icons.send_rounded, "Share", _handleShare, isLight),
                const SizedBox(height: 24),
                _buildGlassAction(Icons.more_vert_rounded, "More", () {}, isLight),
              ],
            ),
          ),

          // 5. BOTTOM LUXURY DETAILS OVERLAY
          Positioned(
            left: 16,
            right: 80,
            bottom: 40,
            child: widget.isProperty
                ? _buildPropertyDetails(isLight, theme)
                : _buildHotelDetails(isLight, theme),
          ),
        ],
      ),
    );
  }

  // --- FAVORITE BUTTON COMPONENT ---
  Widget _buildFavoriteButton(bool isLight, ThemeData theme) {
    final String id = widget.isProperty
        ? (widget.itemData as Property).id
        : (widget.itemData as Hotel).id;

    return Consumer<FavoriteProvider>(
      builder: (context, favoriteProvider, child) {
        final isFavorited = widget.isProperty
            ? favoriteProvider.isFavorited(id)
            : favoriteProvider.isHotelFavorited(id);

        return _buildGlassAction(
          isFavorited ? Icons.favorite : Icons.favorite_border_rounded,
          "Favorite",
          () {
            final user = FirebaseAuth.instance.currentUser;
            if (user == null) {
              _showGuestLoginSheet(context);
            } else {
              if (widget.isProperty) {
                favoriteProvider.toggleFavorite(id);
              } else {
                favoriteProvider.toggleHotelFavorite(id);
              }
              _logPrivateAction('favorite');
            }
          },
          isLight,
          iconColor: isFavorited ? Colors.redAccent : (isLight ? Colors.black87 : Colors.white),
        );
      },
    );
  }

  // --- RIGHT ACTION BUTTONS (Adaptive Glassmorphism) ---
  Widget _buildGlassAction(IconData icon, String label, VoidCallback onTap, bool isLight,
      {Color? iconColor}) {
    final defaultIconColor = isLight ? Colors.black87 : Colors.white;
    final textColor = isLight ? Colors.black87 : Colors.white;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isLight ? Colors.black.withOpacity(0.05) : Colors.white.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: isLight ? Colors.black12 : Colors.white30, width: 0.5),
                ),
                child: Icon(icon, color: iconColor ?? defaultIconColor, size: 26),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --- PROPERTY UI ---
  Widget _buildPropertyDetails(bool isLight, ThemeData theme) {
    final Property property = widget.itemData as Property;
    final bool isPro = property.isPro;
    final textColor = isLight ? Colors.black87 : Colors.white;
    final subTextColor = isLight ? Colors.black54 : Colors.white70;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: property.isForSale
                    ? (isLight ? Colors.black : Colors.white)
                    : theme.primaryColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                property.isForSale ? "FOR SALE" : "FOR RENT",
                style: GoogleFonts.poppins(
                    color: property.isForSale 
                        ? (isLight ? Colors.white : Colors.black) 
                        : Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1),
              ),
            ),
            const SizedBox(width: 8),
            if (isPro)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade600,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.white, size: 10),
                    const SizedBox(width: 4),
                    Text(
                      "PREMIUM",
                      style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          property.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.2),
        ),
        const SizedBox(height: 6),
        Text(
          property.displayPrice,
          style: GoogleFonts.poppins(
              color: theme.primaryColor, fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.location_on_rounded, color: subTextColor, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text("${property.area}, ${property.city}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      color: subTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          "${property.bedrooms} Bed • ${property.bathrooms} Bath • ${property.size}m²",
          style: GoogleFonts.poppins(
              color: textColor, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            CircleAvatar(
                radius: 14,
                backgroundColor: isLight ? Colors.black12 : Colors.white24,
                backgroundImage: (property.agentPhoto != null &&
                        property.agentPhoto!.isNotEmpty)
                    ? CachedNetworkImageProvider(property.agentPhoto!)
                    : null,
                child: (property.agentPhoto == null ||
                        property.agentPhoto!.isEmpty)
                    ? Icon(Icons.person, size: 16, color: subTextColor)
                    : null),
            const SizedBox(width: 10),
            Text(property.agentName,
                style: GoogleFonts.poppins(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const SizedBox(width: 4),
            if (isPro) Icon(Icons.verified, color: theme.primaryColor, size: 16),
          ],
        ),
        const SizedBox(height: 20),
        _buildActionButton(property.isForSale ? "View to Buy" : "View to Rent", () {
          _controller?.pause();
          _logPrivateAction('view_details');
          Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => PropertyDetailScreen(property: property)))
              .then((_) {
            _controller?.play(); 
          });
        }, theme),
      ],
    );
  }

  // --- HOTEL UI ---
  Widget _buildHotelDetails(bool isLight, ThemeData theme) {
    final Hotel hotel = widget.itemData as Hotel;
    final bool isPro = hotel.isPro;
    final textColor = isLight ? Colors.black87 : Colors.white;
    final subTextColor = isLight ? Colors.black54 : Colors.white70;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                  color: isLight ? Colors.black12 : Colors.white24,
                  borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                  const SizedBox(width: 4),
                  Text(hotel.rating.toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                          color: textColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            if (isPro) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                    color: Colors.amber.shade600,
                    borderRadius: BorderRadius.circular(8)),
                child: Text("VERIFIED",
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1)),
              ),
            ]
          ],
        ),
        const SizedBox(height: 12),
        Text(
          hotel.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.2),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(hotel.displayPrice.replaceAll('/ night', ''),
                style: GoogleFonts.poppins(
                    color: theme.primaryColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            Text(" / night",
                style: GoogleFonts.poppins(
                    color: subTextColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.location_on_rounded, color: subTextColor, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text("${hotel.area}, ${hotel.city}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      color: subTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          hotel.amenities.activeAmenities.take(3).join(' • '), 
          style: GoogleFonts.poppins(
              color: textColor, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _buildActionButton("Book Now", () {
          _controller?.pause();
          _logPrivateAction('book_now');
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => HotelDetailScreen(hotel: hotel))).then((_) {
            _controller?.play();
          });
        }, theme),
      ],
    );
  }

  // --- SOLID BRAND BUTTON ---
  Widget _buildActionButton(String text, VoidCallback onTap, ThemeData theme) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: onTap,
        child: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // --- AUTH POPUP ---
  void _showGuestLoginSheet(BuildContext context) {
    final theme = Theme.of(context);
    _controller?.pause(); 

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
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
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Icon(Icons.lock_outline_rounded,
                size: 50, color: theme.primaryColor),
            const SizedBox(height: 16),
            Text("Login Required",
                style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color)),
            const SizedBox(height: 8),
            Text("Sign in to interact with this video tour.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: theme.textTheme.bodyMedium?.color)),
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
                child: Text("Login / Sign Up",
                    style: GoogleFonts.poppins(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("Cancel",
                  style: GoogleFonts.poppins(color: Colors.grey)),
            )
          ],
        ),
      ),
    ).then((_) {
      _controller?.play();
    });
  }
}
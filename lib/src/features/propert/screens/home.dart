// lib/src/features/propert/screens/home.dart
import 'package:guriup/src/core/language_provider.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Needed for Status Bar color controls
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/newdash/videos.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/profile/agent.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
//import 'package:guriup/src/features/propert/screens/videos.dart';
//import 'package:guriup/src/features/propert/screens/viewall.dart';
import 'package:guriup/src/features/widgets/viewall.dart';
//import 'package:guriup/src/core/localization/language_provider.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:guriup/src/features/widgets/property_card.dart';
import 'package:guriup/src/features/widgets/latest_property_card.dart'; // ✅ ADDED THE NEW CARD IMPORT
// --- IMPORTS ---
import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';
import 'package:guriup/src/features/propert/screens/notify.dart';
import 'package:guriup/src/features/propert/screens/search_screen.dart'; // Added Search Screen Import
import 'package:guriup/src/features/widgets/property_card.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';
import 'package:guriup/src/features/widgets/filter_sheet.dart';
//import 'package:guriup/src/features/profile/agents/profile.dart';

// --- TRUNCATION HELPER ---
String formatCityDisplay(String name) {
  if (name.length > 12) {
    return "${name.substring(0, 12)}...";
  }
  return name;
}

class Home2 extends StatefulWidget {
  const Home2({super.key});

  @override
  State<Home2> createState() => Home2State();
}

class Home2State extends State<Home2>
    with AutomaticKeepAliveClientMixin<Home2> {
  final ScrollController _scrollController = ScrollController();
  final PageController _slideshowController = PageController();
  Timer? _slideshowTimer;

  // State
  LocationResult? _selectedLocation;
  List<Property> _latestProperties = [];
  DocumentSnapshot? _lastDocument;
  bool _isLoadingMore = false;
  bool _hasMoreProperties = true;
  bool _isFirstLoad = true;

  final int _initialLimit = 4;
  final int _loadMoreLimit = 4;

  // ✅ Cached futures — built once, reused on every rebuild to avoid re-fetching
  Future<List<Property>>? _slideshowFuture;
  Future<List<Property>>? _featuredFuture;
  Future<List<Map<String, dynamic>>>? _agentsFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetchLatestProperties();
    _startSlideshowTimer();
    _buildCachedStreams(); // ✅ Build streams once here
  }

  void _buildCachedStreams({LocationResult? location}) {
    final loc = location ?? _selectedLocation;
    // ✅ Call the new ApiService instead of Firestore
    _slideshowFuture = ApiService.getProperties(city: loc?.city, limit: 10);
    _featuredFuture = ApiService.getProperties(city: loc?.city, limit: 10);
    _agentsFuture = ApiService.getAgents(limit: 20);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _slideshowController.dispose();
    _slideshowTimer?.cancel();
    super.dispose();
  }

  void _startSlideshowTimer() {
    _slideshowTimer?.cancel();
    _slideshowTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_slideshowController.hasClients &&
          _slideshowController.page != null) {
        int currentPage = _slideshowController.page!.round();

        if (!_slideshowController.position.hasContentDimensions) return;

        // --- FIX: PREVENT INFINITE SCROLL CRASH ---
        // Safely loop back to the beginning when reaching the end of the items
        bool isAtEnd = _slideshowController.position.pixels >=
            _slideshowController.position.maxScrollExtent - 10;

        if (isAtEnd) {
          _slideshowController.jumpToPage(0); // Rewind instantly
        } else {
          _slideshowController.animateToPage(
            currentPage + 1,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      }
    });
  }

  Future<void> _openLocationSelector() async {
    final LocationResult? result = await LocationSelectorSheet.show(context);
    if (result != null) {
      setState(() {
        _selectedLocation = result;
        _buildCachedStreams(
            location: result); // ✅ Rebuild streams for new location
      });
      _fetchLatestProperties(loadMore: false);
    }
  }

  Future<void> _fetchLatestProperties({bool loadMore = false}) async {
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      if (!loadMore) {
        _isFirstLoad = true;
        _latestProperties = [];
      }
    });

    try {
      final int targetLimit = loadMore ? _latestProperties.length + _loadMoreLimit : _initialLimit;
      
      // ✅ Fetch from ApiService instead of Firestore
      final fetchedProperties = await ApiService.getProperties(
        city: _selectedLocation?.city,
        limit: targetLimit,
      );

      if (mounted) {
        setState(() {
          _latestProperties = fetchedProperties;
          _hasMoreProperties = fetchedProperties.length >= targetLimit;
        });
      }
    } catch (e) {
      debugPrint("Error fetching latest properties: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
          _isFirstLoad = false;
        });
      }
    }
  }

  Future<void> _launchWhatsApp() async {
    String phoneNumber = "+252653227084"; // Fallback
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('appConfig')
          .get();
      if (doc.exists) phoneNumber = doc.data()?['supportPhone'] ?? phoneNumber;
    } catch (e) {}

    const String message = "Hello GuriUp Support, I need assistance.";
    final Uri whatsappUri = Uri.parse(
      "https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}",
    );
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    }
  }

  // Helper to Navigate to ViewAll Screen with Intent
  void _navigateToViewAll({required String mode, required String title}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ViewAllScreen(initialMode: mode, pageTitle: title),
      ),
    );
  }

  // Helper to Navigate to Search with Intent
  void _navigateToSearch({String mode = 'default'}) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SearchScreen(initialMode: mode)),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? Colors.black
        : const Color(0xFFF2F4F7); // Sleek 85% modern off-white

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: theme.primaryColor,
        statusBarIconBrightness:
            Brightness.light, // White battery/wifi icons (Android)
        statusBarBrightness: Brightness.dark, // White text/icons (iOS)
      ),
      child: Scaffold(
        backgroundColor: bgColor,
        floatingActionButton: FloatingActionButton(
          onPressed: _launchWhatsApp,
          backgroundColor: Colors.green,
          tooltip: 'Contact Support',
          child: const Icon(Icons.support_agent_rounded, color: Colors.white),
        ),
        // Set top: false so the blue app bar bleeds into the mobile status bar seamlessly
        body: SafeArea(
          top: false,
          bottom: false,
          child: RefreshIndicator(
            color: theme.primaryColor,
            onRefresh: () async {
              setState(() {});
              await _fetchLatestProperties(loadMore: false);
            },
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // 2. THE STICKY TOP NAV
                SliverAppBar(
                  pinned: true,
                  floating: false,
                  elevation: 0,
                  backgroundColor: theme.primaryColor,
                  toolbarHeight:
                      65, // ✅ Reduced height to make the header sleeker
                  titleSpacing: 0,
                  systemOverlayStyle: SystemUiOverlayStyle(
                    statusBarColor: theme.primaryColor,
                    statusBarIconBrightness:
                        Brightness.light, // White battery/wifi icons (Android)
                    statusBarBrightness:
                        Brightness.dark, // White text/icons (iOS)
                  ),
                  title: _buildTopNavContent(theme, isDark),
                ),

                // 3. THE SCROLLING SEARCH BAR
                SliverToBoxAdapter(
                  child: _buildScrollingSearchBar(theme, bgColor, isDark),
                ),

                // 4. THE SLIDESHOW
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                _buildSlideshow(theme),

                // 5. FEATURED PROPERTIES
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
                _buildSectionHeaderSliver(
                  context.tr('premium_partner_ads') ?? 'Featured Properties',
                  onViewAll: () {
                    // ✅ FORCED NAVIGATION
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ViewAllScreen(
                          initialMode: 'featured',
                          pageTitle: 'Featured Properties',
                        ),
                      ),
                    );
                  },
                ),
                _buildFeaturedPropertiesSliver(theme),

                // 6. VERIFIED AGENTS
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                _buildSectionHeaderSliver(
                  context.tr('verified_agents') ?? 'Verified Agents',
                  onViewAll: () {
                    // ✅ FORCED NAVIGATION FOR AGENTS
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ViewAllScreen(
                          initialMode: 'agents',
                          pageTitle: 'Verified Agents',
                        ),
                      ),
                    );
                  },
                ),
                _buildVerifiedAgentsList(theme),

                // 7. LATEST PROPERTIES
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                _buildSectionHeaderSliver(
                  context.tr('latest_properties') ?? 'Latest Properties',
                  onViewAll: () {
                    // ✅ FORCED NAVIGATION
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ViewAllScreen(
                          initialMode: 'latest',
                          pageTitle: 'Latest Properties',
                        ),
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                _buildLatestPropertyListSliver(theme),
                _buildLoadMoreButtonSliver(theme), // ✅ ADDED THIS LINE

                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 100 + MediaQuery.of(context).padding.bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ======================================================================
  // 1. PINNED TOP NAV CONTENT
  // ======================================================================

  Widget _buildTopNavContent(ThemeData theme, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: MediaQuery.of(context).padding.top + 5,
      ), // ✅ Moved items up by 11 pixels
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Transform.translate(
            offset: const Offset(0, -8),
            child: GestureDetector(
              onTap: _openLocationSelector,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('location_label') ?? 'Location',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _selectedLocation?.district ??
                            _selectedLocation?.city ??
                            context.tr('all_locations') ??
                            'All Locations',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -8),
            child: Row(
              children: [
                _PulsingVideoIcon(
                    isDark: isDark), // ✅ ADDED: Pulsing Video Icon
                const SizedBox(width: 12),
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, child) {
                    return Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.1)
                            : Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: Icon(
                          themeProvider.themeMode == ThemeMode.dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () {
                          themeProvider.toggleTheme(
                            themeProvider.themeMode != ThemeMode.dark,
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(width: 12),
                Consumer<NotificationProvider>(
                  builder: (context, notificationProvider, child) {
                    return Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.1)
                            : Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Stack(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.notifications_none,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const NotificationsScreen(),
                                ),
                              );
                            },
                          ),
                          if (notificationProvider.unreadCount > 0)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${notificationProvider.unreadCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================================
  // 2. SCROLLING SEARCH BAR
  // ======================================================================
  Widget _buildScrollingSearchBar(ThemeData theme, Color bgColor, bool isDark) {
    return Container(
      color: bgColor,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          20,
          5,
          20,
          25,
        ), // ✅ Pulled search bar up closer to the nav
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius: const BorderRadius.only(
            bottomRight: Radius.circular(50),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: _navigateToSearch, // Directly pushes search screen
                child: Container(
                  height: 55,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: Colors.grey[500]),
                      const SizedBox(width: 12),
                      Text(
                        context.tr('search_placeholder') ??
                            'Search properties...',
                        style: GoogleFonts.poppins(
                          color: Colors.grey[500],
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _navigateToSearch, // Go to search screen even for filters
              child: Container(
                height: 55,
                width: 55,
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                  ],
                ),
                child: Icon(Icons.tune_rounded, color: theme.primaryColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================================================================
  // 3. SLIDESHOW
  // ======================================================================
  Widget _buildSlideshow(ThemeData theme) {
    return SliverToBoxAdapter(
      child: FutureBuilder<List<Property>>(
        future: _slideshowFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const SizedBox.shrink();
          }

          final properties = snapshot.data!
              .where(
                (prop) =>
                    prop.status.toLowerCase() != 'sold' && !prop.isArchived,
              )
              .take(5)
              .toList();

          if (properties.isEmpty) return const SizedBox.shrink();

          return Column(
            children: [
              SizedBox(
                height: 140, // Reduced by 30% for a sleeker look
                child: PageView.builder(
                  controller: _slideshowController,
                  itemCount: properties
                      .length, // <-- FIX: Prevents SmoothPageIndicator out-of-bounds crash
                  itemBuilder: (context, index) {
                    final prop = properties[index];
                    // Translation Helpers
                    final translatedType =
                        context.tr(prop.type.toLowerCase()) ?? prop.type;
                    final displayMo = context.tr('mo') ?? 'mo';
                    final translatedPrice = prop.displayPrice.replaceAll(
                      '/mo',
                      '/$displayMo',
                    );

                    return AnimatedBuilder(
                      animation: _slideshowController,
                      builder: (context, child) {
                        double value = 1.0;
                        if (_slideshowController.position.haveDimensions) {
                          value = _slideshowController.page! - index;
                          // Creates a beautiful parallax scaling effect during swipe
                          value = (1 - (value.abs() * 0.15)).clamp(0.85, 1.0);
                        }
                        return Transform.scale(scale: value, child: child);
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior
                            .opaque, // Ensures anywhere clicked opens fast instantly
                        onTap: () {
                          // Direct push bypasses named route errors
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  PropertyDetailScreen(property: prop),
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            image: DecorationImage(
                              image: CachedNetworkImageProvider(
                                prop.images.isNotEmpty ? prop.images.first : '',
                                maxWidth:
                                    400, // ✅ FIXED: Compresses RAM footprint for the slideshow
                              ),
                              fit: BoxFit.cover,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          // Dark Gradient overlay for text readability
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.8),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                            padding: const EdgeInsets.all(16),
                            alignment: Alignment.bottomLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.primaryColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    translatedType.toUpperCase(),
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  prop.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  translatedPrice,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white70,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SmoothPageIndicator(
                controller: _slideshowController,
                count: properties.length,
                effect: ExpandingDotsEffect(
                  dotHeight: 6,
                  dotWidth: 6,
                  activeDotColor: theme.primaryColor,
                  dotColor: Colors.grey[300]!,
                  expansionFactor: 3,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ======================================================================
  // 4. FEATURED PROPERTIES
  // ======================================================================
  Widget _buildFeaturedPropertiesSliver(ThemeData theme) {
    return SliverToBoxAdapter(
      child: FutureBuilder<List<Property>>(
        future: _featuredFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 250,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const SizedBox.shrink();
          }

          final featuredProperties = snapshot.data!
              .where(
                (prop) =>
                    prop.status.toLowerCase() != 'sold' && !prop.isArchived,
              )
              .take(5)
              .toList();

          if (featuredProperties.isEmpty) return const SizedBox.shrink();

          return SizedBox(
            height: 300, // ✅ Shorter height for the new compact cards
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(left: 20),
              itemCount: featuredProperties.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: SizedBox(
                    // ✅ 40% width fits 2 cards + ~10% of the 3rd card to indicate scrollability
                    width: MediaQuery.of(context).size.width * 0.40,
                    child: PropertyCard(property: featuredProperties[index]),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ======================================================================
  // 5. VERIFIED AGENTS SECTION
  // ======================================================================
  Widget _buildVerifiedAgentsList(ThemeData theme) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 160,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          // ✅ Uses cached future — does not re-fire on every rebuild
          future: _agentsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const SizedBox.shrink();
            }

            // Look for agentVerified == true OR planTier != 'free' OR isVerified == true
            final agents = snapshot.data!
                .where((d) {
                  final isVer =
                      d['agentVerified'] == true || d['isVerified'] == true;
                  final plan =
                      d['planTier']?.toString().toLowerCase() ?? 'free';
                  return isVer || plan != 'free'; // ✅ Unified multi-tier check
                })
                .take(6)
                .toList();

            if (agents.isEmpty) return const SizedBox.shrink();

            return ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(left: 20),
              itemCount: agents.length,
              itemBuilder: (context, index) {
                final data = agents[index];
                return _buildAgentCard(data, theme);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildAgentCard(Map<String, dynamic> data, ThemeData theme) {
    final propertiesText = context.tr('properties') ?? 'Properties';

    return GestureDetector(
      onTap: () {
        if (data['userid'] != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AgentProfileScreen(agentId: data['userid']),
            ),
          );
        }
      },
      child: Container(
        width: 135,
        margin: const EdgeInsets.only(right: 16, bottom: 8, top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: theme.brightness == Brightness.dark
              ? Border.all(color: Colors.white10)
              : Border.all(color: Colors.grey.withOpacity(0.08)),
          boxShadow: [
            if (theme.brightness == Brightness.light)
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.primaryColor.withOpacity(0.2),
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundImage: CachedNetworkImageProvider(
                      data['profileImageUrl'] ?? '',
                    ),
                    backgroundColor: theme.primaryColor.withOpacity(0.1),
                    child: data['profileImageUrl'] == null ||
                            data['profileImageUrl'].isEmpty
                        ? Icon(Icons.person, color: theme.primaryColor)
                        : null,
                  ),
                ),
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(2),
                    child: const Icon(
                      Icons.verified,
                      color: Colors.blue,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              data['agencyName'] ?? data['name'] ?? 'Agent',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            // --- FIX: N+1 BILLING TRAP REMOVED ---
            // Relying on the static document field to save thousands of aggregate reads.
            Text(
              "${data['totalListings'] ?? 0} $propertiesText",
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.grey[500],
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ======================================================================
  // 6. LATEST PROPERTIES SECTION & HEADERS
  // ======================================================================

  // Header now accepts an optional 'onViewAll' to render the button
  SliverToBoxAdapter _buildSectionHeaderSliver(
    String title, {
    VoidCallback? onViewAll,
  }) {
    final theme = Theme.of(context);
    final viewAllText = context.tr('view_all') ?? 'View All';

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            20.0, 0.0, 20.0, 8.0), // Reduced vertical spacing
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                textStyle: theme.textTheme.headlineSmall,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            if (onViewAll != null)
              TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(50, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  viewAllText,
                  style: GoogleFonts.poppins(
                    color: theme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLatestPropertyListSliver(ThemeData theme) {
    if (_isFirstLoad) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.65, // Tall enough to fit the content
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => const SkeletonPropertyCard(),
            childCount: 4,
          ),
        ),
      );
    }

    if (_latestProperties.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 32.0, vertical: 40.0),
            child: Text(
              context.tr('no_properties_found_yet') ?? 'No properties found.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio:
              0.65, // Dynamically calculates height based on width
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          return Container(
            key: ValueKey(_latestProperties[index].id),
            decoration: BoxDecoration(
              boxShadow: [
                if (theme.brightness == Brightness.light)
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
              ],
            ),
            // ✅ NOW IN A GRID!
            child: LatestPropertyCard(property: _latestProperties[index]),
          );
        }, childCount: _latestProperties.length),
      ),
    );
  }

  // ✅ ADDED: Moved the load more button out of the grid so it stays full-width
  Widget _buildLoadMoreButtonSliver(ThemeData theme) {
    if (_isFirstLoad || _latestProperties.isEmpty || !_hasMoreProperties) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    if (_isLoadingMore) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 30.0),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: OutlinedButton(
          onPressed: () => _fetchLatestProperties(loadMore: true),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            side: BorderSide(color: theme.primaryColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            context.tr('load_more') ?? 'Load More',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

// --- FIXED SKELETON LOADER CLASS ---
class SkeletonPropertyCard extends StatefulWidget {
  const SkeletonPropertyCard({super.key});
  @override
  State<SkeletonPropertyCard> createState() => _SkeletonPropertyCardState();
}

class _SkeletonPropertyCardState extends State<SkeletonPropertyCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // ✅ FIXED: Safely clamps the opacity so it can never crash the app
        double safeOpacity = (0.5 + (0.5 * _controller.value)).clamp(0.0, 1.0);

        return Opacity(
          opacity: safeOpacity,
          child: Container(
            height: 330.0,
            margin: const EdgeInsets.only(
                bottom: 12), // Reduced bottom margin from 20 to 12
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: baseColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 15, width: 150, color: baseColor),
                      const SizedBox(height: 10),
                      Container(height: 12, width: 100, color: baseColor),
                      const SizedBox(height: 15),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(height: 15, width: 60, color: baseColor),
                          Container(height: 25, width: 60, color: baseColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ======================================================================
// --- PULSING VIDEO ICON CLASS ---
// ======================================================================
class _PulsingVideoIcon extends StatefulWidget {
  final bool isDark;
  const _PulsingVideoIcon({required this.isDark});

  @override
  State<_PulsingVideoIcon> createState() => _PulsingVideoIconState();
}

class _PulsingVideoIconState extends State<_PulsingVideoIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // This makes the icon gently breathe in and out infinitely
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Scales between 1.0 (normal) and 1.15 (slightly bigger)
        double scale = 1.0 + (_controller.value * 0.15);
        return Transform.scale(
          scale: scale,
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: widget.isDark
              ? Colors.white.withOpacity(0.1)
              : Colors.white.withOpacity(0.2),
          shape: BoxShape.circle,
          // ✅ Adds a soft glowing effect to draw the eye
          boxShadow: [
            BoxShadow(
              color: Colors.white.withOpacity(0.2),
              blurRadius: 8,
              spreadRadius: 2,
            )
          ],
        ),
        child: IconButton(
          icon: const Icon(
            Icons.play_circle_fill_rounded, // Universal video icon
            color: Colors.white,
            size: 20,
          ),
          onPressed: () {
            // ✅ ROUTES DIRECTLY TO THE NEW ACADEMY PAGE
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const TutorialsScreen(),
              ),
            );
          },
        ),
      ),
    );
  }
}

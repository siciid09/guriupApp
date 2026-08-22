// lib/src/features/hotels/hotelsmain.dart

import 'dart:async';
import 'dart:ui'; // ✅ ADDED for Glassmorphism ImageFilter
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/provider/filtertwo.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';

import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/hotels/model/feaurednew.dart';
import 'package:guriup/src/features/hotels/models/hotel_card.dart'
    hide HotelCard;
import 'package:guriup/src/features/hotels/models/hotel_filter.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/screens/hotel_result_page.dart';
import 'package:guriup/src/features/hotels/screens/view_all_hotels_page.dart';
import 'package:url_launcher/url_launcher.dart';
// ✅ ADDED: API Service Import for Supabase Data
import 'package:guriup/src/core/services/hotel_api_service.dart';

/// Mock adapter to allow Hotel.fromFirestore() to parse both Firestore Docs and API JSON Maps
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

class HotelsMainScreen extends StatefulWidget {
  const HotelsMainScreen({super.key});

  @override
  State<HotelsMainScreen> createState() => _HotelsMainScreenState();
}

class _HotelsMainScreenState extends State<HotelsMainScreen>
    with
        AutomaticKeepAliveClientMixin<HotelsMainScreen>,
        WidgetsBindingObserver {
  // ✅ ADDED: Next.js / Supabase API Service Client
  final HotelApiService _apiService = HotelApiService();

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final PageController _roomsSlideshowController = PageController();
  Timer? _slideshowTimer;

  LocationResult? _selectedLocation;
  List<Hotel> _latestHotels = [];
  // _lastDocument removed for API pagination
  bool _isLoadingMore = false;
  bool _hasMoreHotels = true;
  bool _isFirstLoad = true;
  int _currentRoomCount = 0; // ✅ ADDED to fix the "Heart Attack" slider issue
  List<String> _premiumHotelIdsForSliders =
      []; // ✅ ADDED to fuel independent rooms/restaurants

  final int _initialLimit = 4;

  // ✅ UPDATED: Fetches Premium/Featured Hotel IDs from Supabase via Next.js API
  Future<void> _fetchPremiumHotelIdsForSliders() async {
    try {
      final response = await _apiService.getHotels(isFeatured: true, limit: 10);
      if (response.isSuccess && response.data != null && mounted) {
        setState(() {
          _premiumHotelIdsForSliders = response.data!
              .map((h) => (h['_id'] ?? h['id'] ?? '').toString())
              .where((id) => id.isNotEmpty)
              .toList();
        });
      }
    } catch (e) {
      debugPrint("Error fetching premium IDs: $e");
    }
  }

  final int _loadMoreLimit = 4;
  HotelFilter _activeFilters = HotelFilter();

  @override
  bool get wantKeepAlive => true;

  // 👇 PASTE THIS ENTIRE MISSING INITSTATE BLOCK 👇
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // 1. Listen for global location changes
    Provider.of<LocationFilterProvider>(context, listen: false)
        .addListener(_onSharedLocationChanged);

    // 2. Actually command the app to fetch the missing data!
    _fetchPremiumHotelIdsForSliders();
    _fetchLatestHotels();
    _startSlideshowTimer();
  }
  // 👆 END OF PASTED BLOCK 👆

  @override
  void _onSharedLocationChanged() {
    final loc =
        Provider.of<LocationFilterProvider>(context, listen: false).selectedLocation;
    if (loc?.city != _selectedLocation?.city ||
        loc?.country != _selectedLocation?.country ||
        loc?.district != _selectedLocation?.district) {
      setState(() => _selectedLocation = loc);
      _fetchLatestHotels(loadMore: false);
    }
  }

  String? _lastFirebaseError;

  void _handleFirebaseError(dynamic e) {
    debugPrint("Firebase Error: $e");
    if (mounted) setState(() => _lastFirebaseError = e.toString());

    final RegExp urlRegex =
        RegExp(r'(https://console\.firebase\.google\.com[^\s]+)');
    final match = urlRegex.firstMatch(e.toString());

    if (match != null) {
      final String indexUrl = match.group(0)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 15),
          backgroundColor:
              Theme.of(context).primaryColor, // ✅ Kept strict Blue branding
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          content: const Text(
            "Database Index Required. Click FIX to generate.",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          action: SnackBarAction(
            label: "FIX NOW",
            textColor: Colors.white,
            onPressed: () async {
              if (!await launchUrl(Uri.parse(indexUrl),
                  mode: LaunchMode.externalApplication)) {
                debugPrint("Could not launch $indexUrl");
              }
            },
          ),
        ),
      );
    }
  }

  @override
 void dispose() {
    Provider.of<LocationFilterProvider>(context, listen: false)
        .removeListener(_onSharedLocationChanged);
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _scrollController.dispose();
    _roomsSlideshowController.dispose();
    _slideshowTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _slideshowTimer?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      _startSlideshowTimer();
    }
  }

  // ✅ FIXED "HEART ATTACK" AUTO-SCROLL BUG
  void _startSlideshowTimer() {
    _slideshowTimer?.cancel();
    _slideshowTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (_roomsSlideshowController.hasClients && _currentRoomCount > 0) {
        // Safe integer cast to prevent floating point mid-scroll crashes
        int currentPage = _roomsSlideshowController.page?.round() ?? 0;
        int nextPage = currentPage + 1;

        if (nextPage >= _currentRoomCount) {
          // Smoothly loop back to start without crashing
          _roomsSlideshowController.animateToPage(
            0,
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeInOutCubic,
          );
        } else {
          _roomsSlideshowController.animateToPage(
            nextPage,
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
      // ✅ Push to the shared provider — _onSharedLocationChanged() handles
      // updating local state and refetching, and every other screen hears it too.
      Provider.of<LocationFilterProvider>(context, listen: false)
          .setLocation(result);
    }
  }

  // ✅ UPDATED: Fetches Supabase Hotels via Next.js API
  Future<void> _fetchLatestHotels({bool loadMore = false}) async {
    if (_isLoadingMore) return;

    setState(() {
      _isLoadingMore = true;
      if (!loadMore) {
        _isFirstLoad = true;
        _latestHotels.clear();
      }
    });

    try {
      final limit = loadMore ? _latestHotels.length + _loadMoreLimit : _initialLimit;
      
      final response = await _apiService.getHotels(
        city: _selectedLocation?.city,
        limit: limit,
      );

      if (response.isSuccess && response.data != null) {
        // ✅ SAFELY parse each hotel so one bad database entry doesn't crash the whole screen
        final List<Hotel> newHotels = [];

        for (var hotelData in response.data!) {
          if (hotelData['isVisible'] == false || hotelData['status'] == 'banned') continue;

          try {
            newHotels.add(Hotel.fromFirestore(FakeDocumentSnapshot(hotelData)));
          } catch (e, stacktrace) {
            // This will tell you EXACTLY which hotel is broken and why
            debugPrint("🚨 CRASH PARSING HOTEL: ${hotelData['name']} (ID: ${hotelData['_id'] ?? hotelData['id']})");
            debugPrint("Error details: $e");
          }
        }

        if (mounted) {
          setState(() {
            _latestHotels = newHotels;
            _hasMoreHotels = newHotels.length >= limit;
          });
        }
      } else {
        // ✅ CATCH SILENT API ERRORS AND SHOW THEM
        debugPrint("API Error: ${response.message}");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("API Error: ${response.message}"), backgroundColor: Colors.red));
        }
      }
    } catch (e) {
      debugPrint("Error fetching hotels from API: $e");
      if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Network Error: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
          _isFirstLoad = false;
        });
      }
    }
  }

  Future<void> _handleRefresh() async {
    await _fetchPremiumHotelIdsForSliders(); // ✅ Refresh independent premium IDs
    await _fetchLatestHotels(loadMore: false);
  }

  // ✅ UPDATED: Executes Search against the Next.js API / Supabase endpoint
  Future<void> _performSearch({HotelFilter? filters}) async {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()));

    try {
      final currentFilters = filters ?? _activeFilters;
      final String searchText = _searchController.text.trim();

      final response = await _apiService.getHotels(
        searchQuery: searchText,
        city: _selectedLocation?.city,
        minPrice: currentFilters.priceRange.start,
        maxPrice: currentFilters.priceRange.end,
        minRating: currentFilters.minRating,
        amenities: currentFilters.amenities.toList(),
        limit: 50,
      );

      List<Hotel> results = [];
      if (response.isSuccess && response.data != null) {
        results = response.data!
            .where((data) => data['isVisible'] != false)
            .map((data) => Hotel.fromFirestore(FakeDocumentSnapshot(data)))
            .toList();
      }

      // Sort by Pro status locally
      results.sort((a, b) {
        if (a.isPro && !b.isPro) return -1;
        if (!a.isPro && b.isPro) return 1;
        return 0;
      });

      if (mounted) Navigator.of(context, rootNavigator: true).pop();

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => HotelResultPage(
              hotels: results,
              title: searchText.isNotEmpty
                  ? 'Search: "$searchText"'
                  : 'Filter Results',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      debugPrint("Search error: $e");
    }
  }

  void _navigateToViewAll(String title, Query query) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ViewAllHotelsPage(title: title, hotelsStream: query.snapshots()),
      ),
    );
  }

  // ✅ FIX 3: Deep Linking Helper for Rooms & Restaurants
Future<void> _navigateToHotelTab(String hotelId, int tabIndex) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );
    try {
      // ✅ FIX: Replaced Firestore query with API fetch
      final response = await _apiService.getHotelById(hotelId);
      if (mounted) Navigator.pop(context); // Close loading

      if (response.isSuccess && response.data != null) {
        // Pass it through FakeDocumentSnapshot so Hotel.fromFirestore parses it correctly
        final hotel = Hotel.fromFirestore(FakeDocumentSnapshot(response.data!));
        if (mounted) {
          Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    HotelDetailScreen(hotel: hotel, initialTabIndex: tabIndex),
              ));
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Hotel no longer available.")),
          );
        }
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      debugPrint("Error fetching hotel: $e");
    }
  }
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? Colors.black : theme.cardColor;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // White battery/wifi icons (Android)
        statusBarBrightness: Brightness.dark, // White text/icons (iOS)
      ),
      child: GestureDetector(
        onTap: () {
               FocusScopeNode currentFocus = FocusScope.of(context);
          if (!currentFocus.hasPrimaryFocus && currentFocus.hasFocus) {
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: Scaffold(
          backgroundColor: bgColor,
          body: SafeArea(
          top: false,
          bottom: false,
          child: RefreshIndicator(
            color: theme.primaryColor,
            onRefresh: _handleRefresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              slivers: [
                // 1. STICKY TOP NAV
                SliverAppBar(
                  pinned: true,
                  floating: false,
                  elevation: 0,
                  backgroundColor: theme.primaryColor,
                  toolbarHeight: 65,
                  titleSpacing: 0,
                  systemOverlayStyle: const SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.light, // White battery/wifi icons (Android)
                    statusBarBrightness: Brightness.dark, // White text/icons (iOS)
                  ),
                  title: _buildTopNavContent(theme, isDark),
                ),

                // 2. SCROLLING SEARCH BAR
                SliverToBoxAdapter(
                  child: _buildScrollingSearchBar(theme, bgColor, isDark),
                ),

                // 3. FEATURED HOTELS
                const SliverToBoxAdapter(
                    child: SizedBox(height: 16)), // ✅ FIX 1: Reduced gap
                _buildSectionHeaderSliver(
                  context.tr('featured_hotels') ?? 'Featured Hotels',
                  // onViewAll Temporarily disabled pending ViewAllHotelsPage API migration
                ),
                const SliverToBoxAdapter(
                     child: SizedBox(height: 8)), // ✅ FIX 1: Reduced gap
                _buildFeaturedHotelsSliver(theme),

                // 4. BIG FEATURED ROOMS SLIDESHOW
                const SliverToBoxAdapter(
                    child: SizedBox(height: 18)), // ✅ Increased space before Featured Rooms
                _buildSectionHeaderSliver(
                    context.tr('featured_rooms') ?? 'Featured Rooms'),
                const SliverToBoxAdapter(
                    child: SizedBox(height: 8)), // ✅ FIX 1: Reduced gap
                _buildFeaturedRoomsSlideshow(theme),

                // 5. PREMIUM RESTAURANTS
                const SliverToBoxAdapter(
                    child: SizedBox(height: 16)), // ✅ FIX 1: Reduced gap
                _buildSectionHeaderSliver(
                    context.tr('premium_restaurants') ?? 'Premium Restaurants'),
                const SliverToBoxAdapter(
                    child: SizedBox(height: 8)), // ✅ FIX 1: Reduced gap
                _buildFeaturedRestaurantsSlider(theme),

                // 6. ALL HOTELS
                const SliverToBoxAdapter(
                    child: SizedBox(height: 16)), // ✅ FIX 1: Reduced gap
                _buildSectionHeaderSliver(
                    context.tr('all_hotels') ?? 'Explore All Hotels'),
                const SliverToBoxAdapter(
                    child: SizedBox(height: 8)), // ✅ FIX 1: Reduced gap
                _buildLatestHotelListSliver(theme),

                SliverToBoxAdapter(
                  child: SizedBox(
                      height: 100 + MediaQuery.of(context).padding.bottom),
                ),
              ],
            ),
          ),
        ),
      ), // ✅ Closes Scaffold
      ), // ✅ Closes the new GestureDetector
    ); // ✅ Closes the AnnotatedRegion
  }

  // ======================================================================
  // 1. PINNED TOP NAV CONTENT
  // ======================================================================
  Widget _buildTopNavContent(ThemeData theme, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(
          left: 20, right: 20, top: MediaQuery.of(context).padding.top + 5),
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
                        fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        _selectedLocation?.district ??
                            _selectedLocation?.city ??
                            context.tr('all_locations') ??
                            'All Locations',
                        style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                      const Icon(Icons.keyboard_arrow_down,
                          color: Colors.white, size: 20),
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
                        onPressed: () => themeProvider.toggleTheme(
                            themeProvider.themeMode != ThemeMode.dark),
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
                            icon: const Icon(Icons.notifications_none,
                                color: Colors.white, size: 20),
                            onPressed: () {},
                          ),
                          if (notificationProvider.unreadCount > 0)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                    color: Colors.red, shape: BoxShape.circle),
                                child: Text(
                                  '${notificationProvider.unreadCount}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold),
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
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 25),
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius:
              const BorderRadius.only(bottomLeft: Radius.circular(50)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 55,
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5))
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _performSearch(),
                  decoration: InputDecoration(
                    hintText: context.tr('search_hotels') ?? 'Search hotels...',
                    hintStyle: GoogleFonts.poppins(
                        color: Colors.grey[500], fontSize: 13),
                    prefixIcon:
                        Icon(Icons.search_rounded, color: Colors.grey[500]),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () async {
                final HotelFilter? appliedFilters =
                    await showModalBottomSheet<HotelFilter>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => const HotelFilterSheet(),
                );
                if (appliedFilters != null) {
                  setState(() => _activeFilters = appliedFilters);
                  _performSearch(filters: appliedFilters);
                }
              },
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
                          offset: const Offset(0, 5))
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
  // BOLD SECTION HEADERS
  // ======================================================================
  SliverToBoxAdapter _buildSectionHeaderSliver(String title,
      {VoidCallback? onViewAll}) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  textStyle: theme.textTheme.headlineSmall,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onViewAll != null)
              TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero, minimumSize: const Size(50, 30)),
                child: Text(
                  context.tr('view_all') ?? 'View All',
                  style: GoogleFonts.poppins(
                    color: theme.primaryColor, // ✅ Kept Blue Branding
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

  // ======================================================================
  // 3. STANDARD HOTEL LISTS (Featured)
  // ======================================================================
  Widget _buildFeaturedHotelsSliver(ThemeData theme) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 320,
        child: FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
          future: _apiService.getHotels(isFeatured: true, limit: 5),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 20.0),
                itemCount: 2,
                itemBuilder: (context, index) => const Padding(
                  padding: EdgeInsets.only(right: 16.0),
                  child: SkeletonHotelCard(),
                ),
              );
            }
            if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
              return const SizedBox.shrink();
            }

            // ✅ SAFELY parse the slider
            final List<Hotel> hotels = [];
            for (var data in snapshot.data!.data!) {
              if (data['isVisible'] == false) continue;
              try {
                hotels.add(Hotel.fromFirestore(FakeDocumentSnapshot(data)));
              } catch (e) {
                debugPrint("🚨 FEATURED SLIDER PARSE ERROR on ${data['name']}: $e");
              }
            }

            return ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(left: 20.0, right: 4.0),
              itemCount: hotels.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Container(
                  decoration: BoxDecoration(boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 15,
                        offset: const Offset(0, 5))
                  ]),
                  child: HotelCard(hotel: hotels[index]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ======================================================================
  // 4. BIG FEATURED ROOMS SLIDESHOW (With Info & Glassmorphism Navigation)
  // ======================================================================
  // ======================================================================
  // 4. BIG FEATURED ROOMS SLIDESHOW (ULTIMATE SAFE MODE)
  // ======================================================================
  Widget _buildFeaturedRoomsSlideshow(ThemeData theme) {
    if (_premiumHotelIdsForSliders.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    // ✅ FETCH VIA SUPABASE API
    Future<List<Map<String, dynamic>>> fetchFailsafeRooms() async {
      List<Map<String, dynamic>> allRooms = [];

      final futures = _premiumHotelIdsForSliders.take(5).map((hId) async {
        try {
          final res = await _apiService.getRooms(hId);
          if (res.isSuccess && res.data != null) {
            for (var roomData in res.data!) {
               roomData['injectedHotelId'] = hId;
               allRooms.add(roomData);
            }
          }
        } catch (e) {
          debugPrint("Failed fetching rooms for $hId: $e");
        }
      });
      
      // Fire all API requests at the exact same time
      await Future.wait(futures);

      allRooms.shuffle();
      return allRooms.take(8).toList();
    }

    return SliverToBoxAdapter(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: fetchFailsafeRooms(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const SizedBox(
                height: 360, child: Center(child: CircularProgressIndicator()));

          // ✅ DIAGNOSTIC TEXT: If it truly finds nothing in both places!
          if (!snapshot.hasData || snapshot.data!.isEmpty)
            return const SizedBox(
                height: 100,
                child: Center(
                    child: Text(
                        "0 Rooms found.",
                        style: TextStyle(
                            color: Colors.grey, fontWeight: FontWeight.bold))));

          final rooms = snapshot.data!;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _currentRoomCount != rooms.length) {
              _currentRoomCount = rooms.length;
            }
          });

          return Column(
            children: [
              SizedBox(
                height: 360,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PageView.builder(
                      controller: _roomsSlideshowController,
                      itemCount: rooms.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final data = rooms[index];

                        // ✅ BULLETPROOF PARSING
                        final List<dynamic> rawImages =
                            data['images'] is List ? data['images'] : [];
                        final String imgUrl = rawImages.isNotEmpty
                            ? rawImages.first.toString()
                            : 'https://placehold.co/600x400/grey/white?text=No+Image';

                        final String roomName =
                            (data['roomTypeName'] ?? 'Premium Room').toString();
                        final String hotelName =
                            (data['hotelName'] ?? 'Premium Hotel').toString();
                        final num price = data['pricePerNight'] is num
                            ? data['pricePerNight']
                            : 0;

                        int guests = 2;
                        if (data['adults'] is num) {
                          guests = (data['adults'] as num).toInt();
                        } else if (data['maxGuests'] is num) {
                          guests = (data['maxGuests'] as num).toInt();
                        }

                        final String roomType =
                            (data['maxOccupancy'] ?? 'Double Bed').toString();

                        String topAmenity = 'Free WiFi';
                        if (data['features'] is Map &&
                            (data['features'] as Map).isNotEmpty) {
                          topAmenity =
                              (data['features'] as Map).keys.first.toString();
                        } else if (data['amenities'] is List &&
                            (data['amenities'] as List).isNotEmpty) {
                          topAmenity =
                              (data['amenities'] as List).first.toString();
                        }

                        final String hotelId =
                            data['injectedHotelId'].toString();
                        final isDark = theme.brightness == Brightness.dark;

                        return GestureDetector(
                          onTap: () {
                            if (hotelId.isNotEmpty) {
                              _navigateToHotelTab(hotelId, 1);
                            }
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            padding: const EdgeInsets.all(6.0),
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: theme.primaryColor, width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withOpacity(0.15),
                                    blurRadius: 15,
                                    offset: const Offset(0, 8))
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Container(
                                decoration: BoxDecoration(
                                  image: DecorationImage(
                                      image: CachedNetworkImageProvider(imgUrl),
                                      fit: BoxFit.cover),
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withOpacity(0.9)
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        stops: const [0.3, 1.0]),
                                  ),
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                            color: theme.primaryColor.withOpacity(0.9),
                                            borderRadius: BorderRadius.circular(8)),
                                        child: Text(
                                          hotelName.toUpperCase(),
                                          style: GoogleFonts.poppins(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 1.2),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        roomName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(Icons.people, color: Colors.white70, size: 14),
                                          const SizedBox(width: 4),
                                          Text('$guests Guests',
                                              style: GoogleFonts.poppins(
                                                  color: Colors.white70,
                                                  fontSize: 12)),
                                          const SizedBox(width: 12),
                                          const Icon(Icons.king_bed, color: Colors.white70, size: 14),
                                          const SizedBox(width: 4),
                                          Text(roomType,
                                              style: GoogleFonts.poppins(
                                                  color: Colors.white70,
                                                  fontSize: 12)),
                                          const SizedBox(width: 12),
                                          const Icon(Icons.star, color: Colors.amber, size: 14),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(topAmenity,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.poppins(
                                                    color: Colors.white70,
                                                    fontSize: 12)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('Price',
                                                  style: GoogleFonts.poppins(
                                                      color: Colors.white54,
                                                      fontSize: 10)),
                                              Text(
                                                '\$$price / night',
                                                style: GoogleFonts.poppins(
                                                    color: Colors.white,
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.bold),
                                              ),
                                            ],
                                          ),
                                          ElevatedButton(
                                            onPressed: () {
                                              if (hotelId.isNotEmpty) {
                                                _navigateToHotelTab(hotelId, 1);
                                              }
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: theme.primaryColor,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(12)),
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 24, vertical: 12),
                                              elevation: 0,
                                            ),
                                            child: Text('Book Noww ',
                                                style: GoogleFonts.poppins(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold)),
                                          )
                                        ],
                                      ),
                                    ],
                                  ),
                                ), // Close Gradient Container
                              ), // Close Image Container
                            ), // Close ClipRRect
                          ), // Close Outer Padded Container
                        ); // Close GestureDetector
                      },
                    ),
                    Positioned(
                      left: 8,
                      child: _buildGlassmorphismNavButton(
                          icon: Icons.chevron_left,
                          onTap: () {
                            if (_roomsSlideshowController.page! > 0) {
                              _roomsSlideshowController.previousPage(
                                  duration: const Duration(milliseconds: 400),
                                  curve: Curves.easeInOut);
                            }
                          }),
                    ),
                    Positioned(
                      right: 8,
                      child: _buildGlassmorphismNavButton(
                          icon: Icons.chevron_right,
                          onTap: () {
                            if (_roomsSlideshowController.page! <
                                _currentRoomCount - 1) {
                              _roomsSlideshowController.nextPage(
                                  duration: const Duration(milliseconds: 400),
                                  curve: Curves.easeInOut);
                            }
                          }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SmoothPageIndicator(
                controller: _roomsSlideshowController,
                count: rooms.length,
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

  // ✅ HELPER: Glassmorphism Navigation Button
  Widget _buildGlassmorphismNavButton(
      {required IconData icon, required VoidCallback onTap}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
      ),
    );
  }

  // ======================================================================
  // 5. FEATURED RESTAURANTS SLIDER
  // ======================================================================
// ======================================================================
  // 5. FEATURED RESTAURANTS SLIDER
  // ======================================================================
  Widget _buildFeaturedRestaurantsSlider(ThemeData theme) {
    if (_premiumHotelIdsForSliders.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    // ✅ FIX: Parallel API fetches replacing CollectionGroup
    Future<List<Map<String, dynamic>>> fetchPremiumRestaurants() async {
      List<Map<String, dynamic>> allRestaurants = [];
      
      final futures = _premiumHotelIdsForSliders.take(5).map((hId) async {
        try {
          final res = await _apiService.getRestaurants(hId);
          if (res.isSuccess && res.data != null) {
            for (var r in res.data!) {
              if (r['status'] == 'active') allRestaurants.add(r);
            }
          }
        } catch (e) {
          debugPrint("Failed fetching restaurants for $hId: $e");
        }
      });
      
      // Fire all API requests at the exact same time
      await Future.wait(futures);
      
      allRestaurants.shuffle();
      return allRestaurants.take(6).toList();
    }

    return SliverToBoxAdapter(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: fetchPremiumRestaurants(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 114, child: Center(child: CircularProgressIndicator()));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Container(
              height: 114, // Space reduced by 60%
              alignment: Alignment.center,
              child: Text(
                context.tr('no_restaurants') ?? 'No premium restaurants available.',
                style: GoogleFonts.poppins(color: Colors.grey, fontWeight: FontWeight.w600),
              ),
            );
          }

          final restaurants = snapshot.data!;

          return SizedBox(
            height: 285, // Restores full height only when items are found
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(left: 20),
              itemCount: restaurants.length,
              itemBuilder: (context, index) {
                final data = restaurants[index];
                final images = List<String>.from(data['images'] ?? []);
                final String imgUrl = images.isNotEmpty ? images.first : '';
                final String name = (data['name'] ?? 'Restaurant').toString();
                final String hotelName = (data['hotelName'] ?? 'Hotel Dining').toString();
                final String type = (data['restaurantType'] ?? 'Dining').toString();
                final String priceLvl = (data['priceLevel'] ?? '\$\$').toString();

                final String hotelId = (data['hotelId'] ?? '').toString();

                return GestureDetector(
                  onTap: () {
                    if (hotelId.isNotEmpty) {
                      _navigateToHotelTab(hotelId, 2);
                    }
                  },
                  child: Container(
                    width: 250, 
                    margin: const EdgeInsets.only(right: 16, bottom: 12),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        if (theme.brightness != Brightness.dark)
                          BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 6))
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6.0),
                          margin: const EdgeInsets.all(6.0),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(24.0),
                            border: Border.all(color: theme.primaryColor, width: 1.5),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18.0),
                            child: CachedNetworkImage(
                              imageUrl: imgUrl,
                              height: 150,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorWidget: (context, url, error) => Container(
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.restaurant)),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(priceLvl,
                                      style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          color: Colors.green,
                                          fontWeight: FontWeight.w900)),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(hotelName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        color:
                                            theme.primaryColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(6)),
                                    child: Text(type,
                                        style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: theme.primaryColor,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                  const Spacer(),
                                  Row(
                                    children: [
                                      Icon(Icons.access_time_filled,
                                          size: 14, color: theme.primaryColor),
                                      const SizedBox(width: 4),
                                      Text(context.tr('open_now') ?? 'Open Now',
                                          style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: theme.primaryColor,
                                              fontWeight: FontWeight.w800)),
                                    ],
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
              },
            ), // <-- CLOSES ListView.builder SAFELY
          ); // <-- CLOSES SizedBox SAFELY
        },
      ),
    );
  }
  // ======================================================================
  // 6. PAGINATED "ALL HOTELS" LIST
  // ======================================================================
  Widget _buildLatestHotelListSliver(ThemeData theme) {
    if (_isFirstLoad) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
              (context, index) => const SkeletonHotelCard(),
              childCount: 3),
        ),
      );
    }

    if (_latestHotels.isEmpty) {
      final bool isIndexError =
          _lastFirebaseError?.contains("https://console.firebase") ?? false;

      return SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 32.0, vertical: 40.0),
            child: Column(
              children: [
                Text(
                  isIndexError
                      ? "Database Index Required"
                      : "No hotels found in ${_selectedLocation?.city ?? 'this area'}.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                if (isIndexError) ...[
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor),
                    onPressed: () => _handleFirebaseError(_lastFirebaseError),
                    child: const Text("GENERATE INDEX LINK",
                        style: TextStyle(color: Colors.white)),
                  )
                ]
              ],
            ),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (index == _latestHotels.length) {
            if (_hasMoreHotels) {
              if (_isLoadingMore) {
                return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12.0),
                    child: Center(child: CircularProgressIndicator()));
              } else {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20.0,
                      vertical:
                          0.0), // ✅ FIX 1: Removed massive gap above Load More
                  child: OutlinedButton(
                    onPressed: () => _fetchLatestHotels(loadMore: true),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: theme.primaryColor),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      context.tr('load_more') ?? 'Load More',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              }
            } else {
              return const SizedBox.shrink();
            }
          }

          return Padding(
            key: ValueKey(_latestHotels[index].id),
            padding: const EdgeInsets.fromLTRB(
                20, 0, 20, 8), // ✅ FIX 1: Reduced gap between list items
            child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5))
                ],
              ),
              child: LatestHotelCard(hotel: _latestHotels[index]),
            ),
          );
        },
        childCount: _latestHotels.length + 1,
      ),
    );
  }
}

// --- SKELETON LOADER CLASS ---
class SkeletonHotelCard extends StatefulWidget {
  const SkeletonHotelCard({super.key});
  @override
  State<SkeletonHotelCard> createState() => _SkeletonHotelCardState();
}

class _SkeletonHotelCardState extends State<SkeletonHotelCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500))
      ..repeat();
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
        double opacityValue = (0.5 + (0.4 * _controller.value)).clamp(0.0, 1.0);

        return Opacity(
          opacity: opacityValue,
          child: Container(
            height: 280.0,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    height: 180,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)))),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                          height: 16, width: 200, color: Colors.grey[300]),
                      const SizedBox(height: 12),
                      Container(
                          height: 12, width: 120, color: Colors.grey[300]),
                    ],
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }
}

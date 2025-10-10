// lib/src/features/hotels/hotelsmain.dart
// FINAL COMBINED CODE: Original UI + AI Features

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/hotels/model/latest_hotel_card.dart';
import 'package:guriup/src/features/hotels/models/hotel_card.dart'
    hide HotelCard;
import 'package:guriup/src/features/hotels/models/hotel_filter.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/screens/hotel_result_page.dart';
import 'package:guriup/src/features/hotels/screens/view_all_hotels_page.dart';

class HotelsMainScreen extends StatefulWidget {
  const HotelsMainScreen({super.key});

  @override
  State<HotelsMainScreen> createState() => _HotelsMainScreenState();
}

class _HotelsMainScreenState extends State<HotelsMainScreen>
    with AutomaticKeepAliveClientMixin<HotelsMainScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController =
      ScrollController(); // INJECTED: For infinite scroll

  final List<String> _cities = const [
    'All Cities',
    'Hargeisa',
    'Jigjiga',
    'Garowe',
    'Bosaso',
    'Berbera',
    'Borama',
    'Ceerigaabo',
    'Nairobi',
    'Mogadishu',
  ];
  late String _selectedCity;
  List<Hotel> _latestHotels = [];
  DocumentSnapshot? _lastDocument;
  bool _isLoadingMore = false;
  bool _hasMoreHotels = true;
  bool _isFirstLoad = true;
  final int _initialLimit = 3;
  final int _loadMoreLimit = 5;
  HotelFilter _activeFilters = HotelFilter();
  Stream<QuerySnapshot>? _featuredHotelsStream;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _selectedCity = _cities.first;
    _updateFeaturedStream();
    _fetchLatestHotels();

    // INJECTED: Listener for infinite scroll
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoadingMore &&
          _hasMoreHotels) {
        _fetchLatestHotels(loadMore: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose(); // INJECTED: Dispose controller
    super.dispose();
  }

  // INJECTED: Helper function to build base queries (reduces repeated code)
  Query _getBaseHotelQuery() {
    Query query = FirebaseFirestore.instance.collection('hotels');
    if (_selectedCity != 'All Cities') {
      query = query.where('location.city', isEqualTo: _selectedCity);
    }
    return query;
  }

  void _updateFeaturedStream() {
    setState(() {
      _featuredHotelsStream = _getBaseHotelQuery()
          .where('featured', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(5)
          .snapshots();
    });
  }

  // INJECTED: New stream for "Recommended" section
  Stream<QuerySnapshot> _getRecommendedHotelsStream() {
    return _getBaseHotelQuery()
        .where('rating', isGreaterThanOrEqualTo: 4.0)
        .orderBy('rating', descending: true)
        .limit(5)
        .snapshots();
  }

  Future<void> _fetchLatestHotels({bool loadMore = false}) async {
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      if (!loadMore) {
        _isFirstLoad = true;
        _lastDocument = null;
        _latestHotels.clear();
      }
    });

    try {
      Query query = _getBaseHotelQuery().orderBy('createdAt', descending: true);

      if (loadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }
      query = query.limit(loadMore ? _loadMoreLimit : _initialLimit);

      final snapshot = await query.get();
      final newHotels =
          snapshot.docs.map((doc) => Hotel.fromFirestore(doc)).toList();

      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;
      }
      if (mounted) {
        setState(() {
          _latestHotels.addAll(newHotels);
          _hasMoreHotels =
              newHotels.length == (loadMore ? _loadMoreLimit : _initialLimit);
        });
      }
    } catch (e) {
      print("Error fetching hotels: $e");
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
      if (mounted) setState(() => _isFirstLoad = false);
    }
  }

  // INJECTED: Handler for pull-to-refresh
  Future<void> _handleRefresh() async {
    _updateFeaturedStream();
    await _fetchLatestHotels();
  }

  // ORIGINAL: Kept your working search and filter logic
  Future<void> _performSearch({HotelFilter? filters}) async {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()));

    try {
      final currentFilters = filters ?? _activeFilters;
      final String searchText = _searchController.text.trim().toLowerCase();
      Query query = FirebaseFirestore.instance.collection('hotels');
      query = query.where('rating',
          isGreaterThanOrEqualTo: currentFilters.minRating);

      final snapshot = await query.get();
      List<Hotel> results =
          snapshot.docs.map((doc) => Hotel.fromFirestore(doc)).where((hotel) {
        final bool matchesText =
            searchText.isEmpty || hotel.name.toLowerCase().contains(searchText);
        final bool matchesPrice =
            hotel.pricePerNight >= currentFilters.priceRange.start &&
                hotel.pricePerNight <= currentFilters.priceRange.end;
        final bool matchesAmenities = currentFilters.amenities.isEmpty ||
            currentFilters.amenities
                .every((amenity) => hotel.amenities.hasAmenity(amenity));
        return matchesText && matchesPrice && matchesAmenities;
      }).toList();

      Navigator.of(context, rootNavigator: true).pop();

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => HotelResultPage(
              hotels: results,
              title:
                  searchText.isNotEmpty ? 'Search Results' : 'Filter Results',
            ),
          ),
        );
      }
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Search Error. You may need to create a Firestore Index.')),
      );
      print("--- Firestore Query Error --- \n $e");
    }
  }

  void _showFilterSheet() async {
    final HotelFilter? appliedFilters = await showModalBottomSheet<HotelFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const HotelFilterSheet(),
    );

    if (appliedFilters != null) {
      setState(() => _activeFilters = appliedFilters);
      _performSearch(filters: appliedFilters);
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    // INJECTED: RefreshIndicator now wraps the entire scroll view
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: Scaffold(
        backgroundColor: theme.primaryColor,
        body: SafeArea(
          top: false,
          child: Container(
            color: theme.scaffoldBackgroundColor,
            // INJECTED: Added the scroll controller
            child: CustomScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                    child: _buildHeaderSection(
                        context)), // ORIGINAL: Your beautiful header
                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // --- Featured Hotels Section ---
                _buildSectionHeaderSliver("Featured Hotels", () {
                  final query = _getBaseHotelQuery()
                      .where('featured', isEqualTo: true)
                      .orderBy('createdAt', descending: true);
                  _navigateToViewAll('Featured Hotels', query);
                }),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                StreamBuilder<QuerySnapshot>(
                  stream: _featuredHotelsStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return SliverToBoxAdapter(
                          child:
                              Center(child: Text('Error: ${snapshot.error}')));
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const SliverToBoxAdapter(
                          child: SizedBox(
                              height: 320,
                              child: Center(
                                  child: Text("No featured hotels found."))));
                    }
                    final hotels = snapshot.data!.docs
                        .map((doc) => Hotel.fromFirestore(doc))
                        .toList();
                    return _buildHorizontalHotelListSliver(hotels);
                  },
                ),

                // --- INJECTED: Recommended Hotels Section ---
                const SliverToBoxAdapter(child: SizedBox(height: 29)),
                _buildSectionHeaderSliver("Recommended Hotels", () {
                  _navigateToViewAll(
                      'Recommended Hotels',
                      FirebaseFirestore.instance
                          .collection('hotels')
                          .where('rating', isGreaterThanOrEqualTo: 4.0)
                          .orderBy('rating', descending: true));
                }),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                StreamBuilder<QuerySnapshot>(
                  stream: _getRecommendedHotelsStream(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return SliverToBoxAdapter(
                          child:
                              Center(child: Text('Error: ${snapshot.error}')));
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const SliverToBoxAdapter(
                          child: SizedBox.shrink()); // Hide if empty
                    }
                    final hotels = snapshot.data!.docs
                        .map((doc) => Hotel.fromFirestore(doc))
                        .toList();
                    return _buildHorizontalHotelListSliver(hotels);
                  },
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 29)),
                _buildSectionHeaderSliver(
                    "All Hotels", null), // No "See All" button
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                _buildLatestHotelListSliver(),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ORIGINAL: Kept your beautiful header UI
  Widget _buildHeaderSection(BuildContext context) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);
    return Container(
      padding:
          EdgeInsets.fromLTRB(24.0, mediaQuery.padding.top + 20.0, 24.0, 30.0),
      decoration: BoxDecoration(
        color: theme.primaryColor,
        borderRadius: const BorderRadius.only(bottomRight: Radius.circular(30)),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.location_on, color: Colors.white, size: 24),
              const SizedBox(width: 8),
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isDense: true,
                  value: _selectedCity,
                  icon: const Icon(Icons.expand_more, color: Colors.white),
                  dropdownColor: theme.primaryColor,
                  onChanged: (String? newValue) {
                    if (newValue != null && newValue != _selectedCity) {
                      setState(() {
                        _selectedCity = newValue;
                        _updateFeaturedStream();
                      });
                      _fetchLatestHotels(); // Refetch all lists
                    }
                  },
                  items: _cities
                      .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: Colors.white))))
                      .toList(),
                  selectedItemBuilder: (context) => _cities
                      .map((item) => Text(item,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: Colors.white)))
                      .toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _performSearch(),
                  decoration: InputDecoration(
                    hintText: 'Search for hotels...',
                    hintStyle: theme.textTheme.bodyMedium,
                    prefixIcon: Icon(Icons.search,
                        color: theme.textTheme.bodyMedium?.color),
                    filled: true,
                    fillColor: theme.cardColor,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: _showFilterSheet,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.tune_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  SliverToBoxAdapter _buildSectionHeaderSliver(
      String title, VoidCallback? onSeeAll) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
                child: Text(title,
                    style: theme.textTheme.headlineLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis)),
            if (onSeeAll != null)
              TextButton(
                  onPressed: onSeeAll,
                  child: Text("See All",
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.primaryColor))),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildHorizontalHotelListSliver(List<Hotel> hotels) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 320,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(left: 24.0, right: 8.0),
          itemCount: hotels.length,
          itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: HotelCard(hotel: hotels[index])),
        ),
      ),
    );
  }

  Widget _buildLatestHotelListSliver() {
    if (_isFirstLoad) {
      return const SliverToBoxAdapter(
          child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator())));
    }
    if (_latestHotels.isEmpty) {
      return SliverToBoxAdapter(
          child: Center(
              child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 32.0, vertical: 64.0),
                  child: Text("No hotels found in $_selectedCity.",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium))));
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (index == _latestHotels.length) {
            // INJECTED: Automatic loading indicator for infinite scroll
            return _hasMoreHotels
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24.0),
                    child: Center(
                      child: _isLoadingMore
                          ? const CircularProgressIndicator()
                          : const SizedBox.shrink(),
                    ),
                  )
                : const SizedBox.shrink();
          }
          return Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              // Using LatestHotelCard from your original file
              child: LatestHotelCard(hotel: _latestHotels[index]));
        },
        childCount: _latestHotels.length + 1,
      ),
    );
  }
}

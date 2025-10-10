import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:guriup/src/core/theme/themepro.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/provider/notification_provider.dart';
import 'package:guriup/src/features/propert/screens/notify.dart';
import 'package:guriup/src/features/propert/screens/search_results_screen.dart';
import 'package:guriup/src/features/widgets/featured_properties_screen.dart';
import 'package:guriup/src/features/widgets/filter_sheet.dart';
import 'package:guriup/src/features/widgets/latest_properties_screen.dart';
import 'package:guriup/src/features/widgets/property_card.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class Home2 extends StatefulWidget {
  const Home2({super.key});

  @override
  State<Home2> createState() => Home2State();
}

class Home2State extends State<Home2>
    with AutomaticKeepAliveClientMixin<Home2> {
  // Controllers
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // State for City Filter
  final List<String> _cities = const [
    'All Cities',
    'Hargeisa',
    'Jigjiga',
    'Garowe',
    'Bosaso',
    'Nairobi',
    'Mogadishu',
    'Burco',
    'Berbera',
    'Ceerigaabo',
    'Borama',
  ];
  late String _selectedCity;

  // State for Pagination
  List<Property> _latestProperties = [];
  DocumentSnapshot? _lastDocument;
  bool _isLoadingMore = false;
  bool _hasMoreProperties = true;
  bool _isFirstLoad = true;
  final int _initialLimit = 3;
  final int _loadMoreLimit = 5;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _selectedCity = _cities.first;
    _fetchLatestProperties();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoadingMore &&
          _hasMoreProperties) {
        _fetchLatestProperties(loadMore: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Public method to allow parent widgets to trigger a scroll to the top.
  void scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0.0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  /// Fetches properties from Firestore with pagination support.
  Future<void> _fetchLatestProperties({bool loadMore = false}) async {
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      if (!loadMore) {
        _isFirstLoad = true;
        _lastDocument = null;
        _latestProperties = [];
      }
    });

    try {
      // --- THE FIX: This query is now simple and error-free. ---
      // It asks for properties that are explicitly 'available' or 'rented_out',
      // which naturally excludes 'sold' and 'archived' statuses without using
      // multiple forbidden '!=' filters.
      Query query = FirebaseFirestore.instance
          .collection('property')
          .where('status', whereIn: ['available', 'rented_out']).orderBy(
              'createdAt',
              descending: true);

      if (_selectedCity != 'All Cities') {
        query = query.where('location.city', isEqualTo: _selectedCity);
      }

      if (loadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      final int currentLimit = loadMore ? _loadMoreLimit : _initialLimit;
      query = query.limit(currentLimit);

      final querySnapshot = await query.get();
      final newProperties =
          querySnapshot.docs.map((doc) => Property.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
      }
      if (mounted) {
        setState(() {
          _latestProperties.addAll(newProperties);
          _hasMoreProperties = newProperties.length == currentLimit;
        });
      }
    } catch (e) {
      print("Error fetching properties: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not fetch properties. Please try again later.')));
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

  void _showFilterSheet() async {
    final provider = Provider.of<FilterProvider>(context, listen: false);
    provider.startEditingFilters();
    final bool? filtersWereSet = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const FilterSheet(),
    );
    if (filtersWereSet == true && mounted) {
      provider.applyFilters();
      _performSearch();
    }
  }

  void _submitSearch(String query) {
    if (query.trim().isEmpty) return;
    final provider = Provider.of<FilterProvider>(context, listen: false);
    provider.performSearch(query);
    _performSearch(searchQuery: query);
  }

  Future<void> _performSearch({String? searchQuery}) async {
    final provider = Provider.of<FilterProvider>(context, listen: false);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchResultsScreen(
          searchResults: const [], // Placeholder
          searchQuery: searchQuery ?? provider.activeFilters.keywords ?? "",
        ),
      ),
    );
  }

  Future<void> _launchWhatsApp() async {
    const String phoneNumber = "+252653227084";
    const String message = "Hello GuriUp Support, I have a question.";
    final Uri whatsappUri = Uri.parse(
        "https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}");

    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not open WhatsApp.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // --- THE FIX: Also corrected the featured properties query. ---
    Query featuredQuery = FirebaseFirestore.instance
        .collection('property')
        .where('featured', isEqualTo: true)
        .where('status', whereIn: ['available', 'rented_out']).orderBy(
            'createdAt',
            descending: true);

    if (_selectedCity != 'All Cities') {
      featuredQuery =
          featuredQuery.where('location.city', isEqualTo: _selectedCity);
    }
    final featuredPropertiesStream = featuredQuery.snapshots();

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _launchWhatsApp,
        backgroundColor: Colors.green,
        child: const Icon(Icons.support_agent_rounded, color: Colors.white),
        tooltip: 'Contact Support',
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _fetchLatestProperties(loadMore: false),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildHeaderSection(context),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              _buildCategoryButtonsSliver(),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              _buildSectionHeaderSliver(
                "Featured ${_selectedCity == 'All Cities' ? 'Properties' : 'in $_selectedCity'}",
                () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) =>
                            const FeaturedPropertiesScreen())),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              StreamBuilder<QuerySnapshot>(
                stream: featuredPropertiesStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SliverToBoxAdapter(
                        child: SizedBox(
                            height: 320,
                            child: Center(child: CircularProgressIndicator())));
                  }
                  if (snapshot.hasError ||
                      !snapshot.hasData ||
                      snapshot.data!.docs.isEmpty) {
                    return const SliverToBoxAdapter(
                        child: SizedBox(
                            height: 100,
                            child: Center(
                                child: Text("No featured properties found."))));
                  }
                  final properties = snapshot.data!.docs
                      .map((doc) => Property.fromFirestore(doc))
                      .toList();
                  return _buildHorizontalPropertyListSliver(properties);
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 29)),
              _buildSectionHeaderSliver(
                "Latest ${_selectedCity == 'All Cities' ? 'Properties' : 'in $_selectedCity'}",
                () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const LatestPropertiesScreen())),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
              _buildLatestPropertyListSliver(),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildHeaderSection(BuildContext context) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);

    return SliverToBoxAdapter(
      child: Container(
        padding: EdgeInsets.fromLTRB(
            24.0, mediaQuery.padding.top + 20.0, 24.0, 30.0),
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius:
              const BorderRadius.only(bottomLeft: Radius.circular(30)),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.location_on,
                          color: Colors.white, size: 24),
                      const SizedBox(width: 8),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isDense: true,
                          value: _selectedCity,
                          icon: const Icon(Icons.expand_more,
                              color: Colors.white),
                          dropdownColor: theme.primaryColor,
                          onChanged: (String? newValue) {
                            if (newValue != null && newValue != _selectedCity) {
                              setState(() {
                                _selectedCity = newValue;
                              });
                              _fetchLatestProperties(loadMore: false);
                            }
                          },
                          items: _cities
                              .map<DropdownMenuItem<String>>((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value,
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(color: Colors.white),
                                  overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          selectedItemBuilder: (context) => _cities
                              .map((item) => Text(item,
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(color: Colors.white)))
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, child) {
                    final isDarkMode =
                        themeProvider.themeMode == ThemeMode.dark;
                    return IconButton(
                      onPressed: () => themeProvider.toggleTheme(!isDarkMode),
                      icon: Icon(
                          isDarkMode
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          color: Colors.white,
                          size: 28),
                    );
                  },
                ),
                Consumer<NotificationProvider>(
                  builder: (context, notificationProvider, child) {
                    final unreadCount = notificationProvider.unreadCount;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const NotificationsScreen())),
                          icon: const Icon(Icons.notifications_outlined,
                              color: Colors.white, size: 28),
                        ),
                        if (unreadCount > 0)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(8)),
                              constraints: const BoxConstraints(
                                  minWidth: 16, minHeight: 16),
                              child: Text('$unreadCount',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 10),
                                  textAlign: TextAlign.center),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: _submitSearch,
                    decoration: InputDecoration(
                      hintText:
                          'Search in ${_selectedCity == 'All Cities' ? 'all cities' : _selectedCity}...',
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
      ),
    );
  }

  SliverToBoxAdapter _buildCategoryButtonsSliver() {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 95,
        child: ListView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            _buildCategoryItem(Icons.home_work_outlined, "House"),
            _buildCategoryItem(Icons.apartment_outlined, "Apartment"),
            _buildCategoryItem(Icons.villa_outlined, "Villa"),
            _buildCategoryItem(Icons.cottage_outlined, "Bungalow"),
            _buildCategoryItem(Icons.business_outlined, "Office"),
            _buildCategoryItem(Icons.landscape_outlined, "Land"),
            _buildCategoryItem(Icons.night_shelter_outlined, "Studio"),
            _buildCategoryItem(Icons.store_mall_directory_outlined, "Business"),
            _buildCategoryItem(Icons.meeting_room_outlined, "Hall"),
            _buildCategoryItem(Icons.storefront_outlined, "Mall"),
            _buildCategoryItem(Icons.corporate_fare_outlined, "Building"),
          ]
              .map((widget) => Padding(
                  padding: const EdgeInsets.only(right: 16), child: widget))
              .toList(),
        ),
      ),
    );
  }

  Widget _buildCategoryItem(IconData icon, String label) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () {
        final provider = Provider.of<FilterProvider>(context, listen: false);
        provider.activeFilters.propertyTypes = [label];
        provider.applyFilters();
        _performSearch(searchQuery: label);
      },
      child: SizedBox(
        width: 85,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: theme.primaryColor, size: 32),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildSectionHeaderSliver(
      String title, VoidCallback onSeeAll) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
                child: Text(title,
                    style: theme.textTheme.headlineSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis)),
            TextButton(
              onPressed: onSeeAll,
              child: Text("See All",
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.primaryColor, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildHorizontalPropertyListSliver(
      List<Property> properties) {
    if (properties.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 320,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(left: 24.0, right: 8.0),
          itemCount: properties.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: PropertyCard(property: properties[index]),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLatestPropertyListSliver() {
    final theme = Theme.of(context);
    if (_isFirstLoad) {
      return const SliverToBoxAdapter(
          child: Center(
              child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: CircularProgressIndicator())));
    }

    if (_latestProperties.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 32.0, vertical: 64.0),
            child: Text("No properties found yet. Check back soon!",
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (index == _latestProperties.length) {
            if (_hasMoreProperties) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Center(
                  child: _isLoadingMore
                      ? const CircularProgressIndicator()
                      : ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 50, vertical: 15),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () =>
                              _fetchLatestProperties(loadMore: true),
                          child: const Text("Load More"),
                        ),
                ),
              );
            } else {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32.0),
                child:
                    Center(child: Text("You've reached the end of the list.")),
              );
            }
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: PropertyCard(property: _latestProperties[index]),
          );
        },
        childCount: _latestProperties.length + 1,
      ),
    );
  }
}

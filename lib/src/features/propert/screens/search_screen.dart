// lib/features/propert/screens/search_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/propert/models/filter_model.dart';
import 'package:provider/provider.dart';

// Ensure all these import paths are correct for your project
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/widgets/filter_sheet.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with AutomaticKeepAliveClientMixin<SearchScreen> {
  // State variables to cache results
  List<Property>? _rentProperties;
  List<Property>? _saleProperties;
  bool _isRentLoading = false;
  bool _isSaleLoading = false;
  String _activeSaleType = 'rent';

  late FilterProvider _filterProvider;
  final TextEditingController _searchController = TextEditingController();

  // State to track the last synced keyword to prevent unnecessary reloads.
  String _lastSyncedKeyword = '';

  @override
  bool get wantKeepAlive => true; // Keep the state alive

  @override
  void initState() {
    super.initState();
    _filterProvider = Provider.of<FilterProvider>(context, listen: false);
    _syncFiltersAndFetchData();

    // Listen to changes from the provider (e.g., from the Home screen or filter sheet)
    _filterProvider.addListener(_syncFiltersAndFetchData);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // This might be called when the provider state changes and listeners are notified.
    // Ensure data syncs if the keyword is different.
    if (_filterProvider.searchKeyword != _lastSyncedKeyword) {
      _syncFiltersAndFetchData();
    }
  }

  @override
  void dispose() {
    _filterProvider.removeListener(_syncFiltersAndFetchData);
    _searchController.dispose();
    super.dispose();
  }

  /// Syncs the local state (search bar, buttons) with the provider's state
  /// and triggers a data fetch.
  void _syncFiltersAndFetchData() {
    if (!mounted) return;

    final activeFilters = _filterProvider.activeFilters;
    final keyword = _filterProvider.searchKeyword;

    // Sync the local UI components
    if (_searchController.text != keyword) {
      _searchController.text = keyword;
    }
    setState(() {
      _activeSaleType = activeFilters.saleType;
    });

    _lastSyncedKeyword = keyword; // Mark as synced

    // Determine which list to fetch/refresh
    if (activeFilters.saleType == 'rent') {
      _fetchRentData(activeFilters, keyword);
    } else {
      _fetchSaleData(activeFilters, keyword);
    }
  }

  /// Refreshes data manually (e.g., Pull-to-Refresh)
  Future<void> _refreshData() async {
    // Clear cache
    setState(() {
      _rentProperties = null;
      _saleProperties = null;
    });
    // Re-fetch data based on current provider state
    _syncFiltersAndFetchData();
  }

  // Helper method to build the base query for 'rent'
  Query _buildRentQuery(FilterModel filters, String keyword) {
    // FIX: Corrected Firestore query syntax
    Query query = FirebaseFirestore.instance
        .collection('property')
        .where('isForSale', isEqualTo: false)
        .where('status', isNotEqualTo: 'sold') // <-- CORRECTED SYNTAX
        .orderBy('createdAt', descending: true);

    // Apply filters
    if (filters.propertyTypes.isNotEmpty) {
      query = query.where('type', whereIn: filters.propertyTypes);
    }
    if (filters.minPrice != null) {
      query = query.where('price', isGreaterThanOrEqualTo: filters.minPrice);
    }
    if (filters.maxPrice != null) {
      query = query.where('price', isLessThanOrEqualTo: filters.maxPrice);
    }
    if (filters.minBedrooms != null) {
      query = query.where('features.bedrooms',
          isGreaterThanOrEqualTo: filters.minBedrooms);
    }
    // Apply keyword search (case-insensitive)
    if (keyword.isNotEmpty) {
      // This is a simple query. For robust search, searchKeywords array is better.
      query =
          query.where('searchKeywords', arrayContains: keyword.toLowerCase());
    }
    return query;
  }

  // Helper method to build the base query for 'sale'
  Query _buildSaleQuery(FilterModel filters, String keyword) {
    // FIX: Corrected Firestore query syntax
    Query query = FirebaseFirestore.instance
        .collection('property')
        .where('isForSale', isEqualTo: true)
        .where('status', isNotEqualTo: 'sold') // <-- CORRECTED SYNTAX
        .orderBy('createdAt', descending: true);

    // Apply filters
    if (filters.propertyTypes.isNotEmpty) {
      query = query.where('type', whereIn: filters.propertyTypes);
    }
    if (filters.minPrice != null) {
      query = query.where('price', isGreaterThanOrEqualTo: filters.minPrice);
    }
    if (filters.maxPrice != null) {
      query = query.where('price', isLessThanOrEqualTo: filters.maxPrice);
    }
    if (filters.minBedrooms != null) {
      query = query.where('features.bedrooms',
          isGreaterThanOrEqualTo: filters.minBedrooms);
    }
    // Apply keyword search (case-insensitive)
    if (keyword.isNotEmpty) {
      query =
          query.where('searchKeywords', arrayContains: keyword.toLowerCase());
    }
    return query;
  }

  // Fetch data for the 'rent' tab
  Future<void> _fetchRentData(FilterModel filters, String keyword) async {
    setState(() => _isRentLoading = true);
    try {
      final query = _buildRentQuery(filters, keyword);
      final snapshot = await query.get();
      final properties =
          snapshot.docs.map((doc) => Property.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          _rentProperties = properties;
          _isRentLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching rent data: $e");
      if (mounted) setState(() => _isRentLoading = false);
    }
  }

  // Fetch data for the 'sale' tab
  Future<void> _fetchSaleData(FilterModel filters, String keyword) async {
    setState(() => _isSaleLoading = true);
    try {
      final query = _buildSaleQuery(filters, keyword);
      final snapshot = await query.get();
      final properties =
          snapshot.docs.map((doc) => Property.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          _saleProperties = properties;
          _isSaleLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching sale data: $e");
      if (mounted) setState(() => _isSaleLoading = false);
    }
  }

  void _onSearchSubmitted(String keyword) {
    _filterProvider.performSearch(keyword);
  }

  void _onSaleTypeChanged(String saleType) {
    if (_activeSaleType == saleType) return;
    setState(() {
      _activeSaleType = saleType;
    });
    _filterProvider.updateTempFilters(
        _filterProvider.activeFilters.copyWith(saleType: saleType));
    _filterProvider.applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    // Using a DefaultTabController to manage the two views (Rent/Sale)
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(140.0),
          child: AppBar(
            flexibleSpace: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildSearchField(theme),
                    const SizedBox(height: 16),
                    _buildSaleTypeToggle(theme),
                  ],
                ),
              ),
            ),
            automaticallyImplyLeading: false,
          ),
        ),
        body: RefreshIndicator(
          onRefresh: _refreshData,
          // Switched to a TabBarView for a cleaner separation of lists
          child: IndexedStack(
            index: _activeSaleType == 'rent' ? 0 : 1,
            children: [
              _buildResultsList(_rentProperties, _isRentLoading,
                  "No 'For Rent' properties found matching your criteria."),
              _buildResultsList(_saleProperties, _isSaleLoading,
                  "No 'For Sale' properties found matching your criteria."),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(ThemeData theme) {
    return TextField(
      controller: _searchController,
      onSubmitted: _onSearchSubmitted,
      decoration: InputDecoration(
        hintText: 'Search properties...',
        hintStyle: theme.textTheme.bodyMedium,
        prefixIcon:
            Icon(Icons.search, color: theme.textTheme.bodyMedium?.color),
        suffixIcon: IconButton(
          icon: Icon(Icons.filter_list, color: theme.primaryColor),
          onPressed: () {
            Provider.of<FilterProvider>(context, listen: false)
                .startEditingFilters();
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const FilterSheet(),
            );
          },
        ),
        filled: true,
        fillColor: theme.cardColor,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildSaleTypeToggle(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildSaleTypeButton(theme, 'rent', 'For Rent'),
          _buildSaleTypeButton(theme, 'sale', 'For Sale'),
        ],
      ),
    );
  }

  Widget _buildSaleTypeButton(ThemeData theme, String saleType, String label) {
    final bool isActive = _activeSaleType == saleType;
    return Expanded(
      child: GestureDetector(
        onTap: () => _onSaleTypeChanged(saleType),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color:
                  isActive ? Colors.white : theme.textTheme.bodyMedium?.color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsList(
      List<Property>? properties, bool isLoading, String emptyMessage) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (properties == null) {
      return _buildErrorWidget("Results have not been loaded.");
    }
    if (properties.isEmpty) {
      return _buildEmptyWidget(message: emptyMessage);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: properties.length,
      itemBuilder: (context, index) {
        return ListingCard.fromProperty(property: properties[index]);
      },
    );
  }

  Widget _buildErrorWidget(String error) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, color: Colors.red, size: 50),
            const SizedBox(height: 16),
            Text('Something Went Wrong', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
                onPressed: _refreshData, child: const Text('Try Again')),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWidget({required String message}) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off,
                size: 60, color: theme.textTheme.bodyMedium?.color),
            const SizedBox(height: 16),
            Text('No Properties Found', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

// Your internal imports
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';

class Favo extends StatefulWidget {
  const Favo({super.key});

  @override
  State<Favo> createState() => _FavoState();
}

class _FavoState extends State<Favo> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final favoriteProvider = Provider.of<FavoriteProvider>(context);
    final propertyIds = favoriteProvider.favoritePropertyIds;
    final hotelIds = favoriteProvider.favoriteHotelIds;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Theme.of(context).brightness == Brightness.dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: Theme.of(context).brightness == Brightness.dark ? Brightness.dark : Brightness.light,
        ),
        title: Text(
          context.tr('my_favorites') ?? "My Favorites",
          style: TextStyle(
            fontWeight: FontWeight.w900, // Thick Bold
            fontSize: 24,
            letterSpacing: -0.5,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorWeight: 4.0, // Thick underline
          indicatorSize: TabBarIndicatorSize.label,
          labelColor: Theme.of(context).primaryColor,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w800, // Bold Tabs
            fontSize: 16,
          ),
          tabs: [
            Tab(text: context.tr('properties_tab') ?? "PROPERTIES"),
            Tab(text: context.tr('hotels_tab') ?? "HOTELS"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Left Tab: Properties
          _buildPropertiesList(propertyIds),

          // Right Tab: Hotels
          _buildHotelsList(hotelIds),
        ],
      ),
    );
  }

  // --- PROPERTIES TAB CONTENT ---
  Widget _buildPropertiesList(List<String> ids) {
    if (ids.isEmpty) {
      return _buildEmptyState(
          context.tr('no_fav_properties') ?? "No Favorite Properties",
          context.tr('fav_properties_subtitle') ??
              "Properties you like will appear here.");
    }

    return FutureBuilder<List<Property>>(
      future: _fetchPropertiesChunked(ids),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return _buildSkeletonLoader();
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty)
          return _buildEmptyState("Error", "Could not load items");

        final properties = snapshot.data!;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: properties.length,
          itemBuilder: (context, index) {
            if (properties[index].status == 'sold')
              return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: ListingCard.fromProperty(property: properties[index]),
            );
          },
        );
      },
    );
  }

  // --- ✅ SUPABASE API FETCHER FOR PROPERTIES ---
  Future<List<Property>> _fetchPropertiesChunked(List<String> ids) async {
    if (ids.isEmpty) return [];
    
    // Fetch all favorited properties concurrently from the API
    final futures = ids.map((id) => ApiService.getPropertyById(id)).toList();
    final results = await Future.wait(futures);
    
    // Filter out nulls (in case a property was deleted)
    return results.whereType<Property>().toList();
  }

  // --- HOTELS TAB CONTENT ---
  Widget _buildHotelsList(List<String> ids) {
    if (ids.isEmpty) {
      return _buildEmptyState(
          context.tr('no_fav_hotels') ?? "No Favorite Hotels",
          context.tr('fav_hotels_subtitle') ??
              "Hotels you save will appear here.");
    }

    return FutureBuilder<List<Hotel>>(
      future: _fetchHotelsChunked(ids),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildSkeletonLoader();
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }

        final hotels = snapshot.data!;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: hotels.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: ListingCard.fromHotel(hotel: hotels[index]),
            );
          },
        );
      },
    );
  }

  // --- ✅ SUPABASE API FETCHER FOR HOTELS ---
  Future<List<Hotel>> _fetchHotelsChunked(List<String> ids) async {
    if (ids.isEmpty) return [];
    
    // Fetch all favorited hotels concurrently from the API
    final futures = ids.map((id) => ApiService.getHotelById(id)).toList();
    final results = await Future.wait(futures);
    
    // Filter out nulls
    return results.whereType<Hotel>().toList();
  }

  // --- SKELETON LOADING (SHIMMER) ---
  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 4, // Show 4 fake items
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              height: 250, // Approximate height of ListingCard
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Fake Image
                  Container(
                    height: 160,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Fake Title
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    child:
                        Container(height: 20, width: 200, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  // Fake Subtitle
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    child:
                        Container(height: 16, width: 150, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --- EMPTY STATE HELPER ---
  Widget _buildEmptyState(String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.favorite_border_rounded,
                size: 60, color: Colors.grey),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}

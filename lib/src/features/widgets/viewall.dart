// lib/src/features/propert/screens/viewall.dart

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/profile/agent.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/widgets/property_card.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';
//import 'package:guriup/src/features/profile/agents/profile.dart'; // Adjust if agent profile route differs

class ViewAllScreen extends StatefulWidget {
  final String initialMode; // 'featured', 'latest', or 'agents'
  final String pageTitle;

  const ViewAllScreen({
    super.key,
    required this.initialMode,
    required this.pageTitle,
  });

  @override
  State<ViewAllScreen> createState() => _ViewAllScreenState();
}

class _ViewAllScreenState extends State<ViewAllScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  // Pagination & Data State
  List<dynamic> _items = []; // Can hold Property or Agent maps
  bool _isLoading = true; // ✅ Removed DocumentSnapshot
  bool _isLoadingMore = false;
  bool _hasMore = true;
  final int _limit = 10;

  LocationResult? _selectedLocation;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchData(isRefresh: true);

    // Add scroll listener for pagination
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        if (!_isLoadingMore && _hasMore) {
          _fetchData(isRefresh: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() => _searchQuery = value.trim().toLowerCase());
      _fetchData(isRefresh: true);
    });
  }

  Future<void> _openLocationSelector() async {
    final LocationResult? result = await LocationSelectorSheet.show(context);
    if (result != null) {
      setState(() => _selectedLocation = result);
      _fetchData(isRefresh: true);
    }
  }

  Future<void> _fetchData({required bool isRefresh}) async {
    if (isRefresh) {
      setState(() {
        _isLoading = true;
        _hasMore = true;
        _items.clear();
      });
    } else {
      setState(() => _isLoadingMore = true);
    }

    try {
      final int targetLimit = isRefresh ? _limit : _items.length + _limit;
      List<dynamic> newItems = [];

      // ✅ 1. FETCH AGENTS VIA API
      if (widget.initialMode == 'agents') {
        newItems = await ApiService.getAgents(limit: targetLimit);
        
        if (_searchQuery.isNotEmpty) {
          newItems = newItems.where((a) {
            final name = (a['businessName'] ?? a['agencyName'] ?? a['name'] ?? '').toString().toLowerCase();
            return name.contains(_searchQuery);
          }).toList();
        }
      } 
      // ✅ 2. FETCH PROPERTIES VIA API
      else {
        final isFeatured = widget.initialMode == 'featured';
        newItems = await ApiService.getProperties(
          city: _selectedLocation?.city,
          limit: targetLimit,
          featured: isFeatured,
        );

        if (_searchQuery.isNotEmpty) {
          newItems = newItems.where((p) {
            Property prop = p as Property;
            return prop.title.toLowerCase().contains(_searchQuery) ||
                prop.city.toLowerCase().contains(_searchQuery) ||
                prop.area.toLowerCase().contains(_searchQuery);
          }).toList();
        }
      }

      if (mounted) {
        setState(() {
          _items = newItems; // API returns the full list 0 -> targetLimit
          _hasMore = newItems.length >= targetLimit; // If it returned fewer, we hit the end
        });
      }
    } catch (e) {
      debugPrint("Error fetching ViewAll data: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Network Error: $e"),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.white, // Smart white status bar
        statusBarIconBrightness: Brightness.dark, // Black icons
        systemNavigationBarColor: theme.scaffoldBackgroundColor,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              _buildTopHeader(theme),
              _buildLocationChipRow(theme),
              _buildResultsHeader(theme),
              Expanded(child: _buildMainList(theme)),
            ],
          ),
        ),
      ),
    );
  }

  // --- 1. Top Header with Back Button & Search ---
  Widget _buildTopHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          // Custom Back Button
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Icon(Icons.arrow_back_ios_new_rounded,
                  color: theme.primaryColor, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          // Search Input
          Expanded(
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: GoogleFonts.poppins(
                    fontSize: 14, color: theme.textTheme.bodyLarge?.color),
                decoration: InputDecoration(
                  hintText: context.tr('search_placeholder') ?? 'Search...',
                  hintStyle: GoogleFonts.poppins(
                      fontSize: 13, color: Colors.grey[500]),
                  prefixIcon: Icon(Icons.search_rounded,
                      color: Colors.grey[400], size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- 2. Location Chip Row (No Filters) ---
  Widget _buildLocationChipRow(ThemeData theme) {
    if (widget.initialMode == 'agents')
      return const SizedBox.shrink(); // Hide location for agents if not needed

    final bool isLocationActive = _selectedLocation != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: _openLocationSelector,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isLocationActive
                    ? theme.primaryColor.withOpacity(0.1)
                    : theme.cardColor,
                border: Border.all(
                    color: isLocationActive
                        ? theme.primaryColor
                        : theme.dividerColor.withOpacity(0.5)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.location_on_rounded,
                      size: 16,
                      color: isLocationActive
                          ? theme.primaryColor
                          : Colors.grey[600]),
                  const SizedBox(width: 6),
                  Text(
                    _selectedLocation?.district ??
                        _selectedLocation?.city ??
                        context.tr('select_location') ??
                        'Location',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: isLocationActive
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isLocationActive
                            ? theme.primaryColor
                            : theme.textTheme.bodyMedium?.color),
                  ),
                  if (isLocationActive) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () {
                        setState(() => _selectedLocation = null);
                        _fetchData(isRefresh: true);
                      },
                      child: Icon(Icons.close_rounded,
                          size: 14, color: theme.primaryColor),
                    )
                  ]
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. Results Header & Count ---
  Widget _buildResultsHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.pageTitle,
            style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: theme.textTheme.bodyLarge?.color),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: theme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Text(
              "${_items.length} ${context.tr('found') ?? 'Found'}",
              style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.primaryColor),
            ),
          )
        ],
      ),
    );
  }

  // --- 4. Main List / Grid ---
  Widget _buildMainList(ThemeData theme) {
    if (_isLoading) {
      if (widget.initialMode == 'agents') {
        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: 100 + MediaQuery.of(context).padding.bottom),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.85,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: 6, // Show 6 skeleton agents
          itemBuilder: (context, index) => const _SkeletonAgentCard(),
        );
      } else {
        return ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: 100 + MediaQuery.of(context).padding.bottom),
          itemCount: 4, // Show 4 skeleton properties
          itemBuilder: (context, index) => const Padding(
            padding: EdgeInsets.only(bottom: 16.0),
            child: _SkeletonPropertyCard(),
          ),
        );
      }
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(context.tr('no_results') ?? 'No items found',
                style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );
    }

    // AGENTS: 2-Column Grid
    if (widget.initialMode == 'agents') {
      return GridView.builder(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 100 + MediaQuery.of(context).padding.bottom),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.85,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length)
            return Center(
                child: CircularProgressIndicator(color: theme.primaryColor));
          return _buildAgentCardGrid(_items[index], theme);
        },
      );
    }
    // PROPERTIES: Vertical List
    else {
      return ListView.builder(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 100 + MediaQuery.of(context).padding.bottom),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                    child:
                        CircularProgressIndicator(color: theme.primaryColor)));
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: PropertyCard(property: _items[index]),
          );
        },
      );
    }
  }

  // Dedicated UI for Agent in a Grid
  Widget _buildAgentCardGrid(Map<String, dynamic> data, ThemeData theme) {
    final propertiesText = context.tr('properties') ?? 'Properties';

    return GestureDetector(
      onTap: () {
        if (data['userid'] != null) {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => AgentProfileScreen(agentId: data['userid'])));
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: theme.brightness == Brightness.dark
              ? Border.all(color: Colors.white10)
              : null,
          boxShadow: [
            if (theme.brightness == Brightness.light)
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 35,
                  backgroundImage:
                      CachedNetworkImageProvider(data['profileImageUrl'] ?? ''),
                  backgroundColor: theme.primaryColor.withOpacity(0.1),
                  child: data['profileImageUrl'] == null ||
                          data['profileImageUrl'].isEmpty
                      ? Icon(Icons.person, color: theme.primaryColor, size: 30)
                      : null,
                ),
                Positioned(
                  bottom: 0,
                  right: -4,
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.verified,
                        color: Colors.blue, size: 20),
                  ),
                )
              ],
            ),
            const SizedBox(height: 12),
            Text(
              data['agencyName'] ?? data['name'] ?? 'Agent',
              style: GoogleFonts.poppins(
                  fontSize: 14, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              "${data['totalListings'] ?? 0} $propertiesText",
              style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 32,
              child: OutlinedButton(
                onPressed: () {
                  if (data['userid'] != null) {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                AgentProfileScreen(agentId: data['userid'])));
                  }
                },
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: theme.primaryColor),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(context.tr('view_btn') ?? 'View',
                    style: GoogleFonts.poppins(
                        fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }
}

// --- SKELETON LOADER CLASSES ---
class _SkeletonPropertyCard extends StatefulWidget {
  const _SkeletonPropertyCard();
  @override
  State<_SkeletonPropertyCard> createState() => _SkeletonPropertyCardState();
}

class _SkeletonPropertyCardState extends State<_SkeletonPropertyCard>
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double safeOpacity = (0.5 + (0.5 * _controller.value)).clamp(0.0, 1.0);
        return Opacity(
          opacity: safeOpacity,
          child: Container(
            height: 330.0,
            decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.withOpacity(0.1))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    height: 200,
                    decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)))),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                          height: 15,
                          width: 150,
                          decoration: BoxDecoration(
                              color: baseColor,
                              borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 10),
                      Container(
                          height: 12,
                          width: 100,
                          decoration: BoxDecoration(
                              color: baseColor,
                              borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 15),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                              height: 15,
                              width: 60,
                              decoration: BoxDecoration(
                                  color: baseColor,
                                  borderRadius: BorderRadius.circular(4))),
                          Container(
                              height: 25,
                              width: 60,
                              decoration: BoxDecoration(
                                  color: baseColor,
                                  borderRadius: BorderRadius.circular(6))),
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
    );
  }
}

class _SkeletonAgentCard extends StatefulWidget {
  const _SkeletonAgentCard();
  @override
  State<_SkeletonAgentCard> createState() => _SkeletonAgentCardState();
}

class _SkeletonAgentCardState extends State<_SkeletonAgentCard>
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double safeOpacity = (0.5 + (0.5 * _controller.value)).clamp(0.0, 1.0);
        return Opacity(
          opacity: safeOpacity,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.withOpacity(0.1))),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(radius: 35, backgroundColor: baseColor),
                const SizedBox(height: 12),
                Container(
                    height: 14,
                    width: 80,
                    decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 8),
                Container(
                    height: 10,
                    width: 50,
                    decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: BorderRadius.circular(4))),
                const Spacer(),
                Container(
                    height: 32,
                    width: double.infinity,
                    decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: BorderRadius.circular(8))),
              ],
            ),
          ),
        );
      },
    );
  }
}

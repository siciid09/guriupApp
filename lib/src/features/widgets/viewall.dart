// lib/src/features/propert/screens/viewall.dart

import 'dart:async';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:guriup/src/features/profile/agent.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/widgets/latest_property_card.dart';
import 'package:guriup/src/features/widgets/property_card.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';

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
  bool _isLoading = true; 
  bool _isLoadingMore = false;
  bool _hasMore = true;
  final int _limit = 10;

  LocationResult? _selectedLocation;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchData(isRefresh: true);

    // Add scroll listener for seamless pagination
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

  // ✅ FIXED & BULLETPROOFED DATA FETCHING
  Future<void> _fetchData({required bool isRefresh}) async {
    if (isRefresh) {
      setState(() {
        _isLoading = true;
        _hasMore = true;
        _items.clear();
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() => _isLoadingMore = true);
    }

    try {
      final int targetLimit = isRefresh ? _limit : _items.length + _limit;
      List<dynamic> newItems = [];

      // 1. FETCH AGENTS VIA API
      if (widget.initialMode == 'agents') {
        final agentsRaw = await ApiService.getAgents(limit: targetLimit);
        newItems = List<dynamic>.from(agentsRaw);
        
        if (_searchQuery.isNotEmpty) {
          newItems = newItems.where((a) {
            final name = (a['businessName'] ?? a['agencyName'] ?? a['name'] ?? '').toString().toLowerCase();
            return name.contains(_searchQuery);
          }).toList();
        }
      } 
      // 2. FETCH PROPERTIES VIA API
      else {
        final isFeatured = widget.initialMode == 'featured';
        final propertiesRaw = await ApiService.getProperties(
          city: _selectedLocation?.city,
          limit: targetLimit,
          featured: isFeatured,
        );
        newItems = List<dynamic>.from(propertiesRaw);

        if (_searchQuery.isNotEmpty) {
          newItems = newItems.where((p) {
            if (p is! Property) return false;
            return p.title.toLowerCase().contains(_searchQuery) ||
                   p.city.toLowerCase().contains(_searchQuery) ||
                   p.area.toLowerCase().contains(_searchQuery);
          }).toList();
        }
      }

      if (mounted) {
        setState(() {
          _items = newItems;
          // Safely check if we should stop paginating
          _hasMore = newItems.length >= targetLimit;
        });
      }
    } catch (e) {
      debugPrint("Error fetching ViewAll data: $e");
      if (mounted && !isRefresh) {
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
      // ✅ FIXED: True adaptive status bar that works flawlessly in Dark Mode
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: theme.scaffoldBackgroundColor,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              _buildTopHeader(theme, isDark),
              _buildLocationChipRow(theme),
              _buildResultsHeader(theme),
              Expanded(child: _buildMainList(theme, isDark)),
            ],
          ),
        ),
      ),
    );
  }

  // --- 1. SUPER MODERN TOP HEADER ---
  Widget _buildTopHeader(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          // Elegant Back Button
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))
                ],
              ),
              child: Icon(Icons.arrow_back_ios_new_rounded, color: theme.primaryColor, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          // Sleek Search Input
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: GoogleFonts.poppins(fontSize: 14, color: theme.textTheme.bodyLarge?.color),
                decoration: InputDecoration(
                  hintText: context.tr('search_placeholder') ?? 'Search...',
                  hintStyle: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[500]),
                  prefixIcon: Icon(Icons.search_rounded, color: Colors.grey[400], size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- 2. LOCATION CHIP ---
  Widget _buildLocationChipRow(ThemeData theme) {
    if (widget.initialMode == 'agents') return const SizedBox.shrink();

    final bool isLocationActive = _selectedLocation != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: _openLocationSelector,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isLocationActive ? theme.primaryColor.withOpacity(0.1) : theme.cardColor,
                border: Border.all(
                    color: isLocationActive ? theme.primaryColor.withOpacity(0.5) : theme.dividerColor.withOpacity(0.1)),
                borderRadius: BorderRadius.circular(24), // Pill shape
              ),
              child: Row(
                children: [
                  Icon(Icons.location_on_rounded, size: 16, color: isLocationActive ? theme.primaryColor : Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    _selectedLocation?.district ?? _selectedLocation?.city ?? context.tr('select_location') ?? 'Location',
                    style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: isLocationActive ? FontWeight.w600 : FontWeight.w500,
                        color: isLocationActive ? theme.primaryColor : theme.textTheme.bodyMedium?.color),
                  ),
                  if (isLocationActive) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() => _selectedLocation = null);
                        _fetchData(isRefresh: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.2), shape: BoxShape.circle),
                        child: Icon(Icons.close_rounded, size: 12, color: theme.primaryColor),
                      ),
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

  // --- 3. RESULTS HEADER ---
  Widget _buildResultsHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.pageTitle,
            style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color, letterSpacing: -0.5),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Text(
              "${_items.length} ${context.tr('found') ?? 'Found'}",
              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: theme.primaryColor),
            ),
          )
        ],
      ),
    );
  }

  // --- 4. MAIN LIST (PROPERTIES OR AGENTS) ---
  Widget _buildMainList(ThemeData theme, bool isDark) {
    if (_isLoading) {
      if (widget.initialMode == 'agents') {
        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 100 + MediaQuery.of(context).padding.bottom),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.82,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: 6, 
          itemBuilder: (context, index) => const _SkeletonAgentCard(),
        );
      } else {
        return ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 100 + MediaQuery.of(context).padding.bottom),
          itemCount: 4, 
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
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(Icons.search_off_rounded, size: 50, color: theme.primaryColor),
            ),
            const SizedBox(height: 20),
            Text(context.tr('no_results') ?? 'No items found', style: GoogleFonts.poppins(fontSize: 18, color: theme.textTheme.bodyLarge?.color, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text("Try adjusting your search or location filters.", style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[500])),
          ],
        ),
      );
    }

    // AGENTS: 2-Column Grid
    if (widget.initialMode == 'agents') {
      return GridView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 100 + MediaQuery.of(context).padding.bottom),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.78, // Adjusted for the modern button
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Center(child: CircularProgressIndicator(color: theme.primaryColor));
          }
          return _buildAgentCardGrid(_items[index], theme, isDark);
        },
      );
    }
    // PROPERTIES: 2-Column Responsive Grid (Modern 2-Card Layout)
    else {
      return GridView.builder(
        controller: _scrollController,
        clipBehavior: Clip.none,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: 100 + MediaQuery.of(context).padding.bottom,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          // ✅ FIXED: Increased from 310 to 380. The modern PropertyCard 
          // requires at least 350px. Giving it 380px prevents the blank screen collapse!
          mainAxisExtent: 380, 
        ),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Center(
              child: CircularProgressIndicator(color: theme.primaryColor),
            );
          }
          final property = _items[index] as Property;
          
          // ✅ Safely render the correct card based on the category
          if (widget.initialMode == 'latest') {
            return LatestPropertyCard(property: property);
          }
          return PropertyCard(property: property);
        },
      );
    }
  }

  // --- SUPER MODERN AGENT CARD ---
  Widget _buildAgentCardGrid(Map<String, dynamic> data, ThemeData theme, bool isDark) {
    final propertiesText = context.tr('properties') ?? 'Properties';
    // ✅ Safely extract agent ID regardless of API schema
    final String? agentId = (data['userid'] ??
            data['id'] ??
            data['userId'] ??
            data['_id'] ??
            data['uid'] ??
            data['firebaseUid'])
        ?.toString();

    final String displayName = data['agencyName'] ??
        data['businessName'] ??
        data['name'] ??
        data['fullName'] ??
        'Agent';

    final String? photoUrl = data['profileImageUrl'] ??
        data['photoUrl'] ??
        data['avatar'];

    final int listingCount = data['uploadedProperties'] ??
        data['totalProperties'] ??
        data['totalListings'] ??
        0;

    void openProfile() {
      if (agentId != null && agentId.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AgentProfileScreen(agentId: agentId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Agent profile details unavailable.")),
        );
      }
    }

    return GestureDetector(
      onTap: openProfile,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04)),
          boxShadow: [
            if (!isDark)
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 6))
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
                    border: Border.all(color: theme.primaryColor.withOpacity(0.2), width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 32,
                    backgroundImage: CachedNetworkImageProvider(data['profileImageUrl'] ?? ''),
                    backgroundColor: theme.primaryColor.withOpacity(0.1),
                    child: data['profileImageUrl'] == null || data['profileImageUrl'].isEmpty
                        ? Icon(Icons.person, color: theme.primaryColor, size: 28)
                        : null,
                  ),
                ),
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    decoration: BoxDecoration(color: theme.cardColor, shape: BoxShape.circle),
                    padding: const EdgeInsets.all(2),
                    child: const Icon(Icons.verified, color: Colors.blue, size: 20),
                  ),
                )
              ],
            ),
            const SizedBox(height: 12),
            Text(
              displayName,
              style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              "$listingCount $propertiesText",
              style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: ElevatedButton(
                onPressed: openProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor.withOpacity(0.1),
                  foregroundColor: theme.primaryColor,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(context.tr('view_btn') ?? 'View Profile', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold)),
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

class _SkeletonPropertyCardState extends State<_SkeletonPropertyCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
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
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    height: 200,
                    decoration: BoxDecoration(color: baseColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(24)))),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 15, width: 150, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 10),
                      Container(height: 12, width: 100, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 15),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(height: 15, width: 60, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(4))),
                          Container(height: 25, width: 60, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(6))),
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

class _SkeletonAgentCardState extends State<_SkeletonAgentCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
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
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04))),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(radius: 32, backgroundColor: baseColor),
                const SizedBox(height: 12),
                Container(height: 14, width: 80, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 8),
                Container(height: 10, width: 50, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(4))),
                const Spacer(),
                Container(height: 36, width: double.infinity, decoration: BoxDecoration(color: baseColor, borderRadius: BorderRadius.circular(12))),
              ],
            ),
          ),
        );
      },
    );
  }
}
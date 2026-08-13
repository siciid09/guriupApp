import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // REQUIRED FOR INDEX BUTTON

import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/listing_card.dart'; // Uses your unified ListingCard

class LatestPropertiesScreen extends StatefulWidget {
  const LatestPropertiesScreen({super.key});

  @override
  State<LatestPropertiesScreen> createState() => _LatestPropertiesScreenState();
}

class _LatestPropertiesScreenState extends State<LatestPropertiesScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<Property> _properties = [];
  DocumentSnapshot? _lastDocument;

  bool _isLoading = false;
  bool _hasMoreData = true;

  // States for the Firebase Index Error
  String? _errorMessage;
  String? _indexErrorUrl;

  @override
  void initState() {
    super.initState();
    _fetchProperties();

    // Listen for scrolling to the bottom to load more
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoading &&
          _hasMoreData) {
        _fetchProperties();
      }
    });
  }

  Future<void> _fetchProperties() async {
    if (_isLoading || !_hasMoreData) return;
    setState(() => _isLoading = true);

    try {
      // 1. Fetch 15 properties at a time (Fixes the Bankrupt Bug)
      Query query = FirebaseFirestore.instance
          .collection('property')
          .where('isArchived', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .limit(25); // Increased to account for local filtering

      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      final snapshot = await query.get();

      if (snapshot.docs.isEmpty) {
        if (mounted) {
          setState(() {
            _hasMoreData = false;
            _isLoading = false;
          });
        }
        return;
      }

      _lastDocument = snapshot.docs.last;

      List<Property> newProperties = snapshot.docs
          .map((doc) => Property.fromFirestore(doc))
          .where(
              (p) => p.status != 'sold') // Local filter prevents Firebase crash
          .toList();

      if (mounted) {
        setState(() {
          _properties.addAll(newProperties);

          // ✅ FIX: Prioritize Premium & Pro listings at the top of the feed across all loaded pages
          _properties.sort((a, b) {
            final aIsPro = a.planTier != 'free';
            final bIsPro = b.planTier != 'free';

            if (aIsPro && !bIsPro) return -1;
            if (!aIsPro && bIsPro) return 1;

            // Fallback to sorting by newest first
            return b.createdAt.compareTo(a.createdAt);
          });

          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching properties: $e");

      // 2. Catch the missing index error and extract the URL
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
          // Extract the auto-generated Firebase link from the error message using Regex
          final urlMatch =
              RegExp(r'https://console\.firebase\.google\.com[^\s\]]+')
                  .firstMatch(_errorMessage!);
          _indexErrorUrl = urlMatch?.group(0);
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Helper widget to show the index button if an error occurs
  Widget _buildIndexErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Database Index Required',
                style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
            const SizedBox(height: 10),
            Text(_errorMessage ?? '',
                style: const TextStyle(fontSize: 10, color: Colors.grey),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (_indexErrorUrl != null)
              ElevatedButton.icon(
                icon: const Icon(Icons.build),
                label: const Text('Auto-Create Index in Firebase'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white),
                onPressed: () async {
                  final uri = Uri.parse(_indexErrorUrl!);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('latest_properties')), // Localized Title
      ),
      body: _indexErrorUrl != null || _errorMessage != null
          ? _buildIndexErrorWidget() // Show the Auto-Generate button if index is missing
          : _properties.isEmpty && _isLoading
              ? ListView.builder(
                  padding: const EdgeInsets.all(16.0),
                  itemCount: 4, // Show 4 skeletons while loading
                  itemBuilder: (context, index) => const Padding(
                    padding: EdgeInsets.only(bottom: 16.0),
                    child: _SkeletonPropertyCard(),
                  ),
                )
              : _properties.isEmpty
                  ? Center(child: Text(context.tr('no_properties_found_yet')))
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16.0),
                      itemCount: _properties.length + (_hasMoreData ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _properties.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16.0),
                          child: ListingCard.fromProperty(
                              property: _properties[index]),
                        );
                      },
                    ),
    );
  }
}

// --- SKELETON LOADER CLASS ---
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

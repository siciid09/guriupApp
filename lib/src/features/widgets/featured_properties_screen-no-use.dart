import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/widgets/property_card.dart'; // Ensure correct import for PropertyCard
import 'package:guriup/src/features/propert/models/property_model.dart';

class FeaturedPropertiesScreen extends StatefulWidget {
  const FeaturedPropertiesScreen({super.key});

  @override
  State<FeaturedPropertiesScreen> createState() =>
      _FeaturedPropertiesScreenState();
}

class _FeaturedPropertiesScreenState extends State<FeaturedPropertiesScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<Property> _properties = [];
  DocumentSnapshot? _lastDocument;
  bool _isLoading = false;
  bool _hasMoreData = true;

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
      // ✅ UPGRADED: Multi-Tier Query (Zero N+1 reads)
      Query query = FirebaseFirestore.instance
          .collection('property')
          .where('isArchived', isEqualTo: false)
          .where('status', isNotEqualTo: 'sold')
          .where('featured', isEqualTo: true)
          .where('planTier', whereIn: ['pro', 'premium', 'agent_pro', 'admin'])
          .orderBy('status') // Needed for index consistency
          .orderBy('createdAt', descending: true)
          .limit(15);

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

      // Instant mapping from the sticker data
      List<Property> newProperties =
          snapshot.docs.map((doc) => Property.fromFirestore(doc)).toList();

      if (mounted) {
        setState(() {
          _properties.addAll(newProperties);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching properties: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('featured_properties')),
      ),
      body: _properties.isEmpty && _isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: 4, // Show 4 skeletons while loading
              itemBuilder: (context, index) => const Padding(
                padding: EdgeInsets.only(bottom: 16.0),
                child: _SkeletonPropertyCard(),
              ),
            )
          : _properties.isEmpty
              ? Center(child: Text(context.tr('no_featured_found')))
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
                      child: PropertyCard(property: _properties[index]),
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
        // Safely clamps the opacity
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

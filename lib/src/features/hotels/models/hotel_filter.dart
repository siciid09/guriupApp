// lib/src/features/hotels/screens/hotel_filter_sheet.dart

import 'package:flutter/material.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:intl/intl.dart';

// A model to hold the state of our filters
class HotelFilter {
  RangeValues priceRange;
  Set<String> amenities;
  double minRating;
  String? city;
  bool onlyPremium; // ✅ NEW: PlanTier filter

  HotelFilter({
    this.priceRange = const RangeValues(50, 1000),
    Set<String>? amenities,
    this.minRating = 3.0,
    this.city,
    this.onlyPremium = false, // ✅ Default to showing everyone
  }) : this.amenities = amenities ?? {};

  HotelFilter copy() {
    return HotelFilter(
      priceRange: priceRange,
      amenities: Set<String>.from(amenities),
      minRating: minRating,
      city: city,
      onlyPremium: onlyPremium,
    );
  }
}

class HotelFilterSheet extends StatefulWidget {
  const HotelFilterSheet({super.key});

  @override
  State<HotelFilterSheet> createState() => _HotelFilterSheetState();
}

class _HotelFilterSheetState extends State<HotelFilterSheet> {
  late HotelFilter _tempFilter;

  // Define available amenities
  final Map<String, IconData> allAmenities = {
    'Wi-Fi': Icons.wifi,
    'Swimming Pool': Icons.pool,
    'Gym': Icons.fitness_center,
    'Restaurant': Icons.restaurant,
    'Parking': Icons.local_parking,
    'Room Service': Icons.room_service,
    'Spa': Icons.spa,
    'Bar': Icons.local_bar,
    '24/7 Front Desk': Icons.support_agent,
  };

  @override
  void initState() {
    super.initState();
    // Initialize with default filters
    _tempFilter = HotelFilter();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: _buildAppBar(context, theme),
          body: ListView(
            padding: const EdgeInsets.all(20.0),
            children: [
              // ✅ NEW: Premium Filter Toggle
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Premium Partners Only',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Show only verified hotels and resorts'),
                secondary: const Icon(Icons.workspace_premium_rounded,
                    color: Colors.amber),
                value: _tempFilter.onlyPremium,
                activeColor: theme.primaryColor,
                onChanged: (val) =>
                    setState(() => _tempFilter.onlyPremium = val),
              ),
              const Divider(),
              const SizedBox(height: 16),
              _buildSectionTitle('Price Range (per night)', theme),
              _buildPriceSlider(theme),
              const SizedBox(height: 24),
              _buildSectionTitle('Amenities', theme),
              _buildAmenitiesGrid(theme),
              const SizedBox(height: 24),
              _buildSectionTitle('Hotel Rating', theme),
              _buildRatingSelector(theme),
            ],
          ),
          bottomNavigationBar: _buildBottomBar(context, theme),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context, ThemeData theme) {
    return AppBar(
      title: Text('Filters', style: theme.textTheme.headlineSmall),
      centerTitle: true,
      backgroundColor: theme.cardColor,
      elevation: 1,
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        TextButton(
          onPressed: () {
            setState(() {
              _tempFilter = HotelFilter(); // Reset to defaults
            });
          },
          child: Text('Reset',
              style: TextStyle(color: theme.primaryColor, fontSize: 16)),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Text(title,
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildPriceSlider(ThemeData theme) {
    final format = NumberFormat.compactCurrency(locale: 'en_US', symbol: '\$');
    return Column(
      children: [
        RangeSlider(
          values: _tempFilter.priceRange,
          min: 0,
          max: 2000,
          divisions: 40,
          activeColor: theme.primaryColor,
          labels: RangeLabels(
            format.format(_tempFilter.priceRange.start),
            format.format(_tempFilter.priceRange.end),
          ),
          onChanged: (values) {
            // ✅ FIX: Prevent red screen assertion crash if values cross
            if (values.start <= values.end) {
              setState(() {
                _tempFilter.priceRange = values;
              });
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(format.format(_tempFilter.priceRange.start),
                  style: theme.textTheme.bodyLarge),
              Text(format.format(_tempFilter.priceRange.end),
                  style: theme.textTheme.bodyLarge),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildAmenitiesGrid(ThemeData theme) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: allAmenities.entries.map((entry) {
        final isSelected = _tempFilter.amenities.contains(entry.key);
        return FilterChip(
          label: Text(entry.key),
          avatar: Icon(entry.value,
              color: isSelected ? Colors.white : theme.primaryColor, size: 18),
          selected: isSelected,
          onSelected: (bool selected) {
            setState(() {
              if (selected) {
                _tempFilter.amenities.add(entry.key);
              } else {
                _tempFilter.amenities.remove(entry.key);
              }
            });
          },
          selectedColor: theme.primaryColor,
          checkmarkColor: Colors.white,
          labelStyle: TextStyle(
              color:
                  isSelected ? Colors.white : theme.textTheme.bodyLarge?.color),
        );
      }).toList(),
    );
  }

  Widget _buildRatingSelector(ThemeData theme) {
    return Column(
      children: [
        Slider(
          value: _tempFilter.minRating,
          min: 1,
          max: 5,
          divisions: 4,
          activeColor: theme.primaryColor,
          label: '${_tempFilter.minRating.toStringAsFixed(1)}+ Stars',
          onChanged: (value) {
            setState(() {
              _tempFilter.minRating = value;
            });
          },
        ),
        Text('Rated ${_tempFilter.minRating.toStringAsFixed(1)} Stars & Up',
            style: theme.textTheme.bodyLarge)
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, ThemeData theme) {
    final bottomPadding =
        MediaQuery.of(context).padding.bottom; // ✅ Safe Area Fix
    return Container(
      // ✅ Dynamic bottom padding prevents overlap
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, bottomPadding > 0 ? bottomPadding + 16 : 32),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: theme.primaryColor,
          foregroundColor: theme.colorScheme.onPrimary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () {
          // Return the selected filters to the previous screen
          Navigator.pop(context, _tempFilter);
        },
        child: Text(context.tr('apply_filters'), // ✅ Localized
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

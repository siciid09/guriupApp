// lib/features/widgets/filter_sheet.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:guriup/src/features/propert/models/filter_model.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:provider/provider.dart';

class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key});

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<FilterProvider>(context, listen: false);
    _searchController.text = provider.tempFilters.keywords ?? '';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Get the current theme
    final theme = Theme.of(context);

    return Consumer<FilterProvider>(
      builder: (context, provider, child) {
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              appBar: _buildAppBar(context, provider, theme),
              body: ListView(
                padding: const EdgeInsets.all(20.0),
                children: [
                  _buildSectionTitle('Looking for...', theme),
                  _buildSaleTypeSelector(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Property Type', theme),
                  _buildPropertyTypeSelector(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Price Range (per month)', theme),
                  _buildPriceSlider(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Beds & Baths', theme),
                  _buildBedBathSelector(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Property Size (in sqm)', theme),
                  _buildSizeSlider(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Features', theme),
                  _buildFeatureSelector(provider, theme),
                  const SizedBox(height: 24),
                  _buildSectionTitle('Keywords', theme),
                  _buildSearchField(theme),
                ],
              ),
              bottomNavigationBar: _buildBottomBar(context, provider, theme),
            ),
          ),
        );
      },
    );
  }

  // --- WIDGET BUILDER METHODS ---

  AppBar _buildAppBar(
      BuildContext context, FilterProvider provider, ThemeData theme) {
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
            provider.clearTempFilters();
            _searchController.clear();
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

  Widget _buildSearchField(ThemeData theme) {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: 'e.g., Garage, Balcony, Near School',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
      ),
    );
  }

  Widget _buildSaleTypeSelector(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'rent', label: Text('For Rent')),
        ButtonSegment(value: 'sale', label: Text('For Sale')),
      ],
      selected: {filters.saleType},
      onSelectionChanged: (Set<String> newSelection) {
        provider
            .updateTempFilters(filters.copyWith(saleType: newSelection.first));
      },
      style: SegmentedButton.styleFrom(
        foregroundColor: theme.textTheme.bodyLarge?.color,
        selectedForegroundColor: theme.colorScheme.onPrimary,
        selectedBackgroundColor: theme.primaryColor,
      ),
    );
  }

  Widget _buildPropertyTypeSelector(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    // --- PHASE 2 ADDITION (EXPANDED LIST OF PROPERTY TYPES) ---
    final List<String> propertyTypes = [
      'House',
      'Apartment',
      'Villa',
      'Bungalow',
      'Office',
      'Land',
      'Studio',
      'Business',
      'Hall',
      'Mall',
      'Building'
    ];
    // --- END PHASE 2 ADDITION ---

    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: propertyTypes.map((type) {
        final isSelected = filters.propertyTypes.contains(type);
        return ChoiceChip(
          label: Text(type),
          selected: isSelected,
          onSelected: (bool selected) {
            final newTypes = List<String>.from(filters.propertyTypes);
            if (selected) {
              newTypes.add(type);
            } else {
              newTypes.remove(type);
            }
            provider
                .updateTempFilters(filters.copyWith(propertyTypes: newTypes));
          },
          selectedColor: theme.primaryColor,
          labelStyle: TextStyle(
            color: isSelected
                ? theme.colorScheme.onPrimary
                : theme.textTheme.bodyLarge?.color,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPriceSlider(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    final format = NumberFormat.compactCurrency(locale: 'en_US', symbol: '\$');
    return Column(
      children: [
        RangeSlider(
          values: RangeValues(filters.minPrice ?? 0, filters.maxPrice ?? 5000),
          min: 0,
          max: 5000,
          divisions: 50,
          activeColor: theme.primaryColor,
          labels: RangeLabels(
            format.format(filters.minPrice ?? 0),
            format.format(filters.maxPrice ?? 5000),
          ),
          onChanged: (values) {
            provider.updateTempFilters(filters.copyWith(
              minPrice: values.start,
              maxPrice: values.end,
            ));
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(format.format(filters.minPrice ?? 0),
                  style: theme.textTheme.bodyLarge),
              Text(format.format(filters.maxPrice ?? 5000),
                  style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSizeSlider(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    return Column(
      children: [
        Slider(
          value: filters.minSize ?? 50,
          min: 50,
          max: 1000,
          divisions: 19,
          activeColor: theme.primaryColor,
          label: '${(filters.minSize ?? 50).round()} sqm',
          onChanged: (value) {
            provider.updateTempFilters(filters.copyWith(minSize: value));
          },
        ),
        Text('At least ${(filters.minSize ?? 50).round()} sqm',
            style: theme.textTheme.bodyLarge)
      ],
    );
  }

  Widget _buildBedBathSelector(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    return Row(
      children: [
        Expanded(
          child: _buildCounter(
            theme: theme,
            label: 'Beds',
            value: filters.minBedrooms ?? 0,
            onChanged: (value) {
              provider.updateTempFilters(
                  filters.copyWith(minBedrooms: value == 0 ? null : value));
            },
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildCounter(
            theme: theme,
            label: 'Baths',
            value: filters.minBathrooms ?? 0,
            onChanged: (value) {
              provider.updateTempFilters(
                  filters.copyWith(minBathrooms: value == 0 ? null : value));
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCounter({
    required ThemeData theme,
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(6, (index) {
            final number = index; // 0 to 5
            final isSelected = value == number;
            return GestureDetector(
              onTap: () => onChanged(number),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSelected ? theme.primaryColor : theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: Center(
                  child: Text(
                    number == 0 ? 'Any' : '$number+',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? theme.colorScheme.onPrimary
                          : theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildFeatureSelector(FilterProvider provider, ThemeData theme) {
    final filters = provider.tempFilters;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        ChoiceChip(
          label: const Text('Furnished'),
          selected: filters.isFurnished == true,
          onSelected: (selected) {
            provider.updateTempFilters(
                filters.copyWith(isFurnished: selected ? true : null));
          },
          selectedColor: theme.primaryColor,
          labelStyle: TextStyle(
            color: (filters.isFurnished == true)
                ? theme.colorScheme.onPrimary
                : theme.textTheme.bodyLarge?.color,
          ),
        ),
        ChoiceChip(
          label: const Text('Gated'),
          selected: filters.hasGate == true,
          onSelected: (selected) {
            provider.updateTempFilters(
                filters.copyWith(hasGate: selected ? true : null));
          },
          selectedColor: theme.primaryColor,
          labelStyle: TextStyle(
            color: (filters.hasGate == true)
                ? theme.colorScheme.onPrimary
                : theme.textTheme.bodyLarge?.color,
          ),
        ),
      ],
    );
  }

  // UPDATED: Apply button logic
  Widget _buildBottomBar(
      BuildContext context, FilterProvider provider, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
          // 1. Update the temporary filters with the keyword from the text field.
          provider.updateTempFilters(
              provider.tempFilters.copyWith(keywords: _searchController.text));
          // 2. Pop the sheet and return 'true' to signal that filters were set.
          // The home screen will now handle the application of these filters.
          Navigator.pop(context, true);
        },
        child: const Text('Apply Filters',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

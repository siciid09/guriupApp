// lib/src/features/widgets/location_selector_sheet.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

// ✅ YOUR LANGUAGE PROVIDER
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';

/// A data class to hold the final selection.
class LocationResult {
  final String? country;
  final String? city;
  final String? district;

  LocationResult({this.country, this.city, this.district});

  @override
  String toString() =>
      'LocationResult(country: $country, city: $city, district: $district)';
}

/// The reusable modern bottom sheet.
class LocationSelectorSheet extends StatefulWidget {
  const LocationSelectorSheet({super.key});

  /// Helper method to easily call this sheet from anywhere.
  static Future<LocationResult?> show(BuildContext context) {
    return showModalBottomSheet<LocationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const LocationSelectorSheet(),
    );
  }

  @override
  State<LocationSelectorSheet> createState() => _LocationSelectorSheetState();
}

// ✅ FIX: ENUM IS NOW OUTSIDE THE CLASS
enum SelectionStep { country, city, district }

class _LocationSelectorSheetState extends State<LocationSelectorSheet> {
  SelectionStep _currentStep = SelectionStep.country;

  // Selected values
  String? _selectedCountryId;
  String? _selectedCountryName;

  String? _selectedCityId;
  String? _selectedCityName;

  // Data lists
  List<Map<String, dynamic>> _items = []; // ✅ REPLACED DocumentSnapshot with Map
  bool _isLoading = true;
  String? _errorMessageKey;

  @override
  void initState() {
    super.initState();
    _fetchCountries();
  }

  // --- API QUERIES ---

  Future<void> _fetchCountries() async {
    setState(() {
      _isLoading = true;
      _errorMessageKey = null;
    });
    try {
      final items = await ApiService.getCountries();
      setState(() {
        _items = items;
        _isLoading = false;
        _currentStep = SelectionStep.country;
      });
    } catch (e) {
      setState(() {
        _errorMessageKey = "error_load_countries";
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchCities(String countryId, String countryName) async {
    setState(() {
      _isLoading = true;
      _errorMessageKey = null;
      _selectedCountryId = countryId;
      _selectedCountryName = countryName;
    });
    try {
      final items = await ApiService.getCities(countryId);

      setState(() {
        _items = items;
        _isLoading = false;
        _currentStep = SelectionStep.city;
      });
    } catch (e) {
      setState(() {
        _errorMessageKey = "error_load_cities";
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchDistricts(String cityId, String cityName) async {
    setState(() {
      _isLoading = true;
      _errorMessageKey = null;
      _selectedCityId = cityId;
      _selectedCityName = cityName;
    });
    try {
      final items = await ApiService.getDistricts(cityId);

      if (items.isEmpty) {
        _finishSelection(districtName: null);
        return;
      }

      setState(() {
        _items = items;
        _isLoading = false;
        _currentStep = SelectionStep.district;
      });
    } catch (e) {
      setState(() {
        _errorMessageKey = "error_load_districts";
        _isLoading = false;
      });
    }
  }

  // --- ACTIONS ---

  void _handleSelection(Map<String, dynamic> data) {
    final id = data['id'] ?? data['_id'] ?? '';
    final name = data['name'] ?? id;

    if (_currentStep == SelectionStep.country) {
      _fetchCities(id, name);
    } else if (_currentStep == SelectionStep.city) {
      _fetchDistricts(id, name);
    } else if (_currentStep == SelectionStep.district) {
      _finishSelection(districtName: name);
    }
  }

  void _handleBack() {
    if (_currentStep == SelectionStep.district) {
      _fetchCities(_selectedCountryId!, _selectedCountryName!);
    } else if (_currentStep == SelectionStep.city) {
      _fetchCountries();
    }
  }

  void _finishSelection({String? districtName}) {
    final result = LocationResult(
      country: _selectedCountryName,
      city: _selectedCityName,
      district: districtName,
    );
    Navigator.of(context).pop(result);
  }

  // --- UI BUILDERS WITH LOCALIZATION ---

  String _headerTitle(BuildContext context) {
    switch (_currentStep) {
      case SelectionStep.country:
        return context.tr('select_country');
      case SelectionStep.city:
        return context.tr('select_city');
      case SelectionStep.district:
        return context.tr('select_district');
    }
  }

  String _headerSubtitle(BuildContext context) {
    switch (_currentStep) {
      case SelectionStep.country:
        return context.tr('where_looking');
      case SelectionStep.city:
        return "${context.tr('in_location')} $_selectedCountryName";
      case SelectionStep.district:
        return "${context.tr('in_location')} $_selectedCityName";
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // 👇 ADD KEYBOARD HEIGHT TO THE BOTTOM PADDING
    final bottomPadding = MediaQuery.of(context).padding.bottom +
        MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, controller) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomPadding),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Row(
                  children: [
                    if (_currentStep != SelectionStep.country)
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            size: 20),
                        onPressed: _handleBack,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      )
                    else
                      const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            _headerTitle(context),
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          Text(
                            _headerSubtitle(context),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _buildContent(theme, controller, context),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContent(
      ThemeData theme, ScrollController controller, BuildContext context) {
    if (_isLoading) {
      return Center(
          child: CircularProgressIndicator(color: theme.primaryColor));
    }

    if (_errorMessageKey != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 12),
            Text(context.tr(_errorMessageKey!),
                style: GoogleFonts.poppins(color: Colors.grey)),
            TextButton(
              onPressed: _currentStep == SelectionStep.country
                  ? _fetchCountries
                  : () => _handleBack(),
              child: Text(context.tr('retry')),
            )
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Text(context.tr('no_items_found'),
            style: GoogleFonts.poppins(color: Colors.grey)),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: ListView.separated(
        key: ValueKey<int>(_currentStep.index),
        controller: controller,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _items.length + 1, // ✅ +1 for the Clear Filter button
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          // ✅ ADDED: "All Locations" Clear Filter Button at the top
          if (index == 0) {
            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              leading: Icon(Icons.public, color: theme.primaryColor),
              title: Text(
                context.tr('all_locations') ?? 'All Locations (Clear Filter)',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: theme.primaryColor,
                ),
              ),
              onTap: () {
                // Returning nulls clears the filter in home.dart
                Navigator.of(context).pop(
                    LocationResult(country: null, city: null, district: null));
              },
            );
          }

          // ✅ FIX: _items is now a Map directly from the API, so we remove doc.data()
          final data = _items[index - 1]; 
          final name = data['name'] ?? context.tr('unknown') ?? 'Unknown';

          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: Text(
              name,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            trailing: Icon(
              _currentStep == SelectionStep.district
                  ? Icons.check_circle_outline
                  : Icons.arrow_forward_ios_rounded,
              size: 16,
              color: Colors.grey[400],
            ),
            onTap: () => _handleSelection(data), // ✅ FIXED: Changed 'doc' to 'data'
            hoverColor: theme.primaryColor.withOpacity(0.05),
          );
        },
      ),
    );
  }
}

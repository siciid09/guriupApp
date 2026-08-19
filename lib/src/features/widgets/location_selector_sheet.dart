// lib/src/features/widgets/location_selector_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

// ✅ ENUM IS OUTSIDE THE CLASS
enum SelectionStep { country, city, district }

/// The reusable modern bottom sheet.
class LocationSelectorSheet extends StatefulWidget {
  const LocationSelectorSheet({super.key});

  /// Helper method to easily call this sheet from anywhere.
  static Future<LocationResult?> show(BuildContext context) {
    return showModalBottomSheet<LocationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (context) => const LocationSelectorSheet(),
    );
  }

  @override
  State<LocationSelectorSheet> createState() => _LocationSelectorSheetState();
}

class _LocationSelectorSheetState extends State<LocationSelectorSheet> {
  SelectionStep _currentStep = SelectionStep.country;

  // Selected values
  String? _selectedCountryId;
  String? _selectedCountryName;

  String? _selectedCityId;
  String? _selectedCityName;

  // Data lists
  List<Map<String, dynamic>> _items = [];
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
    HapticFeedback.lightImpact();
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
    HapticFeedback.lightImpact();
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
    final bottomPadding = MediaQuery.of(context).padding.bottom +
        MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, controller) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomPadding),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                spreadRadius: 2,
              )
            ],
          ),
          child: Column(
            children: [
              _buildModernHeader(theme, context),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _buildContent(theme, controller, context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModernHeader(ThemeData theme, BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          bottom: BorderSide(color: Colors.grey.withOpacity(0.15), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Sleek Drag Indicator
          Container(
            width: 48,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.3),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Animated Back Button
              AnimatedOpacity(
                opacity: _currentStep != SelectionStep.country ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: _currentStep != SelectionStep.country
                    ? InkWell(
                        onTap: _handleBack,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.arrow_back_ios_new_rounded,
                              size: 18, color: theme.primaryColor),
                        ),
                      )
                    : const SizedBox(width: 38),
              ),
              const SizedBox(width: 16),
              // Titles
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _headerTitle(context),
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.bodyLarge?.color,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _headerSubtitle(context),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ),
              // Close Button
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded,
                      size: 20, color: theme.textTheme.bodyMedium?.color),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
      ThemeData theme, ScrollController controller, BuildContext context) {
    if (_isLoading) {
      return Center(
        key: const ValueKey('loading'),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: theme.primaryColor,
              strokeWidth: 3,
            ),
            const SizedBox(height: 16),
            Text(
              "Loading locations...",
              style: GoogleFonts.poppins(
                  color: Colors.grey[500], fontWeight: FontWeight.w500),
            )
          ],
        ),
      );
    }

    if (_errorMessageKey != null) {
      return Center(
        key: const ValueKey('error'),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off_rounded,
                  color: Colors.red, size: 40),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr(_errorMessageKey!),
              style: GoogleFonts.poppins(
                  color: theme.textTheme.bodyLarge?.color,
                  fontWeight: FontWeight.w600,
                  fontSize: 16),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _currentStep == SelectionStep.country
                  ? _fetchCountries
                  : () => _handleBack(),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('retry'),
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            )
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        key: const ValueKey('empty'),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off_rounded,
                size: 64, color: Colors.grey.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text(context.tr('no_items_found'),
                style: GoogleFonts.poppins(
                    color: Colors.grey[500],
                    fontWeight: FontWeight.w500,
                    fontSize: 16)),
          ],
        ),
      );
    }

    return ListView.builder(
      key: ValueKey<int>(_currentStep.index),
      controller: controller,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      itemCount: _items.length + 1, // +1 for the Clear Filter button
      itemBuilder: (context, index) {
        // --- Context-aware "Any Location" / Clear Filter button ---
        if (index == 0) {
          String title =
              context.tr('all_locations') ?? 'All Locations (Clear Filter)';
          IconData icon = Icons.public;

          if (_currentStep == SelectionStep.city) {
            title = "Any City in $_selectedCountryName";
            icon = Icons.location_city_rounded;
          } else if (_currentStep == SelectionStep.district) {
            title = "Any District in $_selectedCityName";
            icon = Icons.map_rounded;
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                if (_currentStep == SelectionStep.country) {
                  Navigator.of(context).pop(LocationResult(
                      country: null, city: null, district: null));
                } else if (_currentStep == SelectionStep.city) {
                  Navigator.of(context).pop(LocationResult(
                      country: _selectedCountryName,
                      city: null,
                      district: null));
                } else if (_currentStep == SelectionStep.district) {
                  Navigator.of(context).pop(LocationResult(
                      country: _selectedCountryName,
                      city: _selectedCityName,
                      district: null));
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.primaryColor.withOpacity(0.15),
                      theme.primaryColor.withOpacity(0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: theme.primaryColor.withOpacity(0.2), width: 1.5),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: theme.primaryColor, size: 22),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryColor,
                        ),
                      ),
                    ),
                    Icon(Icons.check_circle_rounded,
                        color: theme.primaryColor.withOpacity(0.5), size: 20),
                  ],
                ),
              ),
            ),
          );
        }

        // --- Standard List Items ---
        final data = _items[index - 1];
        final name = data['name'] ?? context.tr('unknown') ?? 'Unknown';

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => _handleSelection(data),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.05),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _currentStep == SelectionStep.district
                          ? Icons.add_location_alt_rounded
                          : Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
// lib/src/features/hotels/screens/hotel_filter_sheet.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:intl/intl.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart'; // ✅ Added Location Model Import

// ======================================================================
// 1. ADVANCED HOTEL FILTER MODEL (SUPABASE READY)
// ======================================================================
class HotelFilter {
  final RangeValues priceRange;
  final double minRating;
  final Set<String> amenities;
  final Set<String> hotelTypes;
  final Set<String> roomTypes;
  final Set<String> accessibility;
  final String sortBy;
  
  // ✅ Booking.com Style Parameters
  final LocationResult? location;
  final DateTime? checkInDate;
  final DateTime? checkOutDate;
  final int guests;
  final int roomsCount;
  final bool onlyPremium;

  HotelFilter({
    this.priceRange = const RangeValues(0, 2000),
    this.minRating = 0.0,
    this.amenities = const {},
    this.hotelTypes = const {},
    this.roomTypes = const {},
    this.accessibility = const {},
    this.sortBy = 'recommended',
    this.location,
    this.checkInDate,
    this.checkOutDate,
    this.guests = 1,
    this.roomsCount = 1,
    this.onlyPremium = false,
  });

  bool get isActive =>
      priceRange.start > 0 ||
      priceRange.end < 2000 ||
      minRating > 0 ||
      amenities.isNotEmpty ||
      hotelTypes.isNotEmpty ||
      roomTypes.isNotEmpty ||
      accessibility.isNotEmpty ||
      sortBy != 'recommended' ||
      onlyPremium ||
      location != null ||
      checkInDate != null ||
      guests > 1 ||
      roomsCount > 1;
}

// ======================================================================
// 2. MODERN BOOKING.COM STYLE FILTER SHEET UI
// ======================================================================
class HotelFilterSheet extends StatefulWidget {
  const HotelFilterSheet({super.key});

  @override
  State<HotelFilterSheet> createState() => _HotelFilterSheetState();
}

class _HotelFilterSheetState extends State<HotelFilterSheet> {
  static const Color kPrimaryBlue = Color(0xFF2563EB);
  static const Color kPrimaryOrange = Color(0xFFF59E0B); // Booking.com accent vibe

  // --- LOCAL STATE ---
  RangeValues _priceRange = const RangeValues(0, 2000);
  double _minRating = 0.0;
  String _selectedSortBy = 'recommended';
  bool _onlyPremium = false;
  
  // ✅ Core Booking State
  LocationResult? _selectedLocation;
  DateTime? _checkInDate;
  DateTime? _checkOutDate;
  int _guests = 1;
  int _rooms = 1;
  
  final Set<String> _selectedAmenities = {};
  final Set<String> _selectedHotelTypes = {};
  final Set<String> _selectedRoomTypes = {};
  final Set<String> _selectedAccessibility = {};

  final TextEditingController _minPriceCtrl = TextEditingController();
  final TextEditingController _maxPriceCtrl = TextEditingController();

  // --- DATA LISTS ---
  final Map<String, String> _sortOptions = {
    'recommended': 'Recommended',
    'price_asc': 'Price: Lowest to Highest',
    'price_desc': 'Price: Highest to Lowest',
    'rating_desc': 'Highest Rated',
    'newest': 'Newest Additions',
  };

  final List<String> _hotelTypes = ['Resort', 'Boutique', 'Business', 'Lodge', 'Motel', 'Luxury', 'Apart-Hotel', 'Villa'];
  final List<String> _roomTypes = ['Single', 'Double', 'Twin', 'Suite', 'Family', 'Presidential', 'Studio'];
  final List<String> _amenities = ['Free WiFi', 'Swimming Pool', 'Spa', 'Gym', 'Restaurant', 'Bar', 'Room Service', 'Airport Shuttle', 'Free Parking', 'Pet Friendly', '24/7 Front Desk'];
  final List<String> _accessibility = ['Wheelchair Accessible', 'Elevator', 'Roll-in Shower', 'Accessible Parking', 'Visual Alarms', 'Braille Signage'];
  final List<double> _ratingOptions = [0.0, 3.0, 4.0, 4.5, 5.0];

  @override
  void dispose() {
    _minPriceCtrl.dispose();
    _maxPriceCtrl.dispose();
    super.dispose();
  }

  // ✅ Opens the shared App Location Selector
  Future<void> _openLocationSelector() async {
    final LocationResult? result = await LocationSelectorSheet.show(context);
    if (result != null) {
      setState(() {
        _selectedLocation = result;
      });
    }
  }

  // ✅ Opens the Date Range Picker
  Future<void> _selectDateRange(BuildContext context) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: kPrimaryBlue,
                  onPrimary: Colors.white,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _checkInDate = picked.start;
        _checkOutDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF18181B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final surfaceColor = isDark ? const Color(0xFF27272A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF3F3F46) : const Color(0xFFE2E8F0);

    return Container(
      height: MediaQuery.of(context).size.height * 0.94,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          _buildHeader(context, textColor, borderColor),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  
                  // =====================================================
                  // PRIMARY BOOKING SEARCH CARD
                  // =====================================================
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kPrimaryOrange.withOpacity(0.5), width: 1.5),
                      boxShadow: [
                        if (!isDark) BoxShadow(color: kPrimaryOrange.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. LOCATION NATIVE SELECTOR
                        GestureDetector(
                          onTap: _openLocationSelector,
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_rounded, color: kPrimaryOrange, size: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Destination", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500])),
                                    Text(
                                      _selectedLocation?.district ?? _selectedLocation?.city ?? _selectedLocation?.country ?? "Anywhere",
                                      style: GoogleFonts.poppins(
                                        color: _selectedLocation == null ? Colors.grey[400] : textColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(color: borderColor),
                        ),
                        
                        // 2. DATES SELECTOR
                        GestureDetector(
                          onTap: () => _selectDateRange(context),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_month_rounded, color: kPrimaryOrange, size: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Dates", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500])),
                                    Text(
                                      _checkInDate == null
                                          ? "Select Check-in & Check-out"
                                          : "${DateFormat('MMM d').format(_checkInDate!)}  -  ${DateFormat('MMM d').format(_checkOutDate!)}",
                                      style: GoogleFonts.poppins(
                                        color: _checkInDate == null ? Colors.grey[400] : textColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(color: borderColor),
                        ),

                        // 3. GUESTS & ROOMS COUNTERS
                        Row(
                          children: [
                            const Icon(Icons.people_alt_rounded, color: kPrimaryOrange, size: 28),
                            const SizedBox(width: 12),
                            Expanded(child: _buildCounter("Guests", _guests, (val) => setState(() => _guests = val), isDark, textColor)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildCounter("Rooms", _rooms, (val) => setState(() => _rooms = val), isDark, textColor)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // =====================================================
                  // ADVANCED FILTERS
                  // =====================================================

                  // 4. VERIFIED PREMIUM
                  Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      title: Text("Premium Partners Only", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
                      subtitle: Text("Show only verified hotels and resorts", style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500])),
                      secondary: const Icon(Icons.workspace_premium_rounded, color: kPrimaryBlue),
                      value: _onlyPremium,
                      activeColor: kPrimaryBlue,
                      onChanged: (val) => setState(() => _onlyPremium = val),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 5. SORT BY
                  _buildSectionTitle("Sort By", textColor),
                  const SizedBox(height: 10),
                  _buildSortSelector(isDark, surfaceColor, borderColor, textColor),
                  const SizedBox(height: 24),

                  // 6. PRICE RANGE
                  _buildSectionTitle("Price per Night (\$)", textColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildTextInput(_minPriceCtrl, "Min (\$)", null, isDark, textColor, borderColor, surfaceColor, isNumber: true)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text("–", style: TextStyle(fontSize: 18, color: Colors.grey[500])),
                      ),
                      Expanded(child: _buildTextInput(_maxPriceCtrl, "Max (\$)", null, isDark, textColor, borderColor, surfaceColor, isNumber: true)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RangeSlider(
                    values: _priceRange,
                    min: 0,
                    max: 2000,
                    divisions: 100,
                    activeColor: kPrimaryBlue,
                    inactiveColor: isDark ? Colors.grey[800] : Colors.grey[200],
                    labels: RangeLabels("\$${_priceRange.start.round()}", "\$${_priceRange.end.round()}"),
                    onChanged: (RangeValues values) {
                      setState(() {
                        _priceRange = values;
                        _minPriceCtrl.text = values.start > 0 ? values.start.toInt().toString() : '';
                        _maxPriceCtrl.text = values.end < 2000 ? values.end.toInt().toString() : '';
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // 7. GUEST RATINGS
                  _buildSectionTitle("Minimum Guest Rating", textColor),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _ratingOptions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final rating = _ratingOptions[i];
                        final isSelected = _minRating == rating;
                        return ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (rating > 0) const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                              if (rating > 0) const SizedBox(width: 4),
                              Text(rating == 0.0 ? "Any" : "$rating+"),
                            ],
                          ),
                          selected: isSelected,
                          onSelected: (val) => setState(() => _minRating = rating),
                          selectedColor: kPrimaryBlue.withOpacity(0.12),
                          backgroundColor: surfaceColor,
                          labelStyle: GoogleFonts.poppins(
                            color: isSelected ? kPrimaryBlue : (isDark ? Colors.grey[400] : Colors.grey[700]),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 13,
                          ),
                          side: BorderSide(color: isSelected ? kPrimaryBlue : borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 8. HOTEL TYPES
                  _buildSectionTitle("Hotel Type", textColor),
                  const SizedBox(height: 12),
                  _buildMultiSelectWrap(_hotelTypes, _selectedHotelTypes, isDark, surfaceColor, borderColor),
                  const SizedBox(height: 24),

                  // 9. ROOM TYPES
                  _buildSectionTitle("Room Type", textColor),
                  const SizedBox(height: 12),
                  _buildMultiSelectWrap(_roomTypes, _selectedRoomTypes, isDark, surfaceColor, borderColor),
                  const SizedBox(height: 24),

                  // 10. AMENITIES
                  _buildSectionTitle("Top Amenities", textColor),
                  const SizedBox(height: 12),
                  _buildMultiSelectWrap(_amenities, _selectedAmenities, isDark, surfaceColor, borderColor),
                  const SizedBox(height: 24),

                  // 11. ACCESSIBILITY
                  _buildSectionTitle("Accessibility Features", textColor),
                  const SizedBox(height: 12),
                  _buildMultiSelectWrap(_accessibility, _selectedAccessibility, isDark, surfaceColor, borderColor),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
          _buildFooter(context, bgColor, borderColor),
        ],
      ),
    );
  }

  // --- HELPER METHODS ---
  Widget _buildSectionTitle(String title, Color textColor) {
    return Text(title, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: textColor));
  }

  // ✅ Clean counter without border for the Booking.com layout
  Widget _buildCounter(String title, int value, Function(int) onChanged, bool isDark, Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500])),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => value > 1 ? onChanged(value - 1) : null,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: value > 1 ? (isDark ? Colors.grey[800] : Colors.grey[200]) : Colors.transparent,
                  shape: BoxShape.circle
                ),
                child: Icon(Icons.remove, size: 18, color: value > 1 ? textColor : Colors.grey[400]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text("$value", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
            ),
            GestureDetector(
              onTap: () => onChanged(value + 1),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: isDark ? Colors.grey[800] : Colors.grey[200], shape: BoxShape.circle),
                child: Icon(Icons.add, size: 18, color: textColor),
              ),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildMultiSelectWrap(List<String> items, Set<String> selectedSet, bool isDark, Color surfaceColor, Color borderColor) {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: items.map((item) {
        final isSelected = selectedSet.contains(item);
        return FilterChip(
          label: Text(item),
          selected: isSelected,
          onSelected: (bool selected) {
            setState(() {
              selected ? selectedSet.add(item) : selectedSet.remove(item);
            });
          },
          selectedColor: kPrimaryBlue.withOpacity(0.12),
          checkmarkColor: kPrimaryBlue,
          labelStyle: GoogleFonts.poppins(
            color: isSelected ? kPrimaryBlue : (isDark ? Colors.grey[400] : Colors.grey[700]),
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
          backgroundColor: surfaceColor,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isSelected ? kPrimaryBlue : borderColor),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSortSelector(bool isDark, Color surfaceColor, Color borderColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: borderColor)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedSortBy,
          isExpanded: true,
          dropdownColor: isDark ? const Color(0xFF27272A) : Colors.white,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey[500]),
          items: _sortOptions.entries.map((e) {
            return DropdownMenuItem<String>(
              value: e.key,
              child: Text(e.value, style: GoogleFonts.poppins(fontSize: 14, color: textColor, fontWeight: FontWeight.w500)),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) setState(() => _selectedSortBy = val);
          },
        ),
      ),
    );
  }

  Widget _buildTextInput(TextEditingController ctrl, String hint, IconData? icon, bool isDark, Color textColor, Color borderColor, Color fillColor, {bool isNumber = false}) {
    return Container(
      height: 48,
      decoration: BoxDecoration(color: fillColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: borderColor)),
      child: TextField(
        controller: ctrl,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14, color: textColor),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.grey[500] : Colors.grey[400]),
          prefixIcon: icon != null ? Icon(icon, size: 20, color: Colors.grey[500]) : null,
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: icon != null ? 14 : 12),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color textColor, Color borderColor) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.5)))),
      child: Column(
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[400]!.withOpacity(0.5), borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Hotel Filters", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
              IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, Color bgColor, Color borderColor) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding > 0 ? bottomPadding + 12 : 24),
      decoration: BoxDecoration(color: bgColor, border: Border(top: BorderSide(color: borderColor.withOpacity(0.5)))),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: TextButton(
              onPressed: () {
                setState(() {
                  _priceRange = const RangeValues(0, 2000);
                  _minPriceCtrl.clear();
                  _maxPriceCtrl.clear();
                  _selectedLocation = null; // ✅ Clears the Location Model
                  _minRating = 0.0;
                  _selectedSortBy = 'recommended';
                  _onlyPremium = false;
                  _checkInDate = null;
                  _checkOutDate = null;
                  _guests = 1;
                  _rooms = 1;
                  _selectedAmenities.clear();
                  _selectedHotelTypes.clear();
                  _selectedRoomTypes.clear();
                  _selectedAccessibility.clear();
                });
              },
              child: Text(context.tr('reset') ?? 'Clear', style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryBlue,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: () {
                double? minP = double.tryParse(_minPriceCtrl.text);
                double? maxP = double.tryParse(_maxPriceCtrl.text);

                final filters = HotelFilter(
                  priceRange: RangeValues(minP ?? _priceRange.start, maxP ?? _priceRange.end),
                  minRating: _minRating,
                  sortBy: _selectedSortBy,
                  location: _selectedLocation, // ✅ Passes full LocationResult to API
                  onlyPremium: _onlyPremium,
                  checkInDate: _checkInDate,
                  checkOutDate: _checkOutDate,
                  guests: _guests,
                  roomsCount: _rooms,
                  hotelTypes: _selectedHotelTypes,
                  roomTypes: _selectedRoomTypes,
                  amenities: _selectedAmenities,
                  accessibility: _selectedAccessibility,
                );
                Navigator.pop(context, filters);
              },
              child: Text("Show Hotels", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}
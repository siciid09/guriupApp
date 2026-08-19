// lib/src/features/widgets/filter_sheet.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:provider/provider.dart';

// --- IMPORTS ---
import 'package:guriup/src/features/propert/models/filter_model.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';

class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key});

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  // --- THEME COLORS ---
  static const Color kPrimaryBlue = Color(0xFF2563EB); // Royal Brand Blue

  // --- LOCAL STATE ---
  String _selectedSaleType = 'Rent';
  String _selectedPropertyType = 'All';
  String _selectedSortBy = 'newest';
  String? _selectedFurnishing;
  bool _onlyPremium = false;

  RangeValues _priceRange = const RangeValues(0, 1000000);
  RangeValues _sizeRange = const RangeValues(0, 5000);

  int? _selectedBeds;
  int? _selectedBaths;
  int? _selectedParking;

  // Selected Amenities Set
  final Set<String> _selectedAmenities = {};

  // --- DATA LISTS ---
  final List<String> _propertyTypes = [
    'All',
    'House',
    'Apartment',
    'Villa',
    'Commercial',
    'Land',
    'Office',
    'Hall'
  ];

  final Map<String, String> _sortOptions = {
    'newest': 'Newest First',
    'price_asc': 'Price: Low to High',
    'price_desc': 'Price: High to Low',
    'size_desc': 'Size: Largest First',
  };

  final List<String> _furnishingOptions = [
    'Any',
    'Furnished',
    'Semi-Furnished',
    'Unfurnished'
  ];

  // Dynamic Amenities by Property Type
  final Map<String, List<String>> _amenitiesByType = {
    'All': [
      'Parking',
      'Security',
      'Internet',
      'Water Available',
      'Electricity',
      'Generator',
      'CCTV'
    ],
    'House': [
      'Furnished',
      'Garden',
      'Balcony',
      'Pool',
      'Parking',
      'Gate',
      'Porch',
      'AC',
      'Water Tank'
    ],
    'Villa': [
      'Furnished',
      'Garden',
      'Balcony',
      'Pool',
      'Parking',
      'Gate',
      'Gym',
      'Ocean View',
      'AC',
      'Servant Quarter'
    ],
    'Apartment': [
      'Furnished',
      'Elevator',
      'Balcony',
      'Gym',
      'Pool',
      'Parking',
      'Security',
      'AC',
      'Backup Power'
    ],
    'Commercial': [
      'Meeting Room',
      'Elevator',
      'Parking',
      'Security',
      'Internet',
      'Shopfront',
      'Storage',
      'Loading Bay'
    ],
    'Office': [
      'Meeting Room',
      'Elevator',
      'Parking',
      'Security',
      'Internet',
      'AC',
      'Kitchenette',
      'Reception'
    ],
    'Land': ['Fenced', 'Water Available', 'Road Access', 'Electricity', 'Title Deed'],
    'Hall': ['Stage', 'Sound System', 'AC', 'Parking', 'Restrooms', 'Security', 'Lighting']
  };

  // Controllers
  final TextEditingController _minPriceCtrl = TextEditingController();
  final TextEditingController _maxPriceCtrl = TextEditingController();
  final TextEditingController _minSizeCtrl = TextEditingController();
  final TextEditingController _maxSizeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<FilterProvider>(context, listen: false);
    _initializeFilters(provider.tempFilters);
  }

  @override
  void dispose() {
    _minPriceCtrl.dispose();
    _maxPriceCtrl.dispose();
    _minSizeCtrl.dispose();
    _maxSizeCtrl.dispose();
    super.dispose();
  }

  void _initializeFilters(FilterModel filters) {
    _selectedSaleType = (filters.saleType == 'sale' || filters.saleType == 'buy') ? 'Sale' : 'Rent';
    _selectedBeds = filters.minBedrooms;
    _selectedBaths = filters.minBathrooms;
    _selectedParking = filters.minParkingSpaces;
    _onlyPremium = filters.onlyPremium ?? false;
    _selectedSortBy = filters.sortBy;
    _selectedFurnishing = filters.furnishingStatus ?? 'Any';

    // Property Type
    if (filters.propertyTypes.isNotEmpty) {
      _selectedPropertyType = filters.propertyTypes.first;
    }

    // Price Bounds
    final double maxPossiblePrice = _selectedSaleType == 'Rent' ? 10000 : 1000000;
    double minP = filters.minPrice ?? 0;
    double maxP = filters.maxPrice ?? maxPossiblePrice;
    _priceRange = RangeValues(minP.clamp(0, maxPossiblePrice), maxP.clamp(0, maxPossiblePrice));
    _minPriceCtrl.text = minP > 0 ? minP.toStringAsFixed(0) : '';
    _maxPriceCtrl.text = (maxP > 0 && maxP < maxPossiblePrice) ? maxP.toStringAsFixed(0) : '';

    // Size Bounds
    double minS = filters.minSize ?? 0;
    double maxS = filters.maxSize ?? 5000;
    _sizeRange = RangeValues(minS.clamp(0, 5000), maxS.clamp(0, 5000));
    _minSizeCtrl.text = minS > 0 ? minS.toStringAsFixed(0) : '';
    _maxSizeCtrl.text = (maxS > 0 && maxS < 5000) ? maxS.toStringAsFixed(0) : '';

    // Amenities
    _selectedAmenities.clear();
    _selectedAmenities.addAll(filters.amenities);

    // Backwards Compatibility Mapping
    if (filters.isFurnished == true) _selectedAmenities.add('Furnished');
    if (filters.hasGate == true) _selectedAmenities.add('Gate');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF18181B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final surfaceColor = isDark ? const Color(0xFF27272A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF3F3F46) : const Color(0xFFE2E8F0);

    final isRent = _selectedSaleType == 'Rent';

    // Calculate Dynamic Amenities List
    List<String> currentAmenities = _amenitiesByType[_selectedPropertyType] ?? _amenitiesByType['All']!;
    if (_selectedPropertyType != 'All') {
      currentAmenities = {...currentAmenities, ..._amenitiesByType['All']!}.toList();
    }

    final bool hideBedsBaths = ['Land', 'Commercial', 'Office', 'Hall'].contains(_selectedPropertyType);

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // 1. SHEET HEADER
          _buildHeader(context, isDark, textColor, borderColor),

          // 2. SCROLLABLE FILTER CONTENT
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Type Toggle (Rent / Sale)
                  _buildTypeToggle(isDark),
                  const SizedBox(height: 24),

                  // Sort By Selector
                  _buildSectionTitle("Sort By", textColor),
                  const SizedBox(height: 10),
                  _buildSortSelector(isDark, surfaceColor, borderColor, textColor),
                  const SizedBox(height: 24),

                  // Property Type (Horizontal Scroll)
                  _buildSectionTitle("Property Type", textColor),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _propertyTypes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final type = _propertyTypes[i];
                        final isSelected = _selectedPropertyType == type;
                        return ChoiceChip(
                          label: Text(type),
                          selected: isSelected,
                          onSelected: (val) {
                            setState(() {
                              _selectedPropertyType = type;
                            });
                          },
                          selectedColor: kPrimaryBlue.withOpacity(0.12),
                          backgroundColor: surfaceColor,
                          labelStyle: GoogleFonts.poppins(
                            color: isSelected ? kPrimaryBlue : (isDark ? Colors.grey[400] : Colors.grey[700]),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 13,
                          ),
                          side: BorderSide(
                            color: isSelected ? kPrimaryBlue : borderColor,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Verified Partners Only
                  Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      title: Text(
                        "Verified Listings Only",
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: textColor,
                        ),
                      ),
                      subtitle: Text(
                        "Show properties from verified agencies & partners",
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500]),
                      ),
                      secondary: const Icon(Icons.verified_rounded, color: kPrimaryBlue),
                      value: _onlyPremium,
                      activeColor: kPrimaryBlue,
                      onChanged: (val) => setState(() => _onlyPremium = val),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Price Range (Inputs + Dual Slider)
                  _buildSectionTitle("Price Range (${isRent ? '/month' : 'Total'})", textColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildManualInput(
                          _minPriceCtrl,
                          "Min (\$)",
                          isDark,
                          textColor,
                          borderColor,
                          surfaceColor,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text("–", style: TextStyle(fontSize: 18, color: Colors.grey[500])),
                      ),
                      Expanded(
                        child: _buildManualInput(
                          _maxPriceCtrl,
                          "Max (\$)",
                          isDark,
                          textColor,
                          borderColor,
                          surfaceColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RangeSlider(
                    values: _priceRange,
                    min: 0,
                    max: isRent ? 10000 : 1000000,
                    divisions: 100,
                    activeColor: kPrimaryBlue,
                    inactiveColor: isDark ? Colors.grey[800] : Colors.grey[200],
                    labels: RangeLabels(
                      _formatCurrency(_priceRange.start),
                      _formatCurrency(_priceRange.end),
                    ),
                    onChanged: (RangeValues values) {
                      setState(() {
                        _priceRange = values;
                        _minPriceCtrl.text = values.start > 0 ? values.start.toInt().toString() : '';
                        _maxPriceCtrl.text = values.end.toInt().toString();
                      });
                    },
                  ),
                  const SizedBox(height: 20),

                  // Bedrooms & Bathrooms (Conditional)
                  if (!hideBedsBaths) ...[
                    _buildSectionTitle("Bedrooms", textColor),
                    const SizedBox(height: 10),
                    _buildNumberSelector(
                      selected: _selectedBeds,
                      isDark: isDark,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      onSelect: (val) => setState(() => _selectedBeds = val),
                    ),
                    const SizedBox(height: 20),

                    _buildSectionTitle("Bathrooms", textColor),
                    const SizedBox(height: 10),
                    _buildNumberSelector(
                      selected: _selectedBaths,
                      isDark: isDark,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      onSelect: (val) => setState(() => _selectedBaths = val),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Area Size Range
                  _buildSectionTitle("Area Size (m²)", textColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildManualInput(
                          _minSizeCtrl,
                          "Min m²",
                          isDark,
                          textColor,
                          borderColor,
                          surfaceColor,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text("–", style: TextStyle(fontSize: 18, color: Colors.grey[500])),
                      ),
                      Expanded(
                        child: _buildManualInput(
                          _maxSizeCtrl,
                          "Max m²",
                          isDark,
                          textColor,
                          borderColor,
                          surfaceColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RangeSlider(
                    values: _sizeRange,
                    min: 0,
                    max: 5000,
                    divisions: 100,
                    activeColor: kPrimaryBlue,
                    inactiveColor: isDark ? Colors.grey[800] : Colors.grey[200],
                    labels: RangeLabels(
                      "${_sizeRange.start.round()} m²",
                      "${_sizeRange.end.round()} m²",
                    ),
                    onChanged: (RangeValues values) {
                      setState(() {
                        _sizeRange = values;
                        _minSizeCtrl.text = values.start > 0 ? values.start.toInt().toString() : '';
                        _maxSizeCtrl.text = values.end.toInt().toString();
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // Furnishing Status
                  if (!hideBedsBaths) ...[
                    _buildSectionTitle("Furnishing Status", textColor),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _furnishingOptions.map((opt) {
                        final isSel = _selectedFurnishing == opt;
                        return ChoiceChip(
                          label: Text(opt),
                          selected: isSel,
                          onSelected: (val) => setState(() => _selectedFurnishing = opt),
                          selectedColor: kPrimaryBlue.withOpacity(0.12),
                          backgroundColor: surfaceColor,
                          labelStyle: GoogleFonts.poppins(
                            color: isSel ? kPrimaryBlue : (isDark ? Colors.grey[400] : Colors.grey[700]),
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                            fontSize: 13,
                          ),
                          side: BorderSide(color: isSel ? kPrimaryBlue : borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Parking Spaces
                  _buildSectionTitle("Parking Spaces", textColor),
                  const SizedBox(height: 10),
                  _buildNumberSelector(
                    selected: _selectedParking,
                    isDark: isDark,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    onSelect: (val) => setState(() => _selectedParking = val),
                  ),
                  const SizedBox(height: 24),

                  // Dynamic Amenities (Multi-Select)
                  _buildSectionTitle("Amenities & Features", textColor),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 10,
                    children: currentAmenities.map((amenity) {
                      final isSelected = _selectedAmenities.contains(amenity);
                      return FilterChip(
                        label: Text(amenity),
                        selected: isSelected,
                        onSelected: (bool selected) {
                          setState(() {
                            if (selected) {
                              _selectedAmenities.add(amenity);
                            } else {
                              _selectedAmenities.remove(amenity);
                            }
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
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),

          // 3. STICKY FOOTER ACTIONS
          _buildFooter(context, bgColor, borderColor),
        ],
      ),
    );
  }

  // --- COMPONENT BUILDERS ---

  Widget _buildHeader(BuildContext context, bool isDark, Color textColor, Color borderColor) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.5))),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[400]!.withOpacity(0.5),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Filter Properties",
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textColor,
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
        ],
      ),
    );
  }

  Widget _buildTypeToggle(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF27272A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _buildToggleBtn("Rent", isDark),
          _buildToggleBtn("Sale", isDark),
        ],
      ),
    );
  }

  Widget _buildToggleBtn(String label, bool isDark) {
    final isSelected = _selectedSaleType == label;
    final activeBg = isDark ? const Color(0xFF3F3F46) : Colors.white;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedSaleType = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ]
                : [],
          ),
          child: Center(
            child: Text(
              label == 'Sale' ? "Buy" : label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: isSelected ? kPrimaryBlue : (isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSortSelector(bool isDark, Color surfaceColor, Color borderColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedSortBy,
          isExpanded: true,
          dropdownColor: isDark ? const Color(0xFF27272A) : Colors.white,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey[500]),
          items: _sortOptions.entries.map((e) {
            return DropdownMenuItem<String>(
              value: e.key,
              child: Text(
                e.value,
                style: GoogleFonts.poppins(fontSize: 14, color: textColor, fontWeight: FontWeight.w500),
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) setState(() => _selectedSortBy = val);
          },
        ),
      ),
    );
  }

  Widget _buildManualInput(
    TextEditingController ctrl,
    String hint,
    bool isDark,
    Color textColor,
    Color borderColor,
    Color fillColor,
  ) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14, color: textColor),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.grey[500] : Colors.grey[400]),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildNumberSelector({
    required int? selected,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Function(int?) onSelect,
  }) {
    final options = [null, 1, 2, 3, 4, 5, 6];

    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final val = options[index];
          final isSelected = selected == val;
          final label = val == null ? "Any" : "$val+";

          return GestureDetector(
            onTap: () => onSelect(val),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? kPrimaryBlue : surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isSelected ? kPrimaryBlue : borderColor),
              ),
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  color: isSelected ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[700]),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooter(BuildContext context, Color bgColor, Color borderColor) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding > 0 ? bottomPadding + 12 : 24),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(top: BorderSide(color: borderColor.withOpacity(0.5))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: TextButton(
              onPressed: () {
                setState(() {
                  _selectedSaleType = 'Rent';
                  _selectedPropertyType = 'All';
                  _selectedSortBy = 'newest';
                  _selectedFurnishing = 'Any';
                  _selectedBeds = null;
                  _selectedBaths = null;
                  _selectedParking = null;
                  _onlyPremium = false;
                  _priceRange = const RangeValues(0, 1000000);
                  _sizeRange = const RangeValues(0, 5000);
                  _minPriceCtrl.clear();
                  _maxPriceCtrl.clear();
                  _minSizeCtrl.clear();
                  _maxSizeCtrl.clear();
                  _selectedAmenities.clear();
                });
                Provider.of<FilterProvider>(context, listen: false).clearTempFilters();
              },
              child: Text(
                context.tr('reset') ?? 'Reset',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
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
              onPressed: _applyFilters,
              child: Text(
                context.tr('show_results') ?? 'Apply Filters',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color textColor) {
    return Text(
      title,
      style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: textColor),
    );
  }

  String _formatCurrency(double val) {
    if (val >= 1000000) return "\$${(val / 1000000).toStringAsFixed(1)}M";
    if (val >= 1000) return "\$${(val / 1000).toStringAsFixed(0)}k";
    return "\$${val.toStringAsFixed(0)}";
  }

  void _applyFilters() {
    final provider = Provider.of<FilterProvider>(context, listen: false);

    double? minP = double.tryParse(_minPriceCtrl.text.replaceAll(',', ''));
    double? maxP = double.tryParse(_maxPriceCtrl.text.replaceAll(',', ''));
    double? minS = double.tryParse(_minSizeCtrl.text.replaceAll(',', ''));
    double? maxS = double.tryParse(_maxSizeCtrl.text.replaceAll(',', ''));

    List<String> types = [];
    if (_selectedPropertyType != 'All') types.add(_selectedPropertyType);

    FilterModel newFilters = FilterModel(
      saleType: _selectedSaleType.toLowerCase(),
      propertyTypes: types,
      minPrice: minP,
      maxPrice: maxP,
      minSize: minS,
      maxSize: maxS,
      minBedrooms: _selectedBeds,
      minBathrooms: _selectedBaths,
      minParkingSpaces: _selectedParking,
      furnishingStatus: _selectedFurnishing == 'Any' ? null : _selectedFurnishing,
      onlyPremium: _onlyPremium,
      amenities: _selectedAmenities.toList(),
      sortBy: _selectedSortBy,
      keywords: provider.tempFilters.keywords ?? provider.searchKeyword,
      isFurnished: _selectedAmenities.contains('Furnished'),
      hasGate: _selectedAmenities.contains('Gate') || _selectedAmenities.contains('Security'),
    );

    provider.updateTempFilters(newFilters);
    provider.applyFilters();
    provider.changeTab(0); // ✅ FIX: Forces the tab to stay on Home
    Navigator.pop(context, true);
  }
}
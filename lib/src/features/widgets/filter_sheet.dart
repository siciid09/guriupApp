// lib/src/features/widgets/filter_sheet.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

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
  static const Color kPrimaryBlue = Color(0xFF2563EB); // Modern Royal Blue
  // NOTE: kDarkText is now handled dynamically in build()

  // --- LOCAL STATE ---
  String _selectedSaleType = 'Rent';
  String _selectedPropertyType = 'All';
  bool _onlyPremium = false; // ✅ NEW: PlanTier state
  RangeValues _priceRange = const RangeValues(0, 1000000);
  RangeValues _sizeRange = const RangeValues(0, 5000);

  int? _selectedBeds;
  int? _selectedBaths;

  // Dynamic Features Map
  final Map<String, bool> _selectedFeatures = {};

  // --- DATA LISTS ---
  final List<String> _propertyTypes = [
    'All',
    'House',
    'Apartment',
    'Villa',
    'Commercial',
    'Land',
    'Hall',
    'Office'
  ];

  // Amenities Mapping (Dynamic Logic)
  final Map<String, List<String>> _amenitiesByType = {
    'All': [
      'Parking',
      'Security',
      'Internet',
      'Water Available',
      'Electricity'
    ],
    'House': [
      'Furnished',
      'Garden',
      'Balcony',
      'Pool',
      'Parking',
      'Gate',
      'Porch',
      'AC'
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
      'AC'
    ],
    'Apartment': [
      'Furnished',
      'Elevator',
      'Balcony',
      'Gym',
      'Pool',
      'Parking',
      'Security',
      'AC'
    ],
    'Commercial': [
      'Meeting Room',
      'Elevator',
      'Parking',
      'Security',
      'Internet',
      'Shopfront',
      'Storage'
    ],
    'Office': [
      'Meeting Room',
      'Elevator',
      'Parking',
      'Security',
      'Internet',
      'AC',
      'Kitchenette'
    ],
    'Land': ['Fenced', 'Water Available', 'Road Access', 'Electricity'],
    'Hall': ['Stage', 'Sound System', 'AC', 'Parking', 'Restrooms', 'Security']
  };

  // Manual Inputs
  final TextEditingController _minPriceCtrl = TextEditingController();
  final TextEditingController _maxPriceCtrl = TextEditingController();
  final TextEditingController _minSizeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<FilterProvider>(context, listen: false);
    _initializeFilters(provider.tempFilters);
  }

  void _initializeFilters(FilterModel filters) {
    _selectedSaleType =
        (filters.saleType == 'sale' || filters.saleType == 'buy')
            ? 'Sale'
            : 'Rent';
    _selectedBeds = filters.minBedrooms;
    _selectedBaths = filters.minBathrooms;

    // Set Property Type if filtering by one, else All
    if (filters.propertyTypes.isNotEmpty) {
      _selectedPropertyType = filters.propertyTypes.first;
    }

    // Price
    double minP = filters.minPrice ?? 0;
    double maxP =
        filters.maxPrice ?? (_selectedSaleType == 'Rent' ? 5000 : 1000000);
    _priceRange = RangeValues(minP, maxP);
    _minPriceCtrl.text = minP > 0 ? minP.toStringAsFixed(0) : '';
    _maxPriceCtrl.text = maxP > 0 ? maxP.toStringAsFixed(0) : '';

    // Size
    double minS = filters.minSize ?? 0;
    _sizeRange = RangeValues(minS, 5000);
    _minSizeCtrl.text = minS > 0 ? minS.toStringAsFixed(0) : '';

    // Initialize Features Selection
    if (filters.isFurnished == true) _selectedFeatures['Furnished'] = true;
    if (filters.hasGate == true) _selectedFeatures['Gate'] = true;
  }

  @override
  Widget build(BuildContext context) {
    // --- DARK MODE LOGIC ---
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final surfaceColor = isDark ? const Color(0xFF2C2C2C) : Colors.grey[50];
    final borderColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;

    final isRent = _selectedSaleType == 'Rent';

    // Calculate which amenities list to show
    List<String> currentAmenities =
        _amenitiesByType[_selectedPropertyType] ?? _amenitiesByType['All']!;

    if (_selectedPropertyType != 'All') {
      currentAmenities =
          {...currentAmenities, ..._amenitiesByType['All']!}.toList();
    }

    // Check if Land or Hall to hide Beds/Baths
    final bool hideBedsBaths = ['Land', 'Commercial', 'Office', 'Hall']
        .contains(_selectedPropertyType);

    return Container(
      height:
          MediaQuery.of(context).size.height * 0.90, // Taller for more content
      // 👇 ADD THIS PADDING TO FIX KEYBOARD OVERLAP
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: Column(
        children: [
          // --- HEADER ---
          _buildHeader(context, isDark, textColor, borderColor),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 20),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. TYPE TOGGLE (Rent/Sale)
                  _buildTypeToggle(isDark),
                  const SizedBox(height: 25),

                  // 2. PROPERTY TYPE (Horizontal Scroll)
                  _buildSectionTitle("Property Type", textColor),
                  const SizedBox(height: 12),

                  // ✅ NEW: Verified Filter
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text("Verified Partners Only",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: textColor)),
                    secondary: const Icon(Icons.verified, color: kPrimaryBlue),
                    value: _onlyPremium,
                    activeColor: kPrimaryBlue,
                    onChanged: (val) => setState(() => _onlyPremium = val),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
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
                              // Clear irrelevant features when switching types
                              _selectedFeatures.clear();
                            });
                          },
                          selectedColor: kPrimaryBlue.withOpacity(0.1),
                          backgroundColor:
                              isDark ? const Color(0xFF2C2C2C) : Colors.white,
                          labelStyle: GoogleFonts.poppins(
                              color: isSelected
                                  ? kPrimaryBlue
                                  : (isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[600]),
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 13),
                          side: BorderSide(
                              color: isSelected
                                  ? kPrimaryBlue
                                  : (isDark
                                      ? Colors.grey[700]!
                                      : Colors.grey[300]!)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 30),

                  // 3. PRICE RANGE
                  _buildSectionTitle(
                      "Price Range (${isRent ? '/mo' : 'Total'})", textColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildManualInput(_minPriceCtrl, "Min", isDark,
                              textColor, borderColor, surfaceColor!)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text("-",
                            style: TextStyle(
                                fontSize: 20, color: Colors.grey[500])),
                      ),
                      Expanded(
                          child: _buildManualInput(_maxPriceCtrl, "Max", isDark,
                              textColor, borderColor, surfaceColor)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  RangeSlider(
                    values: _priceRange,
                    min: 0,
                    max: isRent ? 10000 : 10000000,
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
                        _minPriceCtrl.text = values.start.toInt().toString();
                        _maxPriceCtrl.text = values.end.toInt().toString();
                      });
                    },
                  ),

                  // 4. BEDS & BATHS (Conditional)
                  if (!hideBedsBaths) ...[
                    const SizedBox(height: 25),
                    _buildSectionTitle("Bedrooms", textColor),
                    const SizedBox(height: 12),
                    _buildNumberSelector(
                        selected: _selectedBeds,
                        isDark: isDark,
                        onSelect: (val) => setState(() => _selectedBeds = val)),
                    const SizedBox(height: 20),
                    _buildSectionTitle("Bathrooms", textColor),
                    const SizedBox(height: 12),
                    _buildNumberSelector(
                        selected: _selectedBaths,
                        isDark: isDark,
                        onSelect: (val) =>
                            setState(() => _selectedBaths = val)),
                  ],

                  const SizedBox(height: 30),

                  // 5. SIZE
                  _buildSectionTitle("Area Size (m²)", textColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _buildManualInput(
                              _minSizeCtrl,
                              "Min Size",
                              isDark,
                              textColor,
                              borderColor, // Uses surfaceColor, but if it's null, uses Colors.white instead
                              surfaceColor ?? Colors.white)),
                      const SizedBox(width: 15),
                      Expanded(
                        flex: 2,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: kPrimaryBlue,
                            inactiveTrackColor:
                                isDark ? Colors.grey[800] : Colors.grey[200],
                            thumbColor: Colors.white,
                            overlayColor: kPrimaryBlue.withOpacity(0.1),
                            valueIndicatorColor: kPrimaryBlue,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 10, elevation: 4),
                          ),
                          child: Slider(
                            value: _sizeRange.start,
                            min: 0,
                            max: 5000,
                            label: "${_sizeRange.start.round()} m²",
                            onChanged: (val) => setState(() {
                              _sizeRange = RangeValues(val, 5000);
                              _minSizeCtrl.text = val.toInt().toString();
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  // 6. DYNAMIC FEATURES
                  _buildSectionTitle(
                      "Amenities for $_selectedPropertyType", textColor),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 8,
                    runSpacing: 10,
                    children: currentAmenities.map((key) {
                      final isSelected = _selectedFeatures[key] == true;
                      return FilterChip(
                        label: Text(key),
                        selected: isSelected,
                        onSelected: (bool selected) {
                          setState(() => _selectedFeatures[key] = selected);
                        },
                        selectedColor: kPrimaryBlue.withOpacity(0.1),
                        checkmarkColor: kPrimaryBlue,
                        labelStyle: GoogleFonts.poppins(
                            color: isSelected
                                ? kPrimaryBlue
                                : (isDark
                                    ? Colors.grey[400]
                                    : Colors.grey[700]),
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal),
                        backgroundColor:
                            isDark ? const Color(0xFF2C2C2C) : Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                                color: isSelected
                                    ? kPrimaryBlue
                                    : (isDark
                                        ? Colors.grey[700]!
                                        : Colors.grey[300]!))),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),

          // --- FOOTER BUTTONS ---
          _buildFooter(context, bgColor, borderColor),
        ],
      ),
    );
  }

  // --- WIDGET COMPONENTS ---

  Widget _buildHeader(
      BuildContext context, bool isDark, Color textColor, Color borderColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("Filters",
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.grey[800] : Colors.grey[100]),
              child: const Icon(Icons.close, size: 20, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeToggle(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2C) : Colors.grey[100],
        borderRadius: BorderRadius.circular(14),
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
    // For Dark mode selected: lighter grey or just standard white card
    final activeBg = isDark ? const Color(0xFF424242) : Colors.white;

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
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ]
                : [],
          ),
          child: Center(
            child: Text(
              label == 'Sale' ? "Buy" : label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? kPrimaryBlue
                    : (isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildManualInput(TextEditingController ctrl, String hint, bool isDark,
      Color textColor, Color borderColor, Color fillColor) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor)),
      child: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, fontSize: 14, color: textColor),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(
              fontSize: 13,
              color: isDark ? Colors.grey[500] : Colors.grey[400]),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: InputBorder.none,
          suffixText: ctrl.text.length > 4 ? "" : null, // Hide if too long
        ),
        onChanged: (val) {
          // Logic to update slider visually could go here
        },
      ),
    );
  }

  Widget _buildNumberSelector(
      {required int? selected,
      required bool isDark,
      required Function(int?) onSelect}) {
    final options = [null, 1, 2, 3, 4, 5, 6];

    final inactiveBg = isDark ? const Color(0xFF2C2C2C) : Colors.white;
    final inactiveBorder = isDark ? Colors.grey[700]! : Colors.grey[300]!;
    final inactiveText = isDark ? Colors.grey[400]! : Colors.grey[700]!;

    return SizedBox(
      height: 40,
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
              width: 55,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? kPrimaryBlue : inactiveBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isSelected ? kPrimaryBlue : inactiveBorder),
              ),
              child: Text(
                label,
                style: GoogleFonts.poppins(
                    color: isSelected ? Colors.white : inactiveText,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 13),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooter(BuildContext context, Color bgColor, Color borderColor) {
    final bottomPadding =
        MediaQuery.of(context).padding.bottom; // ✅ Safe Area Fix
    return Container(
      // ✅ Dynamic bottom padding prevents overlap
      padding: EdgeInsets.fromLTRB(
          24, 16, 24, bottomPadding > 0 ? bottomPadding + 16 : 32),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(top: BorderSide(color: borderColor)),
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
                  _selectedBeds = null;
                  _selectedBaths = null;
                  _priceRange = const RangeValues(0, 1000000);
                  _sizeRange = const RangeValues(0, 5000);
                  _minPriceCtrl.clear();
                  _maxPriceCtrl.clear();
                  _minSizeCtrl.clear();
                  _selectedFeatures.clear();
                });
                Provider.of<FilterProvider>(context, listen: false)
                    .clearTempFilters();
              },
              child: Text(context.tr('reset'), // ✅ Localized
                  style: GoogleFonts.poppins(
                      color: Colors.grey[600], fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryBlue,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 4,
                shadowColor: kPrimaryBlue.withOpacity(0.3),
              ),
              onPressed: _applyFilters,
              child: Text(context.tr('show_results'), // ✅ Localized
                  style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color textColor) {
    return Text(title,
        style: GoogleFonts.poppins(
            fontSize: 15, fontWeight: FontWeight.w600, color: textColor));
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

    // Prepare Type List
    List<String> types = [];
    if (_selectedPropertyType != 'All') types.add(_selectedPropertyType);

    FilterModel newFilters = FilterModel(
      saleType: _selectedSaleType.toLowerCase(),
      propertyTypes: types,
      minPrice: minP,
      maxPrice: maxP,
      minBedrooms: _selectedBeds,
      minBathrooms: _selectedBaths,
      minSize: minS,
      onlyPremium: _onlyPremium, // ✅ Passing the tier filter

      // --- FIX: PREVENT TEXT SEARCH WIPEOUT ---
      // We explicitly carry over whatever keyword they typed in the search bar
      keywords: provider.tempFilters.keywords ?? provider.searchKeyword,

      // Map Dynamic Features back to Model Fields
      isFurnished: _selectedFeatures['Furnished'],
      hasGate: _selectedFeatures['Gate'] ?? _selectedFeatures['Security'],
    );

    provider.updateTempFilters(newFilters);
    provider.applyFilters();
    Navigator.pop(context, true);
  }
}

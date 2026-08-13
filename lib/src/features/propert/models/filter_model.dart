// lib/features/propert/models/filter_model.dart

class FilterModel {
  String saleType;
  List<String> propertyTypes;
  double? minPrice;
  double? maxPrice;
  int? minBedrooms;
  int? minBathrooms; // ADDED: For bathroom selection
  double? minSize; // ADDED: For the property size slider
  bool? isFurnished; // ADDED: For features
  bool? hasGate; // ADDED: For features
  String? keywords;
  bool? onlyPremium; // ✅ ADDED: For premium partner filtering

  FilterModel({
    this.saleType = 'rent', // Default to rent
    this.propertyTypes = const [],
    this.minPrice,
    this.maxPrice,
    this.minBedrooms,
    this.minBathrooms, // ADDED
    this.minSize, // ADDED
    this.isFurnished, // ADDED
    this.hasGate, // ADDED
    this.keywords,
    this.onlyPremium = false, // ✅ ADDED (defaults to false)
  });

  FilterModel copyWith({
    String? saleType,
    List<String>? propertyTypes,
    double? minPrice,
    double? maxPrice,
    int? minBedrooms,
    int? minBathrooms, // ADDED
    double? minSize, // ADDED
    bool? isFurnished, // ADDED
    bool? hasGate, // ADDED
    String? keywords,
    bool? onlyPremium, // ✅ ADDED
  }) {
    return FilterModel(
      saleType: saleType ?? this.saleType,
      propertyTypes: propertyTypes ?? this.propertyTypes,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      minBedrooms: minBedrooms ?? this.minBedrooms,
      minBathrooms: minBathrooms ?? this.minBathrooms, // ADDED
      minSize: minSize ?? this.minSize, // ADDED
      isFurnished: isFurnished ?? this.isFurnished, // ADDED
      hasGate: hasGate ?? this.hasGate, // ADDED
      keywords: keywords ?? this.keywords,
      onlyPremium: onlyPremium ?? this.onlyPremium, // ✅ ADDED
    );
  }

  // --- NO PHASE 1 CHANGES REQUIRED ---
  // This helper method is part of your existing logic
  // and is not part of the Phase 1 update, but we keep it.
  void clear() {
    saleType = 'rent';
    propertyTypes = [];
    minPrice = null;
    maxPrice = null;
    minBedrooms = null;
    minBathrooms = null;
    minSize = null;
    isFurnished = null;
    hasGate = null;
    keywords = null;
    onlyPremium = false; // ✅ ADDED
  }
  // --- END EXISTING LOGIC ---
}
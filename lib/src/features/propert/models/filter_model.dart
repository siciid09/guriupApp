// lib/src/features/propert/models/filter_model.dart

class FilterModel {
  // --- Core Categories ---
  String saleType; // 'rent' | 'buy' | 'sale'
  List<String> propertyTypes; // ['Apartment', 'Villa', 'House', etc.]

  // --- Location Relational Attributes ---
  String? countryId;
  String? cityId;
  String? districtId;
  String? city;
  String? district;

  // --- Numeric Dual-Ranges ---
  double? minPrice;
  double? maxPrice;
  double? minSize; // in m²
  double? maxSize; // in m²

  // --- Room & Capacity Selectors ---
  int? minBedrooms;
  int? minBathrooms;
  int? minParkingSpaces;
  int? floorLevel;

  // --- Structural & Lease Attributes ---
  String? furnishingStatus; // 'Furnished' | 'Semi-Furnished' | 'Unfurnished'
  String? condition; // 'Brand New' | 'Renovated' | 'Good' | 'Under Construction'
  String? paymentFrequency; // 'Monthly' | 'Quarterly' | 'Yearly'
  bool? isNegotiable;
  bool? onlyPremium; // Verified Partner / Subscription Tier

  // --- Array Containment (PostgreSQL `@>` operator) ---
  List<String> amenities; // ['Pool', 'Gym', 'WiFi', 'Elevator', 'Security', etc.]

  // --- Search & Sorting ---
  String? keywords;
  String sortBy; // 'newest' | 'price_asc' | 'price_desc' | 'size_desc' | 'popular'

  // --- Legacy Compatibility Flags ---
  bool? isFurnished;
  bool? hasGate;

  FilterModel({
    this.saleType = 'rent',
    this.propertyTypes = const [],
    this.countryId,
    this.cityId,
    this.districtId,
    this.city,
    this.district,
    this.minPrice,
    this.maxPrice,
    this.minSize,
    this.maxSize,
    this.minBedrooms,
    this.minBathrooms,
    this.minParkingSpaces,
    this.floorLevel,
    this.furnishingStatus,
    this.condition,
    this.paymentFrequency,
    this.isNegotiable,
    this.onlyPremium = false,
    this.amenities = const [],
    this.keywords,
    this.sortBy = 'newest',
    this.isFurnished,
    this.hasGate,
  });

  FilterModel copyWith({
    String? saleType,
    List<String>? propertyTypes,
    String? countryId,
    String? cityId,
    String? districtId,
    String? city,
    String? district,
    double? minPrice,
    double? maxPrice,
    double? minSize,
    double? maxSize,
    int? minBedrooms,
    int? minBathrooms,
    int? minParkingSpaces,
    int? floorLevel,
    String? furnishingStatus,
    String? condition,
    String? paymentFrequency,
    bool? isNegotiable,
    bool? onlyPremium,
    List<String>? amenities,
    String? keywords,
    String? sortBy,
    bool? isFurnished,
    bool? hasGate,
  }) {
    return FilterModel(
      saleType: saleType ?? this.saleType,
      propertyTypes: propertyTypes ?? this.propertyTypes,
      countryId: countryId ?? this.countryId,
      cityId: cityId ?? this.cityId,
      districtId: districtId ?? this.districtId,
      city: city ?? this.city,
      district: district ?? this.district,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      minSize: minSize ?? this.minSize,
      maxSize: maxSize ?? this.maxSize,
      minBedrooms: minBedrooms ?? this.minBedrooms,
      minBathrooms: minBathrooms ?? this.minBathrooms,
      minParkingSpaces: minParkingSpaces ?? this.minParkingSpaces,
      floorLevel: floorLevel ?? this.floorLevel,
      furnishingStatus: furnishingStatus ?? this.furnishingStatus,
      condition: condition ?? this.condition,
      paymentFrequency: paymentFrequency ?? this.paymentFrequency,
      isNegotiable: isNegotiable ?? this.isNegotiable,
      onlyPremium: onlyPremium ?? this.onlyPremium,
      amenities: amenities ?? this.amenities,
      keywords: keywords ?? this.keywords,
      sortBy: sortBy ?? this.sortBy,
      isFurnished: isFurnished ?? this.isFurnished,
      hasGate: hasGate ?? this.hasGate,
    );
  }

  void clear() {
    saleType = 'rent';
    propertyTypes = [];
    countryId = null;
    cityId = null;
    districtId = null;
    city = null;
    district = null;
    minPrice = null;
    maxPrice = null;
    minSize = null;
    maxSize = null;
    minBedrooms = null;
    minBathrooms = null;
    minParkingSpaces = null;
    floorLevel = null;
    furnishingStatus = null;
    condition = null;
    paymentFrequency = null;
    isNegotiable = null;
    onlyPremium = false;
    amenities = [];
    keywords = null;
    sortBy = 'newest';
    isFurnished = null;
    hasGate = null;
  }

  /// Converts the complete model into query params for Supabase / SQL endpoints
  Map<String, dynamic> toApiParams() {
    final Map<String, dynamic> params = {};

    params['mode'] = (saleType.toLowerCase() == 'sale' || saleType.toLowerCase() == 'buy') ? 'buy' : 'rent';

    if (propertyTypes.isNotEmpty) {
      params['type'] = propertyTypes.join(',');
    }
    if (city != null && city!.isNotEmpty) params['city'] = city;
    if (district != null && district!.isNotEmpty) params['district'] = district;
    if (cityId != null) params['cityId'] = cityId;
    if (districtId != null) params['districtId'] = districtId;

    if (minPrice != null) params['minPrice'] = minPrice.toString();
    if (maxPrice != null) params['maxPrice'] = maxPrice.toString();
    if (minSize != null) params['minSize'] = minSize.toString();
    if (maxSize != null) params['maxSize'] = maxSize.toString();

    if (minBedrooms != null) params['bedrooms'] = minBedrooms.toString();
    if (minBathrooms != null) params['bathrooms'] = minBathrooms.toString();
    if (minParkingSpaces != null) params['parking'] = minParkingSpaces.toString();
    if (floorLevel != null) params['floor'] = floorLevel.toString();

    if (furnishingStatus != null && furnishingStatus != 'Any') params['furnishing'] = furnishingStatus;
    if (condition != null && condition != 'Any') params['condition'] = condition;
    if (paymentFrequency != null) params['paymentFreq'] = paymentFrequency;
    if (isNegotiable != null) params['negotiable'] = isNegotiable.toString();
    if (onlyPremium == true) params['featured'] = 'true';

    if (amenities.isNotEmpty) {
      params['amenities'] = amenities.join(',');
    }
    if (keywords != null && keywords!.trim().isNotEmpty) {
      params['q'] = keywords!.trim();
    }
    params['sort'] = sortBy;

    return params;
  }
}
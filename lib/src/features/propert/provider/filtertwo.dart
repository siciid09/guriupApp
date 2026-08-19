// lib/src/features/propert/provider/location_filter_provider.dart

import 'package:flutter/material.dart';
import 'package:guriup/src/features/widgets/location_selector_sheet.dart';

/// A globally shared provider that synchronizes location filtering 
/// across multiple dashboards (e.g., Properties and Hotels).
/// By centralizing this state, updating the location in one tab 
/// automatically propagates the new filter to the others without duplicating logic.
class LocationFilterProvider extends ChangeNotifier {
  LocationResult? _selectedLocation;

  /// Retrieves the currently selected location globally.
  LocationResult? get selectedLocation => _selectedLocation;

  /// Updates the global location filter and notifies all listening UI components
  /// (like home.dart and hotelsmain.dart) to rebuild their streams and fetch new data.
  void setLocation(LocationResult? location) {
    // Prevent unnecessary rebuilds if the exact same location is passed
    if (_selectedLocation?.city == location?.city &&
        _selectedLocation?.country == location?.country &&
        _selectedLocation?.district == location?.district) {
      return;
    }

    _selectedLocation = location;
    notifyListeners();
  }

  /// Clears the global location filter, returning to a global/unfiltered state.
  void clearLocation() {
    if (_selectedLocation != null) {
      _selectedLocation = null;
      notifyListeners();
    }
  }
}
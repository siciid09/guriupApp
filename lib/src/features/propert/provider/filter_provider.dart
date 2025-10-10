// lib/features/propert/provider/filter_provider.dart

import 'package:flutter/material.dart';
import 'package:guriup/src/features/propert/models/filter_model.dart';

class FilterProvider with ChangeNotifier {
  FilterModel _activeFilters = FilterModel();
  FilterModel _tempFilters = FilterModel();

  String _searchKeyword = '';

  final PageController pageController = PageController();
  int _tabIndex = 0;

  // --- Getters to access the state from the UI ---
  FilterModel get activeFilters => _activeFilters;
  FilterModel get tempFilters => _tempFilters;
  String get searchKeyword => _searchKeyword;
  int get tabIndex => _tabIndex;

  get saleStatus => null;

  get selectedTypes => null;

  get priceRange => null;

  get minBedrooms => null;

  /// Updates the search keyword AND notifies the SearchScreen to rebuild.
  void performSearch(String keyword) {
    _searchKeyword = keyword;
    notifyListeners();
  }

  void startEditingFilters() {
    _tempFilters = _activeFilters.copyWith();
    notifyListeners();
  }

  void clearTempFilters() {
    _tempFilters.clear();
    notifyListeners();
  }

  void updateTempFilters(FilterModel newFilters) {
    _tempFilters = newFilters;
    notifyListeners();
  }

  /// Applies filters from the FilterSheet and notifies listeners.
  void applyFilters() {
    _activeFilters = _tempFilters.copyWith();
    _searchKeyword =
        _tempFilters.keywords ?? ''; // Also apply keyword from filter sheet

    // After applying the new filters, this line tells the app to
    // programmatically switch to the Search tab (index 1).
    changeTab(1);

    // Notifying listeners to make sure all parts of the UI
    // that depend on filters are updated.
    notifyListeners();
  }

  // --- Navigation Methods ---
  void changeTab(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index;
    pageController.jumpToPage(index);
    notifyListeners();
  }

  void setTabIndex(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index;
    notifyListeners();
  }
}

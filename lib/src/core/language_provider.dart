// lib/src/core/localization/language_provider.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_translations.dart';

class LanguageProvider extends ChangeNotifier {
  // Default language is English
  String _currentLanguage = 'en';

  String get currentLanguage => _currentLanguage;

  LanguageProvider() {
    _loadSavedLanguage();
  }

  // Load language from device memory
  Future<void> _loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    _currentLanguage = prefs.getString('app_language') ?? 'en';
    notifyListeners();
  }

  // Change language and save it
  Future<void> setLanguage(String languageCode) async {
    if (_currentLanguage == languageCode) return;

    _currentLanguage = languageCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_language', languageCode);

    notifyListeners(); // This updates the whole app instantly
  }

  // The actual translation logic
  String translate(String key) {
    // Look up the word in the dictionary. If missing, return the key as a fallback.
    return AppTranslations.translations[_currentLanguage]?[key] ?? key;
  }
}

//jooji jooji
// ====================================================================
// SUPER MODERN TRICK: DART EXTENSION
// This allows you to type context.tr('key') anywhere in your UI!
// ====================================================================
extension LocalizationExtension on BuildContext {
  String tr(String key) {
    // listen: true means the UI will rebuild instantly when language changes
    return Provider.of<LanguageProvider>(this, listen: true).translate(key);
  }
}

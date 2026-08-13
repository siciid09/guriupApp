// lib/src/core/app_config.dart

class AppConfig {
  // Brand Assets
  static const String appName = 'GuriUp';
  static const String defaultSupportPhone = '252653227084';

  // Platform Constraints
  static const int maxFreeImages = 3;
  static const int maxProImages = 10;
  static const int maxMenuUploadsFree = 5;
  static const int maxMenuUploadsPro = 50;

  /// Returns the allowed image upload limit based on the user's active tier
  static int getImageLimit(String tier) {
    final lowerTier = tier.toLowerCase().trim();
    if (lowerTier == 'pro' || lowerTier == 'admin' || lowerTier == 'premium') {
      return maxProImages;
    }
    return maxFreeImages;
  }
}

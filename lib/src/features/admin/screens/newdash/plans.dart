// lib/src/core/config/plans.dart

/// Safely maps the raw string from Firestore to a strict Enum.
enum PlanTier { free, pro, premium, agentPro, admin }

/// Represents the strict limits and feature flags for a specific plan.
class PlanLimits {
  final int maxImagesPerListing;
  final int maxActiveListings;
  final bool canUploadVideo;
  final bool canAccessAnalytics;
  final bool hasVerifiedBadge;
  final bool canUsePremiumAmenities;
  final int
      maxActiveChats; // Limits total chat threads, not individual messages
  final bool hasPrioritySupport;

  const PlanLimits({
    required this.maxImagesPerListing,
    required this.maxActiveListings,
    required this.canUploadVideo,
    required this.canAccessAnalytics,
    required this.hasVerifiedBadge,
    required this.canUsePremiumAmenities,
    required this.maxActiveChats,
    required this.hasPrioritySupport,
  });
}

/// The Single Source of Truth for all Free/Pro/Premium logic.
class PlanConfig {
  /// Helper to strictly parse the database string
  static PlanTier parseTier(String? tierString) {
    if (tierString == null) return PlanTier.free;

    switch (tierString.toLowerCase().trim()) {
      case 'pro':
        return PlanTier.pro;
      case 'premium':
      case 'hotel_premium': // ✅ Catch Payment Page Plan
        return PlanTier.premium;
      case 'agent_pro':
      case 'agentpro':
      case 'agent_premium': // ✅ Catch Payment Page Plan
        return PlanTier.agentPro;
      case 'admin':
      case 'sadmin':
        return PlanTier.admin;
      case 'free':
      default:
        return PlanTier.free;
    }
  }

  /// Global helper used in UI cards (e.g., ListingCard, HotelCard)
  /// to check if a user is verified/premium.
  // ✅ VIP WRISTBAND FIX: Now accepts the strict RAM Enum directly
  static bool isPro(PlanTier tier) {
    return tier != PlanTier.free; // Unified multi-tier logic
  }

  /// Gets the exact feature limits based on the user's tier.
  /// Use this in add_pro.dart, edit_prop.dart, addhotel.dart, etc.
  // ✅ VIP WRISTBAND FIX: Bypasses string parsing for instant RAM checks
  // ✅ VIP WRISTBAND FIX: True Multi-Tier SaaS Architecture
  static PlanLimits getLimits(PlanTier tier) {
    switch (tier) {
      case PlanTier.free:
        // STRICT FREE TIER LIMITS (Starter)
        return const PlanLimits(
          maxImagesPerListing: 3,
          maxActiveListings: 2,
          canUploadVideo: false,
          canAccessAnalytics: false,
          hasVerifiedBadge: false,
          canUsePremiumAmenities: false,
          maxActiveChats: 5,
          hasPrioritySupport: false,
        );

      case PlanTier.pro:
        // STANDARD PRO LIMITS (Mid-Tier)
        return const PlanLimits(
          maxImagesPerListing: 15, // Good media allowance
          maxActiveListings: 15, // Increased listings
          canUploadVideo: false, // Still locked to incentivize Premium
          canAccessAnalytics: true, // Unlocked basic stats
          hasVerifiedBadge: true, // Blue checkmark to build trust
          canUsePremiumAmenities: true, // Can list premium features
          maxActiveChats: 100, // Enough for an active agent
          hasPrioritySupport: false,
        );

      case PlanTier.premium:
      case PlanTier.agentPro:
        // PREMIUM/AGENT-PRO LIMITS (High-Tier)
        return const PlanLimits(
          maxImagesPerListing: 30, // Excellent media allowance
          maxActiveListings: 100, // Large portfolio capacity
          canUploadVideo: true, // Unlocked video tours
          canAccessAnalytics: true, // Unlocked advanced stats
          hasVerifiedBadge: true, // Blue checkmark
          canUsePremiumAmenities: true, // Full features unlocked
          maxActiveChats: 1000, // Massive communication capacity
          hasPrioritySupport: true, // VIP Queue for support
        );

      case PlanTier.admin:
        // UNLIMITED ADMIN LIMITS (God Mode)
        return const PlanLimits(
          maxImagesPerListing: 9999,
          maxActiveListings: 9999,
          canUploadVideo: true,
          canAccessAnalytics: true,
          hasVerifiedBadge: true,
          canUsePremiumAmenities: true,
          maxActiveChats: 9999,
          hasPrioritySupport: true,
        );
    }
  }
}

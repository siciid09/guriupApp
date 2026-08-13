import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
// Make sure this import points to your subscription screen location
//import 'package:guriup/src/features/subscription/subscription_screen.dart';

class PremiumLockWidget extends StatelessWidget {
  final Widget child;
  final bool isLocked;
  final String? lockLabel;
  final bool isSmall;

  const PremiumLockWidget({
    super.key,
    required this.child,
    this.isLocked = false,
    this.lockLabel,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isLocked) return child;

    return GestureDetector(
      onTap: () => _showUpgradeDialog(context),
      behavior: HitTestBehavior.opaque,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Locked Content (Optimized: Removed heavy GPU blur for high performance)
          AbsorbPointer(
            absorbing: true,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                child, // The original UI
                Positioned.fill(
                  child: Container(
                    // Adapts perfectly to light/dark mode without dropping frame rates
                    color: Theme.of(context)
                        .scaffoldBackgroundColor
                        .withOpacity(0.75),
                  ),
                ),
              ],
            ),
          ),

          // 2. The Lock Badge
          if (isSmall) _buildMiniLock(context) else _buildPremiumBadge(context),
        ],
      ),
    );
  }

  Widget _buildPremiumBadge(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
          const BoxShadow(
            color: Colors.black26,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text(
            lockLabel ?? "Upgrade to Unlock",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniLock(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.amber[700],
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
        ],
      ),
      child: const Icon(Icons.lock, color: Colors.white, size: 14),
    );
  }

  void _showUpgradeDialog(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Close",
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) => Container(),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curvedValue = Curves.easeInOutBack.transform(anim1.value) - 1.0;
        return Transform(
          transform: Matrix4.translationValues(0.0, curvedValue * 200, 0.0),
          child: Opacity(
            opacity: anim1.value,
            child: AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              contentPadding: const EdgeInsets.all(24),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.workspace_premium,
                        color: Colors.amber, size: 40),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Unlock Pro Features",
                    style: GoogleFonts.poppins(
                        fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "This feature is locked on the Free plan. Upgrade to GuriUp Pro to access maps, analytics, and more.",
                    style: GoogleFonts.poppins(
                        fontSize: 14, color: Colors.grey[600]),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const SubscriptionScreen()));
                      },
                      child: const Text("View Plans & Pricing"),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text("Maybe Later",
                        style: GoogleFonts.poppins(color: Colors.grey)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

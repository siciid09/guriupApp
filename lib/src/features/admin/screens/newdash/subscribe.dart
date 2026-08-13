import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

// --- PROJECT IMPORTS ---
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class SubscriptionScreen1s extends StatefulWidget {
  final bool initialIsHotel;
  const SubscriptionScreen1s({super.key, this.initialIsHotel = false});

  @override
  State<SubscriptionScreen1s> createState() => _SubscriptionScreen1sState();
}

class _SubscriptionScreen1sState extends State<SubscriptionScreen1s> {
  bool _isLoading = true;

  // Real Subscriber Truth Data
  String _ownerName = "User";
  String _businessName = "Account Identity";
  String _businessType = "Member Account";
  DateTime? _joinedDate;
  DateTime? _expiryDate;

  @override
  void initState() {
    super.initState();
    _fetchSubscriberContext();
  }

  Future<void> _fetchSubscriberContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // 1. Fetch live documents from all collections to guarantee zero missing data
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final hotelDoc = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(user.uid)
          .get();
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .get();

      Map<String, dynamic> merged = {};
      if (userDoc.exists) merged.addAll(userDoc.data() ?? {});
      if (agentDoc.exists) merged.addAll(agentDoc.data() ?? {});
      if (hotelDoc.exists) merged.addAll(hotelDoc.data() ?? {});

      if (mounted) {
        setState(() {
          // Extract Owner Name
          _ownerName = merged['name'] ??
              merged['displayName'] ??
              user.displayName ??
              "Account Owner";

          // Determine Exact Business Identity & Type
          final role = (merged['role'] ?? 'user').toString().toLowerCase();
          if (role == 'hoadmin' || hotelDoc.exists) {
            _businessType = "Hotel & Hospitality Partner";

            // ✅ FIX: Safe database map extraction to prevent Dart ternary syntax errors
            String? fallbackName;
            if (hotelDoc.exists && hotelDoc.data() != null) {
              final hData = hotelDoc.data() as Map<String, dynamic>;
              fallbackName = hData['name'];
            }
            _businessName =
                merged['hotelName'] ?? fallbackName ?? "Managed Hotel";
          } else if (role == 'agent' || role == 'reagent' || agentDoc.exists) {
            _businessType = "Real Estate Agency";
            _businessName = merged['agencyName'] ??
                merged['businessName'] ??
                "Real Estate Agent";
          } else {
            _businessType = "Standard Account";
            _businessName = _ownerName;
          }

          // Extract Dates
          if (merged['createdAt'] != null && merged['createdAt'] is Timestamp) {
            _joinedDate = (merged['createdAt'] as Timestamp).toDate();
          }
          if (merged['planExpiryDate'] != null &&
              merged['planExpiryDate'] is Timestamp) {
            _expiryDate = (merged['planExpiryDate'] as Timestamp).toDate();
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Subscription Truth Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final subProvider = context.watch<SubscriptionProvider>();
    final isPro = subProvider.isPro;
    final currentTier = subProvider.currentTier;
    final String currentTierName = currentTier.name.toUpperCase();

    // Dynamically calculate days remaining
    int daysLeft = 0;
    if (_expiryDate != null) {
      daysLeft = _expiryDate!.difference(DateTime.now()).inDays;
      if (daysLeft < 0) daysLeft = 0;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAFC),
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded,
                color: Color(0xFF1E293B), size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: Text("Subscription Suite",
            style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF0F172A),
                fontWeight: FontWeight.w900,
                fontSize: 20)),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                  color: Color(0xFF2563EB), strokeWidth: 3))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // =========================================================
                  // 1. SUPER MODERN DYNAMIC TOP SUBSCRIBER CARD
                  // =========================================================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isPro
                            ? [
                                const Color(0xFF0F172A),
                                const Color(0xFF1E293B)
                              ] // Premium Slate
                            : [
                                const Color(0xFF475569),
                                const Color(0xFF64748B)
                              ], // Starter Grey
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: (isPro ? const Color(0xFF0F172A) : Colors.grey)
                              .withOpacity(0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Badge Bar
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: isPro
                                    ? const Color(0xFF10B981).withOpacity(0.2)
                                    : Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: isPro
                                        ? const Color(0xFF10B981)
                                            .withOpacity(0.5)
                                        : Colors.white24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                      isPro
                                          ? Icons.workspace_premium_rounded
                                          : Icons.star_outline_rounded,
                                      color: isPro
                                          ? const Color(0xFF34D399)
                                          : Colors.white,
                                      size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    isPro
                                        ? "$currentTierName ACTIVE"
                                        : "FREE PLAN",
                                    style: GoogleFonts.plusJakartaSans(
                                        color: isPro
                                            ? const Color(0xFF34D399)
                                            : Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11,
                                        letterSpacing: 1.1),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.shield_rounded,
                                  color: Colors.white70, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),

                        // Business & Owner Info
                        Text(_businessName,
                            style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                                letterSpacing: -0.5)),
                        const SizedBox(height: 6),
                        Text("$_businessType • $_ownerName",
                            style: GoogleFonts.plusJakartaSans(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Divider(color: Colors.white12, height: 1),
                        ),

                        // Real Metadata Grid
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("JOINED DATE",
                                    style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white54,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0)),
                                const SizedBox(height: 4),
                                Text(
                                  _joinedDate != null
                                      ? DateFormat('MMM dd, yyyy')
                                          .format(_joinedDate!)
                                      : "Recent",
                                  style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text("EXPIRY DATE",
                                    style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white54,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0)),
                                const SizedBox(height: 4),
                                Text(
                                  isPro
                                      ? (_expiryDate != null
                                          ? DateFormat('MMM dd, yyyy')
                                              .format(_expiryDate!)
                                          : "Lifetime")
                                      : "N/A",
                                  style: GoogleFonts.plusJakartaSans(
                                      color:
                                          isPro ? Colors.white : Colors.white54,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text("DAYS LEFT",
                                    style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white54,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0)),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      isPro ? "$daysLeft" : "0",
                                      style: GoogleFonts.plusJakartaSans(
                                          color: isPro
                                              ? const Color(0xFF34D399)
                                              : Colors.white54,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(" days",
                                        style: GoogleFonts.plusJakartaSans(
                                            color: Colors.white54,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // =========================================================
                  // 2. SUBSCRIPTION HISTORY SECTION (100% REAL DATA LIST)
                  // =========================================================
                  Row(
                    children: [
                      Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(2))),
                      const SizedBox(width: 10),
                      Text("SUBSCRIPTION HISTORY",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF64748B),
                              letterSpacing: 1.2)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  user == null
                      ? const SizedBox.shrink()
                      : StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('subscription_history')
                              .where('userId', isEqualTo: user.uid)
                              .orderBy('createdAt', descending: true)
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                  child: Padding(
                                      padding: EdgeInsets.all(20),
                                      child: CircularProgressIndicator()));
                            }

                            final historyDocs = snapshot.data?.docs ?? [];

                            // FALLBACK GENERATOR: If history collection is empty, render the initial account log
                            if (historyDocs.isEmpty) {
                              return _buildHistoryCard(
                                title: isPro
                                    ? "$currentTierName Plan (Active)"
                                    : "Free Starter Plan",
                                date: _joinedDate ?? DateTime.now(),
                                status: isPro ? "ACTIVE" : "EXPIRED",
                                amount: isPro ? "Paid" : "\$0.00",
                                method: "Initial Registration",
                                isPro: isPro,
                              );
                            }

                            return ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: historyDocs.length,
                              itemBuilder: (context, index) {
                                final data = historyDocs[index].data()
                                    as Map<String, dynamic>;
                                final tier = (data['planTier'] ?? 'free')
                                    .toString()
                                    .toUpperCase();
                                final status = (data['status'] ?? 'expired')
                                    .toString()
                                    .toUpperCase();
                                final amount = data['amountPaid'] != null
                                    ? "\$${data['amountPaid']}"
                                    : "Free";
                                final method =
                                    data['paymentMethod'] ?? "System Change";

                                Timestamp? ts = data['createdAt'] as Timestamp?;
                                DateTime logDate =
                                    ts?.toDate() ?? DateTime.now();

                                bool logIsPro = PlanConfig.isPro(
                                    PlanConfig.parseTier(data['planTier']));

                                return _buildHistoryCard(
                                  title: "$tier Plan",
                                  date: logDate,
                                  status: status,
                                  amount: amount,
                                  method: method,
                                  isPro: logIsPro,
                                );
                              },
                            );
                          },
                        ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
    );
  }

  // --- REUSABLE HISTORY CARD UI ---
  Widget _buildHistoryCard({
    required String title,
    required DateTime date,
    required String status,
    required String amount,
    required String method,
    required bool isPro,
  }) {
    Color badgeColor =
        isPro ? const Color(0xFF10B981) : const Color(0xFF64748B);
    if (status == 'EXPIRED') badgeColor = const Color(0xFFEF4444);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(isPro ? Icons.verified_rounded : Icons.history_rounded,
                color: badgeColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: const Color(0xFF1E293B))),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: badgeColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6)),
                      child: Text(status,
                          style: GoogleFonts.plusJakartaSans(
                              color: badgeColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 9)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text("${DateFormat('MMM dd, yyyy').format(date)} • $method",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

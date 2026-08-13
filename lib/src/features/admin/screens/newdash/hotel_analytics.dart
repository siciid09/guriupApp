import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

// --- IMPORTANT: Update this import to match your project's subscription screen ---
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:guriup/src/features/admin/screens/plans.dart'; // ✅ Centralized Plans

class HotelAnalyticsTab extends StatelessWidget {
  final String hotelId;
  final String planTier;
  final DateTime? planExpiryDate; // ✅ Added Expiry Date Security

  const HotelAnalyticsTab({
    super.key,
    required this.hotelId,
    this.planTier = 'free',
    this.planExpiryDate,
  });

  // ✅ SECURE PLAN CHECK: Verifies exact tier limits AND expiration date
  bool get isPro {
    if (planTier.toLowerCase() == 'free') return false;
    if (planExpiryDate != null && DateTime.now().isAfter(planExpiryDate!)) {
      return false; // Expired
    }
    return PlanConfig.getLimits(PlanConfig.parseTier(planTier))
        .canAccessAnalytics;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false, // <-- REMOVES BACK BUTTON
        backgroundColor: theme.scaffoldBackgroundColor, // <-- DARK MODE FIX
        elevation: 0,
        title: Text(
          context.tr('business_analytics') ??
              "Business Analytics", // <-- TRANSLATION
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: textColor, // <-- DARK MODE FIX
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('performance_overview') ??
                  "Performance Overview", // <-- TRANSLATION
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: textColor, // <-- DARK MODE FIX
              ),
            ),
            const SizedBox(height: 16),
            // 1. REAL CONVERSION FUNNEL (Views vs Clicks)
            _buildRealPerformanceStats(),

            const SizedBox(height: 32),

            Text(
              "Revenue Insights",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 16),

            // 2. REAL REVENUE & CHART (Bookings Collection)
            _buildRealRevenueAndChart(context),

            const SizedBox(height: 32),

            Text(
              "Lead Channels",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 16),

            // 3. REAL LEAD CHANNELS (Analytics Collection)
            _buildRealLeadChannels(context),

            const SizedBox(height: 100), // Bottom padding
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. PERFORMANCE OVERVIEW (100% REAL DATA)
  // ===========================================================================
  Widget _buildRealPerformanceStats() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('analytics_views')
          .where('hotelId', isEqualTo: hotelId)
          .snapshots(),
      builder: (context, analyticsSnap) {
        if (!analyticsSnap.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6366F1)));
        }

        int views = 0;
        int clicks = 0;

        // Parse actual interaction events for 100% parity with the web dashboard
        for (var doc in analyticsSnap.data!.docs) {
          final type = doc['type'].toString();
          if (type == 'view_hotel') {
            views++;
          } else if (type.startsWith('click_')) {
            clicks++;
          }
        }

        // Calculate real conversion rate
        double conversion = views > 0 ? (clicks / views) * 100 : 0.0;

        return Row(
          children: [
            _miniStatBox(
              "Profile Views",
              NumberFormat.compact().format(views),
              Icons.visibility_rounded,
              const Color(0xFF3B82F6),
            ),
            const SizedBox(width: 12),
            _miniStatBox(
              "Conversion Rate",
              "${conversion.toStringAsFixed(1)}%",
              Icons.bolt_rounded,
              const Color(0xFFF59E0B),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // 2. REVENUE & CHART (100% REAL DATA + FREEMIUM LOCK)
  // ===========================================================================
  Widget _buildRealRevenueAndChart(BuildContext context) {
    // ✅ ZERO-READ LOCK: Abort database fetch entirely if not Pro
    if (!isPro) {
      return _buildStandaloneLock(context, "Unlock Revenue Analytics");
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where('hotelId', isEqualTo: hotelId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 300,
            child: Center(
                child: CircularProgressIndicator(color: Color(0xFF6366F1))),
          );
        }

        final docs = snapshot.data!.docs;

        double confirmedRevenue = 0;
        double pendingRevenue = 0;

        // Map to hold monthly revenue for the chart (1 = Jan, 12 = Dec)
        Map<int, double> monthlyRevenue = {
          for (var i = 1; i <= 12; i++) i: 0.0
        };
        double maxMonthlyRevenue = 0;

        final currentYear = DateTime.now().year;

        for (var doc in docs) {
          final data = doc.data() as Map<String, dynamic>;
          final status = (data['paymentStatus'] ?? data['status'] ?? 'pending')
              .toString()
              .toLowerCase();
          final amount =
              (data['totalAmount'] ?? data['totalPrice'] ?? 0.0) as num;

          // Calculate Totals
          if (status == 'confirmed' ||
              status == 'paid' ||
              status == 'checked-in' ||
              status == 'checked-out') {
            confirmedRevenue += amount.toDouble();

            // Calculate Monthly Data for Chart (Only for current year)
            if (data['createdAt'] != null) {
              DateTime date = (data['createdAt'] as Timestamp).toDate();
              if (date.year == currentYear) {
                monthlyRevenue[date.month] =
                    (monthlyRevenue[date.month] ?? 0) + amount.toDouble();
                if (monthlyRevenue[date.month]! > maxMonthlyRevenue) {
                  maxMonthlyRevenue = monthlyRevenue[date.month]!;
                }
              }
            }
          } else if (status == 'pending') {
            pendingRevenue += amount.toDouble();
          }
        }

        double projectedRevenue = confirmedRevenue + pendingRevenue;

        // Generate Real FlSpots for the Chart
        List<FlSpot> chartSpots = [];
        for (int i = 1; i <= 12; i++) {
          chartSpots.add(FlSpot(i.toDouble(), monthlyRevenue[i]!));
        }

        // ✅ FIX: Removed the Stack since the Lock is handled before the fetch
        return Column(
          children: [
            // REVENUE CARD
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF334155)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1E293B).withOpacity(0.2),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  )
                ],
              ),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Projected Revenue",
                          style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600)),
                      Icon(Icons.insights_rounded, color: Colors.white54),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    NumberFormat.currency(symbol: '\$')
                        .format(projectedRevenue),
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(color: Colors.white12, height: 1),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _revenueColumn("Confirmed", confirmedRevenue,
                          const Color(0xFF10B981)),
                      _revenueColumn(
                          "Pending", pendingRevenue, const Color(0xFFF59E0B)),
                    ],
                  )
                ],
              ),
            ),
            const SizedBox(height: 16),

            // REAL CHART
            Container(
              height: 220,
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 24, 24, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFF1F5F9), width: 2),
              ),
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            NumberFormat.compactCurrency(symbol: '\$')
                                .format(value),
                            style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        interval: 2, // Show every 2nd month to avoid crowding
                        getTitlesWidget: (value, meta) {
                          const months = [
                            'Jan',
                            'Feb',
                            'Mar',
                            'Apr',
                            'May',
                            'Jun',
                            'Jul',
                            'Aug',
                            'Sep',
                            'Oct',
                            'Nov',
                            'Dec'
                          ];
                          int index = value.toInt() - 1;
                          if (index >= 0 && index < 12) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                months[index],
                                style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                  minX: 1,
                  maxX: 12,
                  minY: 0,
                  maxY: maxMonthlyRevenue > 0
                      ? maxMonthlyRevenue * 1.2
                      : 1000, // Dynamic Y-Axis scaling
                  lineBarsData: [
                    LineChartBarData(
                      spots: chartSpots,
                      isCurved: true,
                      color: const Color(0xFF6366F1),
                      barWidth: 4,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF6366F1).withOpacity(0.3),
                            const Color(0xFF6366F1).withOpacity(0.0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // 3. LEAD CHANNELS (100% REAL DATA + FREEMIUM LOCK)
  // ===========================================================================
  Widget _buildRealLeadChannels(BuildContext context) {
    // ✅ ZERO-READ LOCK: Abort database fetch entirely if not Pro
    if (!isPro) {
      return _buildStandaloneLock(context, "Unlock Lead Tracking");
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('analytics_views')
          .where('hotelId', isEqualTo: hotelId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 150,
            child: Center(
                child: CircularProgressIndicator(color: Color(0xFF6366F1))),
          );
        }

        final docs = snapshot.data!.docs;

        // Count specific clicks
        int whatsappLeads =
            docs.where((d) => d['type'] == 'click_whatsapp').length;
        int callLeads = docs.where((d) => d['type'] == 'click_call').length;

        // Chat leads could be counted from the 'chats' collection, but for UI consistency,
        // we assume an analytics event 'click_chat' is fired when a guest messages.
        int chatLeads = docs.where((d) => d['type'] == 'click_chat').length;

        // ✅ FIX: Removed the Stack since the Lock is handled before the fetch
        return Column(
          children: [
            _channelTile("WhatsApp Leads", whatsappLeads,
                const Color(0xFF10B981), Icons.wechat_rounded),
            _channelTile("Direct Calls", callLeads, const Color(0xFF3B82F6),
                Icons.phone_rounded),
            _channelTile("In-App Inquiries", chatLeads, const Color(0xFFA855F7),
                Icons.forum_rounded),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // UI HELPERS
  // ===========================================================================

  Widget _miniStatBox(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1F5F9), width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 16),
            Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: 22,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF94A3B8),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _revenueColumn(String label, double amount, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Text(
          NumberFormat.currency(symbol: '\$').format(amount),
          style: GoogleFonts.plusJakartaSans(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  Widget _channelTile(String label, int count, Color color, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: const Color(0xFF1E293B),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FD),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              NumberFormat.compact().format(count),
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: const Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ZERO-READ FREEMIUM LOCK
  // ===========================================================================
  Widget _buildStandaloneLock(BuildContext context, String title) {
    return Container(
      height: 300,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC), // Light grey background
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 20,
                )
              ],
            ),
            child: const Icon(Icons.lock_rounded,
                size: 32, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: const Color(0xFF1E293B),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40, vertical: 8),
            child: Text(
              "This is a premium feature. Upgrade your plan to access real-time charts and lead tracking.",
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Color(0xFF64748B), fontSize: 13, height: 1.5),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E293B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const SubscriptionScreen(initialIsHotel: true),
                ),
              );
            },
            icon: const Icon(Icons.workspace_premium_rounded, size: 18),
            label: Text(
              "UPGRADE TO PRO",
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

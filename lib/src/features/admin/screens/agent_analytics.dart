import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';

import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';

class AgentAnalyticsScreen extends StatefulWidget {
  final bool isHotel;
  const AgentAnalyticsScreen({super.key, this.isHotel = false});

  @override
  State<AgentAnalyticsScreen> createState() => _AgentAnalyticsScreenState();
}

class _AgentAnalyticsScreenState extends State<AgentAnalyticsScreen> {
  final User? currentUser = FirebaseAuth.instance.currentUser;
  bool _isLoading = true;

  // --- DYNAMIC DATA STORE (100% REAL) ---
  int _totalViews = 0;
  int _totalLeads = 0;
  int _totalTours = 0;
  double _activePipelineValue = 0.0; // REAL Calculated Value

  Map<String, int> _statusCounts = {
    'active': 0,
    'sold': 0,
    'rented': 0,
    'draft': 0
  };
  Map<String, int> _typeDistribution = {};
  Map<String, int> _citySummary = {};
  List<FlSpot> _dynamicChartSpots = [];
  List<Map<String, dynamic>> _topAssets = [];

  // Live calculated metrics
  String _avgReplyTime = "< 1h";
  String _averageRating = "0.0 ★";

  @override
  void initState() {
    super.initState();
    _fetchDeepAnalytics();
  }

Future<void> _fetchDeepAnalytics() async {
    if (currentUser == null) return;
    try {
      setState(() => _isLoading = true);
      final uid = currentUser!.uid;

      // 1. FETCH FROM SUPABASE API (Views, Leads, Pipeline, Top Properties, Charts)
      final apiData = await ApiService.getAgentAnalytics(uid);
      final properties = await ApiService.getProperties(agentId: uid, limit: 200);

      if (!mounted) return;

      // 2. KEEP CHATS IN FIREBASE (As Requested)
      double calculatedRating = 0.0;
      int reviewCount = 0;
      try {
        // Fetch reviews securely via backend
        final reviewRes = await ApiService.getAgentAnalytics(uid); // Re-use the existing endpoint if it returns rating arrays, or direct HTTP
        final reviewsList = reviewRes?['reviews'] as List? ?? [];
        if (reviewsList.isNotEmpty) {
          double sum = 0;
          for (var r in reviewsList) {
            sum += (r['rating'] as num?)?.toDouble() ?? 0.0;
          }
          calculatedRating = sum / reviewsList.length;
          reviewCount = reviewsList.length;
        }
      } catch (e) {
        debugPrint("Reviews fetch error: $e");
      }

      // Calculate Real Average Reply Time using Firebase Chats
      final recentChatsSnap = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: uid)
          .orderBy('lastMessageTimestamp', descending: true)
          .limit(10)
          .get();

      int totalReplyDeltaMins = 0;
      int replyCount = 0;

      final messageFutures = recentChatsSnap.docs.map((chatDoc) =>
          FirebaseFirestore.instance
              .collection('chats')
              .doc(chatDoc.id)
              .collection('messages')
              .orderBy('timestamp', descending: true)
              .limit(5)
              .get());

      final messageSnaps = await Future.wait(messageFutures);

      for (var messagesSnap in messageSnaps) {
        if (messagesSnap.docs.length >= 2) {
          for (int i = 0; i < messagesSnap.docs.length - 1; i++) {
            var msg1 = messagesSnap.docs[i].data();
            var msg2 = messagesSnap.docs[i + 1].data();
            if (msg1['senderId'] == uid && msg2['senderId'] != uid) {
              if (msg1['timestamp'] != null && msg2['timestamp'] != null) {
                DateTime t1 = (msg1['timestamp'] as Timestamp).toDate();
                DateTime t2 = (msg2['timestamp'] as Timestamp).toDate();
                totalReplyDeltaMins += t1.difference(t2).inMinutes.abs();
                replyCount++;
              }
            }
          }
        }
      }

      String calculatedReplyTime = "< 1h";
      if (replyCount > 0) {
        int avgMins = totalReplyDeltaMins ~/ replyCount;
        if (avgMins < 60) {
          calculatedReplyTime = "${avgMins}m";
        } else {
          calculatedReplyTime = "${avgMins ~/ 60}h ${avgMins % 60}m";
        }
      }

      // --- ASSEMBLE PORTFOLIO DATA (Locally calculating statuses from API properties) ---
      Map<String, int> statuses = {'active': 0, 'sold': 0, 'rented': 0, 'draft': 0};
      
      for (var prop in properties) {
        String s = prop.status.toLowerCase();
        if (s == 'available' || s == 'published') s = 'active';
        if (s == 'rented_out') s = 'rented';
        if (statuses.containsKey(s)) statuses[s] = statuses[s]! + 1;
      }

      // Map API Chart Data
      List<FlSpot> spots = [];
      if (apiData != null && apiData['viewsTimeline'] != null) {
        List timeline = apiData['viewsTimeline'];
        for (int i = 0; i < timeline.length; i++) {
          spots.add(FlSpot(i.toDouble(), (timeline[i]['views'] as num).toDouble()));
        }
      } else {
        spots.add(const FlSpot(0, 0));
      }

      // Map API Type Data
      Map<String, int> typesMap = {};
      if (apiData != null && apiData['typeDistribution'] != null) {
        for (var t in apiData['typeDistribution']) {
          typesMap[t['name'].toString()] = (t['value'] as num).toInt();
        }
      }

      // Map API City Data
      Map<String, int> citiesMap = {};
      if (apiData != null && apiData['cityData'] != null) {
        for (var c in apiData['cityData']) {
          citiesMap[c['name'].toString()] = (c['value'] as num).toInt();
        }
      }

      // Map Top Properties from API
      List<Map<String, dynamic>> topAssetsList = [];
      if (apiData != null && apiData['topProperties'] != null) {
        List topProps = apiData['topProperties'];
        for (var tp in topProps) {
          topAssetsList.add({
            'id': tp['id'] ?? tp['_id'],
            'name': tp['title'] ?? 'Listing',
            'views': tp['views'] ?? 0,
            'price': tp['price'] ?? 0,
            'image': (tp['images'] != null && tp['images'].isNotEmpty) ? tp['images'][0] : null,
          });
        }
      }

      if (mounted) {
        setState(() {
          _totalViews = apiData?['totalViews'] ?? 0;
          _totalLeads = apiData?['totalLeads'] ?? 0;
          _totalTours = apiData?['tourRequests'] ?? 0;
          _activePipelineValue = (apiData?['pipelineValue'] as num?)?.toDouble() ?? 0.0;
          _statusCounts = statuses;
          _dynamicChartSpots = spots;
          _typeDistribution = typesMap; // ✅ RESTORED
          _citySummary = citiesMap; // ✅ RESTORED
          _topAssets = topAssetsList;
          // ✅ FIX: Use reviewCount from the new API logic instead of the old Firestore snapshot
          _averageRating = reviewCount == 0
              ? "No Reviews"
              : "${calculatedRating.toStringAsFixed(1)} ★";
          _avgReplyTime = calculatedReplyTime;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    // ✅ SYNC DIRECTLY WITH PROVIDER (BUG FIX)
    final bool isPro = context.watch<SubscriptionProvider>().isPro;

    if (_isLoading) {
      return const Scaffold(
          backgroundColor: Color(0xFFF8FAFC),
          body: Center(
              child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                  color: Color(0xFF2563EB), strokeWidth: 3),
              SizedBox(height: 16),
              Text("Synthesizing Data...",
                  style: TextStyle(
                      color: Colors.grey, fontWeight: FontWeight.bold))
            ],
          )));
    }

    double convRate = _totalViews > 0 ? (_totalLeads / _totalViews) * 100 : 0.0;
    if (convRate > 100) convRate = 100.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(context.tr('intelligence_hub') ?? "Intelligence Hub",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                color: const Color(0xFF1E293B),
                fontSize: 22)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1E293B),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ]),
            child: IconButton(
                onPressed: _fetchDeepAnalytics,
                icon: const Icon(Icons.sync_rounded,
                    color: Color(0xFF2563EB), size: 20)),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. PROJECTED PIPELINE (REAL DATA)
            _buildPipelineCard(),
            const SizedBox(height: 32),

            // 2. TOTAL REACH (MODERN CARDS)
            _buildSectionHeader(context.tr('core_business_footprint') ??
                "CORE BUSINESS FOOTPRINT"),
            const SizedBox(height: 16),
            Row(children: [
              _buildModernMetricCard(
                  context.tr('total_reach') ?? "Total Reach",
                  "$_totalViews",
                  Icons.visibility_rounded,
                  const Color(0xFF2563EB),
                  const Color(0xFFDBEAFE)),
              const SizedBox(width: 16),
              _buildModernMetricCard(
                  context.tr('active_leads') ?? "Active Leads",
                  "$_totalLeads",
                  Icons.bolt_rounded,
                  const Color(0xFFF59E0B),
                  const Color(0xFFFEF3C7)),
            ]),
            const SizedBox(height: 32),

            // 3. INVENTORY HEALTH GRID
            _buildSectionHeader(
                context.tr('inventory_lifecycle') ?? "INVENTORY LIFECYCLE"),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 2.0,
              children: [
                _buildStatusGlassCard(context.tr('active') ?? "Active",
                    "${_statusCounts['active']}", const Color(0xFF2563EB)),
                _buildStatusGlassCard(context.tr('sold') ?? "Sold",
                    "${_statusCounts['sold']}", const Color(0xFF10B981)),
                _buildStatusGlassCard(context.tr('rented') ?? "Rented",
                    "${_statusCounts['rented']}", const Color(0xFF8B5CF6)),
                _buildStatusGlassCard(context.tr('drafts') ?? "Drafts",
                    "${_statusCounts['draft']}", const Color(0xFF64748B)),
              ],
            ),
            const SizedBox(height: 32),

            // 4. PERFORMANCE TRENDS (PRO GATED)
            _buildSectionHeader(
                context.tr('performance_velocity') ?? "PERFORMANCE VELOCITY"),
            const SizedBox(height: 16),
            _buildGatedSection(
                isPro: isPro, height: 250, child: _buildGradientLineChart()),
            const SizedBox(height: 32),

            // 5. AGENT EFFICIENCY (PRO GATED)
            _buildSectionHeader(context.tr('operational_performance') ??
                "OPERATIONAL PERFORMANCE"),
            const SizedBox(height: 16),
            _buildGatedSection(
                isPro: isPro, height: 120, child: _buildEfficiencyMetrics()),
            const SizedBox(height: 32),

            // 6. MVP ASSETS
            _buildSectionHeader(
                context.tr('top_assets') ?? "TOP ASSETS BY ENGAGEMENT"),
            const SizedBox(height: 16),
            ..._topAssets
                .map((a) => _buildSleekAssetTile(
                    a['name'], a['views'], a['price'], a['image']))
                .toList(),
            if (_topAssets.isEmpty) _buildEmptyState("No assets analyzed yet."),
            const SizedBox(height: 32),

            // 7. CONVERSION FUNNEL
            _buildSectionHeader(
                context.tr('acquisition_funnel') ?? "ACQUISITION FUNNEL"),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ]),
              child: Column(
                children: [
                  _buildModernFunnelRow(
                      context.tr('property_views') ?? "Property Views",
                      "100%",
                      const Color(0xFFDBEAFE),
                      const Color(0xFF2563EB)),
                  _buildModernFunnelRow(
                      context.tr('inquiry_leads') ?? "Inquiry Leads",
                      "${convRate.toStringAsFixed(1)}%",
                      const Color(0xFFBFDBFE),
                      const Color(0xFF3B82F6)),
                  _buildModernFunnelRow(
                      context.tr('tour_closures') ?? "Tour Closures",
                      "${((_totalTours / (_totalLeads > 0 ? _totalLeads : 1) * 100).clamp(0, 100)).toStringAsFixed(1)}%",
                      const Color(0xFF93C5FD),
                      const Color(0xFF1D4ED8),
                      isLast: true),
                ],
              ),
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SUPER MODERN UI BUILDERS
  // ===========================================================================

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(title.toUpperCase(),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF64748B),
                letterSpacing: 1.2)),
      ],
    );
  }

  Widget _buildPipelineCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF0F172A).withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.account_balance_wallet_rounded,
                      color: Colors.white, size: 20)),
              const SizedBox(width: 12),
              Text(context.tr('estimated_pipeline') ?? "ACTIVE PIPELINE VALUE",
                  style: GoogleFonts.plusJakartaSans(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0)),
            ],
          ),
          const SizedBox(height: 20),
          Text("\$${NumberFormat.compact().format(_activePipelineValue)}",
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1)),
          const SizedBox(height: 8),
          Text("Based on total value of 'Active' properties.",
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildModernMetricCard(String title, String value, IconData icon,
      Color iconColor, Color bgColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 15,
                  offset: const Offset(0, 5))
            ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: bgColor, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, color: iconColor, size: 24)),
            const SizedBox(height: 20),
            Text(value,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E293B))),
            const SizedBox(height: 4),
            Text(title,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusGlassCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.2), width: 1.5),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(value,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF1E293B))),
              CircleAvatar(radius: 4, backgroundColor: color),
            ],
          ),
          const SizedBox(height: 4),
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _buildGradientLineChart() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 24, 24, 16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ]),
      child: LineChart(LineChartData(
        gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 10,
            getDrawingHorizontalLine: (value) =>
                FlLine(color: Colors.grey.withOpacity(0.1), strokeWidth: 1)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final now = DateTime.now();
                final targetMonth =
                    DateTime(now.year, now.month - (5 - value.toInt()), 1);
                final monthNames = [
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
                return Padding(
                  padding: const EdgeInsets.only(top: 10.0),
                  child: Text(monthNames[targetMonth.month - 1],
                      style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF94A3B8),
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
              spots: _dynamicChartSpots.isEmpty
                  ? [const FlSpot(0, 0)]
                  : _dynamicChartSpots,
              isCurved: true,
              color: const Color(0xFF2563EB),
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(colors: [
                  const Color(0xFF2563EB).withOpacity(0.3),
                  const Color(0xFF2563EB).withOpacity(0.0)
                ], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              ))
        ],
      )),
    );
  }

  Widget _buildEfficiencyMetrics() {
    int totalClosed =
        (_statusCounts['sold'] ?? 0) + (_statusCounts['rented'] ?? 0);
    int totalActive = _statusCounts['active'] ?? 0;
    int totalListings = totalClosed + totalActive;
    String realCloseRate = totalListings > 0
        ? "${((totalClosed / totalListings) * 100).toStringAsFixed(0)}%"
        : "0%";

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ]),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _buildEffValue(context.tr('avg_reply') ?? "Response", _avgReplyTime,
            Icons.timer_rounded, Colors.orange),
        Container(width: 1, height: 40, color: Colors.grey.withOpacity(0.2)),
        _buildEffValue(context.tr('close_rate') ?? "Close Rate", realCloseRate,
            Icons.trending_up_rounded, Colors.green),
        Container(width: 1, height: 40, color: Colors.grey.withOpacity(0.2)),
        _buildEffValue(context.tr('rating') ?? "Avg Rating", _averageRating,
            Icons.star_rounded, Colors.amber),
      ]),
    );
  }

  Widget _buildEffValue(
      String label, String value, IconData icon, Color color) {
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(value,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1E293B))),
        ],
      ),
      const SizedBox(height: 6),
      Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.bold)),
    ]);
  }

  Widget _buildSleekAssetTile(String name, int views, num price, String? img) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: img != null
                ? CachedNetworkImage(
                    imageUrl: img, width: 70, height: 70, fit: BoxFit.cover)
                : Container(
                    width: 70,
                    height: 70,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(Icons.home_work_rounded,
                        color: Colors.grey)),
          ),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text("\$${NumberFormat.compact().format(price)}",
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: const Color(0xFF10B981))),
            ],
          )),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department_rounded,
                    color: Color(0xFFF59E0B), size: 14),
                const SizedBox(width: 4),
                Text("$views",
                    style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFFD97706),
                        fontWeight: FontWeight.w900,
                        fontSize: 13)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildModernFunnelRow(
      String label, String percent, Color trackColor, Color progressColor,
      {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B))),
          Text(percent,
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900, color: progressColor)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              value: double.tryParse(percent.replaceAll('%', ''))! / 100,
              color: progressColor,
              minHeight: 12,
              backgroundColor: trackColor,
            )),
      ]),
    );
  }

  Widget _buildGatedSection(
      {required bool isPro, required Widget child, required double height}) {
    if (isPro) {
      return SizedBox(height: height, width: double.infinity, child: child);
    }
    return Stack(children: [
      SizedBox(height: height, width: double.infinity, child: child),
      Positioned.fill(
          child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                      color: Colors.white.withOpacity(0.4),
                      child: Center(
                          child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5))
                            ]),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_rounded,
                                color: Color(0xFF2563EB), size: 20),
                            const SizedBox(width: 8),
                            Text(
                                context.tr('pro_feature') ??
                                    "PRO METRIC LOCKED",
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF2563EB),
                                    fontSize: 12,
                                    letterSpacing: 1.0)),
                          ],
                        ),
                      ))))))
    ]);
  }

  Widget _buildEmptyState(String msg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: Colors.grey.withOpacity(0.2), style: BorderStyle.solid)),
      child: Column(
        children: [
          const Icon(Icons.analytics_outlined,
              size: 48, color: Color(0xFFCBD5E1)),
          const SizedBox(height: 16),
          Text(msg,
              style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF94A3B8), fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

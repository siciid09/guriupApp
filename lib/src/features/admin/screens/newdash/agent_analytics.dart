import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/core/language_provider.dart'; // ✅ ADDED TRANSLATION PROVIDER
import 'package:guriup/src/features/admin/screens/plans.dart';

class AgentAnalyticsScreen extends StatefulWidget {
  final bool isHotel;
  const AgentAnalyticsScreen({super.key, this.isHotel = false});

  @override
  State<AgentAnalyticsScreen> createState() => _AgentAnalyticsScreenState();
}

class _AgentAnalyticsScreenState extends State<AgentAnalyticsScreen> {
  final User? currentUser = FirebaseAuth.instance.currentUser;
  bool _isLoading = true;
  String _userPlan = 'free';

  // --- DYNAMIC DATA STORE (100% REAL) ---
  int _totalViews = 0;
  int _totalLeads = 0;
  int _totalTours = 0;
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

  // ✅ NEW: Dynamic state for live calculated metrics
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
      final uid = currentUser!.uid;

      // 1. Fetch Plan Status
      var userDoc =
          await FirebaseFirestore.instance.collection('agents').doc(uid).get();
      if (!userDoc.exists) {
        userDoc =
            await FirebaseFirestore.instance.collection('users').doc(uid).get();
      }
      final String plan =
          (userDoc.data()?['planTier'] ?? 'free').toString().toLowerCase();

      // 2. Fetch All Properties
      final propSnap = await FirebaseFirestore.instance
          .collection('property')
          .where('agentId', isEqualTo: uid)
          .get();

      if (!mounted) return;

      final sixMonthsAgo = Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 180)));

      // 3. REAL-TIME ANALYTICS PULL (Aligns perfectly with Web)
      final analyticsSnap = await FirebaseFirestore.instance
          .collection('analytics_views')
          .where('agentId', isEqualTo: uid)
          .where('timestamp', isGreaterThanOrEqualTo: sixMonthsAgo)
          .get();

      if (!mounted) return;

      int realViews = 0;
      int realLeads = 0;
      Map<String, int> propertyViewCounts = {};
      Map<int, int> viewsByMonth = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0};

      // Process Analytics Events
      for (var doc in analyticsSnap.docs) {
        final data = doc.data();
        final type = data['type'] as String?;
        final timestamp = data['timestamp'] as Timestamp?;
        final listingId = data['listingId'] as String?;

        if (type == 'view_property') {
          realViews++;

          // Map views to specific properties for the Top Assets list
          if (listingId != null) {
            propertyViewCounts[listingId] =
                (propertyViewCounts[listingId] ?? 0) + 1;
          }

          // Chart Data Logic: Map actual view events to the correct month index
          if (timestamp != null) {
            DateTime date = timestamp.toDate();
            DateTime now = DateTime.now();
            int monthDiff =
                (now.year - date.year) * 12 + now.month - date.month;
            if (monthDiff >= 0 && monthDiff <= 5) {
              int index =
                  5 - monthDiff; // 5 is current month, 0 is 5 months ago
              viewsByMonth[index] = (viewsByMonth[index] ?? 0) + 1;
            }
          }
        } else if (type != null && type.startsWith('click_')) {
          // Captures click_whatsapp, click_call, click_chat for active leads
          realLeads++;
        }
      }

      // 4. Fetch Real Tour Requests
      final reqCountSnap = await FirebaseFirestore.instance
          .collection('tour_requests')
          .where('agentId', isEqualTo: uid)
          .count()
          .get();

      // 5. Fetch Real Reviews for Average Rating
      final reviewsSnap = await FirebaseFirestore.instance
          .collection('reviews')
          .where('agentId', isEqualTo: uid)
          .limit(50)
          .get();

      if (!mounted) return;

      double calculatedRating = 0.0;
      if (reviewsSnap.docs.isNotEmpty) {
        double sum = 0;
        for (var doc in reviewsSnap.docs) {
          sum += (doc.data()['rating'] as num?)?.toDouble() ?? 0.0;
        }
        calculatedRating = sum / reviewsSnap.docs.length;
      }

      // 6. Calculate Real Average Reply Time
      final recentChatsSnap = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: uid)
          .orderBy('lastMessageTimestamp', descending: true)
          .limit(10)
          .get();

      int totalReplyDeltaMins = 0;
      int replyCount = 0;

      // ✅ FIX: Parallel Batch Call to eliminate N+1 sequential read bottleneck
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

      // --- ASSEMBLE PORTFOLIO DATA ---
      List<FlSpot> spots = [];
      Map<String, int> statuses = {
        'active': 0,
        'sold': 0,
        'rented': 0,
        'draft': 0
      };
      Map<String, int> types = {};
      Map<String, int> cities = {};
      List<Map<String, dynamic>> allProps = [];

      for (var doc in propSnap.docs) {
        var data = doc.data();

        // Inject LIVE views from our analytics map instead of static DB field
        int listingViews = propertyViewCounts[doc.id] ?? 0;

        // Status Normalization
        String s = (data['status'] ?? 'active').toString().toLowerCase();
        if (s == 'available' || s == 'published') s = 'active';
        if (s == 'rented_out') s = 'rented';
        if (statuses.containsKey(s)) statuses[s] = statuses[s]! + 1;

        // Categorization
        String type = data['propertyType'] ?? 'Other';
        types[type] = (types[type] ?? 0) + 1;
        String city = data['location']?['city'] ?? "Other";
        cities[city] = (cities[city] ?? 0) + 1;

        allProps.add({
          'id': doc.id,
          'name': data['title'] ?? 'Listing',
          'views': listingViews,
          // ✅ FIX: Safe unwrapping to prevent StateError crash
          'image':
              (data['images'] is List && (data['images'] as List).isNotEmpty)
                  ? (data['images'] as List).first
                  : null,
        });
      }

      allProps.sort((a, b) => b['views'].compareTo(a['views']));

      // Generate accurate FlSpots for the graph
      for (int i = 0; i <= 5; i++) {
        spots.add(FlSpot(i.toDouble(), (viewsByMonth[i] ?? 0).toDouble()));
      }

      if (mounted) {
        setState(() {
          _userPlan = plan;
          _totalViews = realViews; // Bound to analytics tracking
          _totalLeads = realLeads; // Bound to click events tracking
          _totalTours = reqCountSnap.count ?? 0;
          _statusCounts = statuses;
          _typeDistribution = types;
          _citySummary = cities;
          _dynamicChartSpots = spots;
          _topAssets = allProps.take(4).toList();
          _averageRating = reviewsSnap.docs.isEmpty
              ? "No Reviews"
              : "${calculatedRating.toStringAsFixed(1)} ★";
          _avgReplyTime = calculatedReplyTime;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ Unified central brain gatekeeper
  bool get _isPro => PlanConfig.isPro(PlanConfig.parseTier(_userPlan));

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB))));
    }

    double convRate = _totalViews > 0 ? (_totalLeads / _totalViews) * 100 : 0.0;
    if (convRate > 100) convRate = 100.0; // Cap at 100% to prevent UI breakage

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(context.tr('intelligence_hub') ?? "Intelligence Hub",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800,
                color: Colors.black,
                fontSize: 22)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          IconButton(
              onPressed: _fetchDeepAnalytics,
              icon: const Icon(Icons.sync_rounded, color: Colors.blue))
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOTAL REACH (CARD)
            _buildStatTitle(context.tr('core_business_footprint') ??
                "CORE BUSINESS FOOTPRINT"),
            const SizedBox(height: 16),
            Row(children: [
              _buildMetricCard(context.tr('total_reach') ?? "Total Reach",
                  "$_totalViews", Icons.visibility, Colors.blue),
              const SizedBox(width: 12),
              _buildMetricCard(context.tr('active_leads') ?? "Active Leads",
                  "$_totalLeads", Icons.bolt, Colors.orange),
            ]),
            const SizedBox(height: 32),

            // 2. INVENTORY HEALTH GRID
            _buildStatTitle(
                context.tr('inventory_lifecycle') ?? "INVENTORY LIFECYCLE"),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.8,
              children: [
                _buildMiniStat(context.tr('sold') ?? "Sold",
                    "${_statusCounts['sold']}", Colors.green),
                _buildMiniStat(context.tr('rented') ?? "Rented",
                    "${_statusCounts['rented']}", Colors.purple),
                _buildMiniStat(context.tr('active') ?? "Active",
                    "${_statusCounts['active']}", Colors.blue),
                _buildMiniStat(context.tr('drafts') ?? "Drafts",
                    "${_statusCounts['draft']}", Colors.grey),
              ],
            ),
            const SizedBox(height: 32),

            // 3. PERFORMANCE TRENDS (PRO GATED)
            _buildStatTitle(
                context.tr('performance_velocity') ?? "PERFORMANCE VELOCITY"),
            const SizedBox(height: 16),
            _buildGatedSection(height: 220, child: _buildLineChart()),
            const SizedBox(height: 32),

            // 4. PORTFOLIO MIX (TYPE)
            _buildStatTitle(
                context.tr('portfolio_categories') ?? "PORTFOLIO CATEGORIES"),
            const SizedBox(height: 16),
            ..._typeDistribution.entries
                .map((e) => _buildTypeRow(e.key, e.value))
                .toList(),
            const SizedBox(height: 32),

            // 5. MVP ASSETS
            _buildStatTitle(
                context.tr('top_assets') ?? "TOP ASSETS BY ENGAGEMENT"),
            const SizedBox(height: 16),
            ..._topAssets
                .map((a) => _buildAssetTile(a['name'], a['views'], a['image']))
                .toList(),
            const SizedBox(height: 32),

            // 6. CONVERSION FUNNEL
            _buildStatTitle(
                context.tr('acquisition_funnel') ?? "ACQUISITION FUNNEL"),
            const SizedBox(height: 16),
            _buildFunnelRow(context.tr('property_views') ?? "Property Views",
                "100%", Colors.blue[100]!),
            _buildFunnelRow(context.tr('inquiry_leads') ?? "Inquiry Leads",
                "${convRate.toStringAsFixed(1)}%", Colors.blue[400]!),
            _buildFunnelRow(
                context.tr('tour_closures') ?? "Tour Closures",
                "${((_totalTours / (_totalLeads > 0 ? _totalLeads : 1) * 100).clamp(0, 100)).toStringAsFixed(1)}%",
                Colors.blue[800]!),
            const SizedBox(height: 32),

            // 7. REGIONAL REACH
            _buildStatTitle(
                context.tr('market_reach') ?? "MARKET REACH (CITIES)"),
            const SizedBox(height: 16),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _citySummary.entries
                    .map((e) => _buildCityChip(e.key, e.value))
                    .toList()),
            const SizedBox(height: 32),

            // 8. PROJECTED PIPELINE
            _buildStatTitle(
                context.tr('estimated_pipeline') ?? "ESTIMATED PIPELINE VALUE"),
            const SizedBox(height: 16),
            _buildPipelineCard(),
            const SizedBox(height: 32),

            // 9. AGENT EFFICIENCY (PRO GATED)
            _buildStatTitle(context.tr('operational_performance') ??
                "OPERATIONAL PERFORMANCE"),
            const SizedBox(height: 16),
            _buildGatedSection(height: 100, child: _buildEfficiencyMetrics()),
            const SizedBox(height: 32),

            // 10. AI INSIGHTS
            _buildStatTitle(
                context.tr('smart_recommendations') ?? "SMART RECOMMENDATIONS"),
            const SizedBox(height: 16),
            _buildAdvisorTip(context.tr('ai_tip_data') ??
                "Gather more lead data to unlock localized AI insights."),
            _buildAdvisorTip(context.tr('ai_tip_response') ??
                "Respond to inquiries within 30 minutes to boost conversion rates."),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  // --- UI BUILDING BLOCKS ---

  Widget _buildStatTitle(String t) => Text(t,
      style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF94A3B8),
          letterSpacing: 1.2));

  Widget _buildMetricCard(String t, String v, IconData i, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFF1F5F9))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, color: c, size: 28),
            const SizedBox(height: 16),
            Text(v,
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            Text(t,
                style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontWeight: FontWeight.bold)),
          ]),
        ),
      );

  Widget _buildMiniStat(String l, String v, Color c) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: c.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(v,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
              Text(l,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black54)),
            ]),
      );

  Widget _buildGatedSection({required Widget child, required double height}) {
    if (_isPro) {
      return SizedBox(height: height, width: double.infinity, child: child);
    }
    return Stack(children: [
      SizedBox(height: height, width: double.infinity, child: child),
      Positioned.fill(
          child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                      color: Colors.white.withOpacity(0.2),
                      child: Center(
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                            const Icon(Icons.lock_rounded,
                                color: Colors.blue, size: 32),
                            const SizedBox(height: 8),
                            Text(context.tr('pro_feature') ?? "PRO FEATURE",
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: Colors.blue,
                                    fontSize: 12))
                          ]))))))
    ]);
  }

  Widget _buildLineChart() => Container(
        padding: const EdgeInsets.only(right: 20, top: 10),
        child: LineChart(LineChartData(
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            show: true,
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
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      monthNames[targetMonth.month - 1],
                      style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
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
                color: Colors.blue,
                barWidth: 5,
                belowBarData: BarAreaData(
                    show: true, color: Colors.blue.withOpacity(0.1)))
          ],
        )),
      );

  Widget _buildTypeRow(String name, int val) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9))),
        child: Row(children: [
          const Icon(Icons.folder_copy_rounded, color: Colors.blue, size: 20),
          const SizedBox(width: 16),
          Text(name,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const Spacer(),
          Text("$val",
              style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Colors.blue,
                  fontSize: 16))
        ]),
      );

  Widget _buildAssetTile(String t, int v, String? img) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: img != null
                  ? CachedNetworkImage(
                      imageUrl: img, width: 55, height: 55, fit: BoxFit.cover)
                  : Container(width: 55, height: 55, color: Colors.grey[200])),
          const SizedBox(width: 16),
          Expanded(
              child: Text(t,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)),
          Text("$v ${context.tr('views') ?? 'views'}",
              style: const TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.w900,
                  fontSize: 13)),
        ]),
      );

  Widget _buildFunnelRow(String l, String p, Color c) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(l,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            Text(p,
                style: const TextStyle(
                    fontWeight: FontWeight.w900, color: Colors.blue))
          ]),
          const SizedBox(height: 8),
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                  value: double.tryParse(p.replaceAll('%', ''))! / 100,
                  color: c,
                  minHeight: 12,
                  backgroundColor: const Color(0xFFF1F5F9))),
        ]),
      );

  Widget _buildCityChip(String c, int v) => Chip(
      label: Text("$c ($v)"),
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFFF1F5F9)),
      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12));

  Widget _buildPipelineCard() => Container(
        padding: const EdgeInsets.all(28),
        width: double.infinity,
        decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(28)),
        child: Column(children: [
          Text(
              context.tr('potential_pipeline_value') ??
                  "Potential Pipeline Value",
              style: const TextStyle(color: Colors.white60, fontSize: 14)),
          const SizedBox(height: 8),
          // Removed the fake * 500 multiplier. Now accurately reflects actual data.
          // If this card is meant to show Leads, it will just show the number.
          Text("${NumberFormat.compact().format(_totalLeads)}",
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w900)),
        ]),
      );

  Widget _buildEfficiencyMetrics() {
    // Dynamically calculate the real close rate based on actual property data
    int totalClosed =
        (_statusCounts['sold'] ?? 0) + (_statusCounts['rented'] ?? 0);
    int totalActive = _statusCounts['active'] ?? 0;
    int totalListings = totalClosed + totalActive;

    String realCloseRate = totalListings > 0
        ? "${((totalClosed / totalListings) * 100).toStringAsFixed(0)}%"
        : "0%";

    return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      // ✅ Now using live calculated chat deltas
      _buildEffValue(context.tr('avg_reply') ?? "Avg Reply", _avgReplyTime),

      // Real calculated close rate
      _buildEffValue(context.tr('close_rate') ?? "Close Rate", realCloseRate),

      // ✅ Now using live aggregated reviews
      _buildEffValue(context.tr('rating') ?? "Rating", _averageRating),
    ]);
  }

  Widget _buildEffValue(String l, String v) =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(v,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        Text(l,
            style: const TextStyle(
                fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold))
      ]);

  Widget _buildAdvisorTip(String tip) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lightbulb_circle, color: Colors.amber, size: 20),
          const SizedBox(width: 12),
          Expanded(
              child: Text(tip,
                  style: const TextStyle(
                      fontSize: 13, color: Colors.black87, height: 1.4))),
        ]),
      );
}

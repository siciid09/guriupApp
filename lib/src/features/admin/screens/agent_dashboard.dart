import 'dart:io';
import 'dart:ui';
///mport 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:guriup/src/features/admin/screens/agent_analytics.dart';
import 'package:guriup/src/features/admin/screens/newdash/edit_agent_profile_screen.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/admin/screens/tenantman.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';

// --- PROJECT IMPORTS ---
import 'package:guriup/src/core/language_provider.dart'; // ✅ ADDED TRANSLATION PROVIDER
import 'package:guriup/src/features/admin/screens/agent_property_management.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
//import 'package:guriup/src/features/subscription/subscription_screen.dart';

class AgentDashboardScreen extends StatefulWidget {
  const AgentDashboardScreen({super.key});

  @override
  State<AgentDashboardScreen> createState() => _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends State<AgentDashboardScreen> {
  int _selectedIndex = 0;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  // --- AGENT STATE & DYNAMIC DATA ---
  bool _isLoading = true;
  Map<String, dynamic>? _agentData;
  String _logFilter = 'Newest';

  // Real-time Aggregates (100% Dynamic Stats)
  int _activeListings = 0;
  int _totalViews = 0;
  int _totalLeads = 0;
  int _totalRequests = 0;
  List<FlSpot> _dynamicChartSpots = [];
  Map<String, int> _citySummary = {};

  // Profile Controllers
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchCompleteAgentData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _phoneCtrl.dispose();
    _whatsappCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  // ===========================================================================
  // DATA CORE: 100% DYNAMIC FETCHING
  // ===========================================================================
  Map<String, int> _statusCount = {
    'sold': 0,
    'rented': 0,
    'active': 0,
    'draft': 0
  };
  Map<String, int> _typeCount = {};
  List<Map<String, dynamic>> _topAssets = [];

  Future<void> _fetchCompleteAgentData() async {
    if (currentUser == null) return;
    try {
      // 1. FETCH FROM SUPABASE API (Agent + Analytics + Properties)
      final agentData = await ApiService.getAgent(currentUser!.uid);
      final analyticsData = await ApiService.getAgentAnalytics(currentUser!.uid);
      final properties = await ApiService.getProperties(agentId: currentUser!.uid, limit: 100);

      Map<String, dynamic> mergedData = agentData ?? {};

      // 2. KEEP CHATS ON FIREBASE AS REQUESTED
      final chatCountSnap = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: currentUser!.uid)
          .count()
          .get();
          
      // 3. MAP API ANALYTICS
      int realViews = analyticsData?['totalViews'] ?? 0;
      int realTours = analyticsData?['tourRequests'] ?? 0;
      
      List<FlSpot> spots = [];
      if (analyticsData != null && analyticsData['viewsTimeline'] != null) {
        List timeline = analyticsData['viewsTimeline'];
        for (int i = 0; i < timeline.length; i++) {
          spots.add(FlSpot(i.toDouble(), (timeline[i]['views'] as num).toDouble()));
        }
      } else {
        spots.add(const FlSpot(0, 0));
      }

      Map<String, int> statuses = {'sold': 0, 'rented': 0, 'active': 0, 'draft': 0};
      for (var prop in properties) {
        String s = prop.status.toLowerCase();
        if (s == 'available' || s == 'published') s = 'active';
        if (s == 'rented_out') s = 'rented';
        if (statuses.containsKey(s)) statuses[s] = statuses[s]! + 1;
      }

      List<Map<String, dynamic>> topAssetsList = [];
      if (analyticsData != null && analyticsData['topProperties'] != null) {
        List topProps = analyticsData['topProperties'];
        for (var tp in topProps) {
          topAssetsList.add({
            'name': tp['title'] ?? 'Listing',
            'views': tp['views'] ?? 0,
            'image': (tp['images'] != null && tp['images'].isNotEmpty) ? tp['images'][0] : null,
          });
        }
      }

      if (mounted) {
        setState(() {
          _agentData = mergedData;
          _activeListings = properties.length;
          _totalViews = realViews;
          _totalLeads = chatCountSnap.count ?? 0; // Powered by Firebase
          _totalRequests = realTours;
          _dynamicChartSpots = spots;
          _statusCount = statuses;
          _topAssets = topAssetsList.take(3).toList();

          _nameCtrl.text = _agentData?['name'] ?? _nameCtrl.text;
          _bioCtrl.text = _agentData?['bio'] ?? _bioCtrl.text;
          _phoneCtrl.text = _agentData?['phone'] ?? _phoneCtrl.text;
          _whatsappCtrl.text = _agentData?['whatsapp'] ?? _whatsappCtrl.text;
          _addressCtrl.text = _agentData?['address'] ?? _addressCtrl.text;
          _cityCtrl.text = _agentData?['city'] ?? _cityCtrl.text;

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ DYNAMIC GETTERS: Safe to use anywhere in the class without throwing errors
  bool get _isPro => context.read<SubscriptionProvider>().isPro;
  String get _userPlan => context.read<SubscriptionProvider>().currentTier.name;

  @override
  Widget build(BuildContext context) {
    // ✅ REAL-TIME UI SYNC: Forces the dashboard to rebuild the millisecond a plan changes
    context.watch<SubscriptionProvider>();

    if (_isLoading) {
      return const Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB))));
    }

    final List<Widget> pages = [
      _buildOverviewTab(), // Index 0
      const AgentPropertyManagementScreen(), // Index 1
      _buildLogsTab(), // Index 2
      _buildInboxTab(), // Index 3
      const AgentAnalyticsScreen(), // Index 4
      const TenantManagementScreen(), // Index 5
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: _buildModernNav(),
    );
  }

  Widget _buildModernNav() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (i) => setState(() => _selectedIndex = i),
      type: BottomNavigationBarType.fixed,
      selectedItemColor: const Color(0xFF2563EB),
      unselectedItemColor: const Color(0xFF94A3B8),
      items: [
        // ✅ REMOVED CONST FOR TRANSLATIONS
        BottomNavigationBarItem(
            icon: const Icon(Icons.grid_view_rounded),
            label: context.tr('dash') ?? "Dash"),
        BottomNavigationBarItem(
            icon: const Icon(Icons.home_work_rounded),
            label: context.tr('assets') ?? "Assets"),
        BottomNavigationBarItem(
            icon: const Icon(Icons.event_note_rounded),
            label: context.tr('logs') ?? "Logs"),
        BottomNavigationBarItem(
            icon: const Icon(Icons.forum_rounded),
            label: context.tr('inbox') ?? "Inbox"),
        BottomNavigationBarItem(
            icon: const Icon(Icons.analytics_rounded),
            label: context.tr('stats') ?? "Stats"),
        BottomNavigationBarItem(
            icon: const Icon(Icons.people_alt_rounded), label: "Tenants"),
      ],
    );
  }

  // ===========================================================================
  // 1. OVERVIEW TAB
  // ===========================================================================
  Widget _buildOverviewTab() {
    final String agentName = _agentData?['name'] ?? "Agent";
    return CustomScrollView(
      slivers: [
        _buildSliverDashboardHeader(agentName),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionLabel(
                    context.tr('command_center') ?? "COMMAND CENTER"),
                const SizedBox(height: 16),
                Row(children: [
                  _buildQuickStat(
                      context.tr('total_views') ?? "Total Views",
                      "$_totalViews",
                      Icons.visibility_rounded,
                      const Color(0xFF3B82F6)),
                  const SizedBox(width: 12),
                  _buildQuickStat(
                      context.tr('leads') ?? "Leads",
                      "$_totalLeads",
                      Icons.bolt_rounded,
                      const Color(0xFFF59E0B)),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  _buildQuickStat(
                      context.tr('active_assets') ?? "Active Assets",
                      "$_activeListings",
                      Icons.home_work_rounded,
                      const Color(0xFF10B981)),
                  const SizedBox(width: 12),
                  _buildQuickStat(
                      context.tr('tour_requests') ?? "Tour Requests",
                      "$_totalRequests",
                      Icons.calendar_month_rounded,
                      const Color(0xFF6366F1)),
                ]),
                const SizedBox(height: 24),
                !_isPro ? _buildBoostCard() : _buildActivePlanCard(),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSectionLabel(
                        context.tr('recent_activity') ?? "RECENT ACTIVITY"),
                    TextButton(
                      onPressed: () => setState(() => _selectedIndex = 2),
                      child: Text(context.tr('view_all') ?? "View All",
                          style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF2563EB),
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                _buildMiniLogList(),
              ],
            ),
          ),
        )
      ],
    );
  }

  Widget _buildSliverDashboardHeader(String name) {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      elevation: 0,
      backgroundColor: Colors.white,
      actions: [
        // ✅ ADDED: Super Modern Edit Profile Card Button
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 20),
            child: GestureDetector(
              onTap: () {
                if (_agentData != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          EditAgentProfileScreen(agentData: _agentData!),
                    ),
                  ).then((_) =>
                      _fetchCompleteAgentData()); // Instantly refresh data when returning
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                  border:
                      Border.all(color: const Color(0xFFF1F5F9), width: 1.5),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.edit_rounded,
                          color: Color(0xFF2563EB), size: 14),
                    ),
                    const SizedBox(width: 8),
                    Text("Edit Profile",
                        style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF1E293B),
                            fontWeight: FontWeight.w900,
                            fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: false,
        titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('virtual_office') ?? "VIRTUAL OFFICE",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF94A3B8),
                    letterSpacing: 1.2)),
            Text(
                "${context.tr('hello') ?? "Hello"}, ${name.trim().isEmpty ? "Agent" : name.trim().split(' ')[0]}",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1E293B))),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. INBOX TAB (DUPLICATE FIX)
  // ===========================================================================
  Widget _buildInboxTab() {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: Text(context.tr('inquiries') ?? "Inquiries",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: currentUser?.uid)
            .orderBy('lastMessageTime', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final chats = snapshot.data?.docs ?? [];
          if (chats.isEmpty)
            return _buildEmptyState(
                context.tr('no_active_chats') ?? "No active chats",
                context.tr('direct_messages_here') ??
                    "Direct messages will appear here.");

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: chats.length,
            itemBuilder: (context, i) {
              final chat = chats[i].data() as Map<String, dynamic>;
              final docId = chats[i].id; // ✅ Grab the REAL Chat ID
              final participants = chat['participants'] as List? ?? [];
              final recipientId = participants
                  .firstWhere((id) => id != currentUser?.uid, orElse: () => "");

              // ✅ DYNAMIC NAME FIX: Look inside the userNames map first
              final userNames = chat['userNames'] as Map<String, dynamic>?;
              final realName =
                  (userNames != null && userNames[recipientId] != null)
                      ? userNames[recipientId]
                      : (chat['otherUserName'] ?? chat['guestName'] ?? "Guest");

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFF1F5F9)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4))
                    ]),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFFDBEAFE),
                      child:
                          const Icon(Icons.person, color: Color(0xFF2563EB))),
                  title: Text(realName,
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: const Color(0xFF1E293B))),
                  subtitle: Text(chat['lastMessage'] ?? "Shared an inquiry",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  trailing: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC), shape: BoxShape.circle),
                      child: const Icon(Icons.chevron_right,
                          size: 16, color: Color(0xFF94A3B8))),
                  onTap: () => _navigateToChat(recipientId, realName,
                      existingChatId: docId), // ✅ Pass the REAL Chat ID
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 3. FULL ANALYTICS TAB (5 SECTIONS - DYNAMIC)
  // ===========================================================================
  // NOTE: In your new code, Analytics is an external file, so this is unused,
  // but kept for safety.
  Widget _buildFullAnalyticsTab() {
    double conversion =
        _totalViews > 0 ? (_totalLeads / _totalViews) * 100 : 0.0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Intelligence Hub",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.black)),
        elevation: 0,
        backgroundColor: Colors.white,
      ),
      body: const Center(child: Text("Moved to AgentAnalyticsScreen")),
    );
  }

  // --- SUB-BUILDERS (CLEAN & MODERN) ---

  Widget _buildProGatedContainer(
      {required Widget child, required double height}) {
    if (_isPro)
      return SizedBox(height: height, width: double.infinity, child: child);
    return Stack(
      children: [
        SizedBox(height: height, width: double.infinity, child: child),
        Positioned.fill(
            child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
                color: Colors.white.withOpacity(0.3),
                child: Center(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                      const Icon(Icons.lock, color: Colors.blue, size: 28),
                      Text(context.tr('pro_metrics') ?? "PRO METRICS",
                          style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: Colors.blue)),
                    ]))),
          ),
        )),
      ],
    );
  }

  Widget _buildModernStatCard(String t, String v, IconData i, Color c) =>
      Expanded(
          child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)
            ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, color: c, size: 28),
          const SizedBox(height: 16),
          Text(v,
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          Text(t,
              style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold)),
        ]),
      ));

  Widget _buildStatusMiniCard(String l, String v, IconData i, Color c) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: c.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Icon(i, color: c, size: 22),
          const SizedBox(width: 12),
          Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(v,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900)),
                Text(l,
                    style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                        fontWeight: FontWeight.bold)),
              ])
        ]),
      );

  Widget _buildTypeCard(String type, String count) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
            color: const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const Icon(Icons.folder_open, color: Colors.blue, size: 20),
          const SizedBox(width: 16),
          Text(type,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const Spacer(),
          Text(count,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.blue)),
        ]),
      );

  Widget _buildTopPropertyRow(String name, String views, String? img) =>
      Padding(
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
              child: Text(name,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)),
          Text(views,
              style: const TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.w900,
                  fontSize: 13)),
        ]),
      );

  Widget _buildFunnelStep(String l, String p, Color c) => Padding(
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

  Widget _buildEfficiencyStat(String l, String v) => Column(children: [
        Text(v,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        Text(l,
            style: const TextStyle(
                fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
      ]);

  Widget _buildPlanStatusCard() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            border: Border.all(color: Colors.blue.withOpacity(0.3)),
            borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          const Icon(Icons.stars, color: Colors.blue),
          const SizedBox(width: 12),
          Text("Plan: ${_userPlan.toUpperCase()}",
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          const Spacer(),
          if (!_isPro)
            TextButton(
                // ✅ FIX: Activated the dead Upgrade link
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const SubscriptionScreen())),
                child: Text(context.tr('upgrade') ?? "UPGRADE")),
        ]),
      );
  Widget _buildStatSummaryRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ]),
      );

  // ===========================================================================
  // 4. LOGS TAB
  // ===========================================================================
  Widget _buildLogsTab() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: Text(context.tr('tour_requests_log') ?? "Tour Requests Log",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.tune_rounded, color: Color(0xFF64748B)),
            onSelected: (val) => setState(() => _logFilter = val),
            itemBuilder: (ctx) => [
              PopupMenuItem(
                  value: 'Newest',
                  child: Text(context.tr('sort_newest') ?? "Sort by Newest")),
              PopupMenuItem(
                  value: 'Property',
                  child: Text(
                      context.tr('sort_property') ?? "Sort by Property Name")),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: ApiService.getTourRequests(currentUser?.uid ?? ''),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
                child: Text("Error loading logs: ${snapshot.error}",
                    style: const TextStyle(color: Colors.red)));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          List<Map<String, dynamic>> logs = snapshot.data ?? [];
          
          if (_logFilter == 'Newest') {
             // Sort by date/time locally
             logs.sort((a, b) => (b['createdAt'] ?? b['timestamp'] ?? '').toString().compareTo((a['createdAt'] ?? a['timestamp'] ?? '').toString()));
          } else {
             logs.sort((a, b) => (a['propertyName'] ?? '').toString().compareTo((b['propertyName'] ?? '').toString()));
          }

          if (logs.isEmpty) {
            return _buildEmptyState(context.tr('no_requests') ?? "No requests",
                context.tr('tour_logs_here') ?? "Tour logs will appear here.");
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: logs.length,
            itemBuilder: (ctx, i) {
              return _buildLogCard(logs[i]);
            },
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 5. PROFILE EDITOR (IMAGE FIX)
  // ===========================================================================
  Widget _buildProfileEditorTab() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          _buildSliverProfileHeader(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 45),
                    _buildModernSectionTitle(
                        context.tr('business_identity') ?? "Business Identity"),
                    const SizedBox(height: 16),
                    _buildEditableField(
                        context.tr('agency_name') ?? "Agency Name",
                        _nameCtrl,
                        Icons.business_rounded),
                    _buildEditableField(
                        context.tr('professional_bio') ?? "Professional Bio",
                        _bioCtrl,
                        Icons.description_outlined,
                        isBio: true),
                    const Divider(height: 40),
                    _buildModernSectionTitle(
                        context.tr('contact_details') ?? "Contact Details"),
                    const SizedBox(height: 16),
                    _buildEditableField(
                        context.tr('business_phone') ?? "Business Phone",
                        _phoneCtrl,
                        Icons.phone_rounded),
                    _buildEditableField(
                        context.tr('whatsapp_number') ?? "WhatsApp Number",
                        _whatsappCtrl,
                        Icons.chat_bubble_outline_rounded),
                    const Divider(height: 40),
                    _buildModernSectionTitle(
                        context.tr('office_location') ?? "Office Location"),
                    const SizedBox(height: 16),
                    _buildEditableField(
                        context.tr('full_address') ?? "Full Address",
                        _addressCtrl,
                        Icons.map_rounded),
                    _buildEditableField(
                        context.tr('primary_city') ?? "Primary City",
                        _cityCtrl,
                        Icons.location_city_rounded),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _updateAgentProfile,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16))),
                        child: Text(
                            context.tr('save_profile_changes') ??
                                "SAVE PROFILE CHANGES",
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 50),
                  ]),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSliverProfileHeader() {
    final coverUrl = _agentData?['coverPhoto'];
    final photoUrl = _agentData?['photoUrl'];
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: const Color(0xFF2563EB),
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(fit: StackFit.expand, children: [
          coverUrl != null
              ? CachedNetworkImage(imageUrl: coverUrl, fit: BoxFit.cover)
              : Container(color: Colors.blueGrey),
          Container(color: Colors.black26),
          Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Center(
                  child: Stack(children: [
                CircleAvatar(
                    radius: 54,
                    backgroundColor: Colors.white,
                    child: CircleAvatar(
                        radius: 50,
                        backgroundColor: const Color(0xFFF1F5F9),
                        backgroundImage:
                            photoUrl != null ? NetworkImage(photoUrl) : null,
                        child: photoUrl == null
                            ? const Icon(Icons.person, size: 40)
                            : null)),
                Positioned(
                    right: 0,
                    bottom: 0,
                    child: GestureDetector(
                        onTap: () => _pickAndCropImage('photoUrl'),
                        child: const CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(0xFF2563EB),
                            child: Icon(Icons.camera_alt_rounded,
                                color: Colors.white, size: 16)))),
              ]))),
        ]),
      ),
      actions: [
        IconButton(
            onPressed: () => _pickAndCropImage('coverPhoto'),
            icon: const CircleAvatar(
                backgroundColor: Colors.black45,
                child: Icon(Icons.add_photo_alternate,
                    color: Colors.white, size: 20))),
        const SizedBox(width: 8)
      ],
    );
  }

  Future<void> _pickAndCropImage(String fieldKey) async {
    final picker = ImagePicker();
    final XFile? pickedFile =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (pickedFile == null) return;

    final croppedFile = await ImageCropper().cropImage(
      sourcePath: pickedFile.path,
      aspectRatio: fieldKey == 'coverPhoto'
          ? const CropAspectRatio(ratioX: 16, ratioY: 9)
          : const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
            toolbarTitle: 'Crop Media',
            toolbarColor: const Color(0xFF2563EB),
            toolbarWidgetColor: Colors.white,
            lockAspectRatio: true),
        IOSUiSettings(title: 'Crop Media'),
      ],
    );

    if (croppedFile != null && mounted) {
      await Future.delayed(const Duration(milliseconds: 300));
      setState(() => _isLoading = true);
      try {
        final ref = FirebaseStorage.instance
            .ref()
            .child('agent_profiles/${currentUser!.uid}/$fieldKey.jpg');
        await ref.putFile(File(croppedFile.path));
        final downloadUrl = await ref.getDownloadURL();
        await ApiService.updateUserProfile({
          'id': currentUser!.uid,
          fieldKey: downloadUrl,
        });
        await _fetchCompleteAgentData();
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  context.tr('media_updated') ?? "Media updated successfully!"),
              backgroundColor: Colors.green));
      } catch (e) {
        debugPrint("Upload Error: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.tr('upload_failed') ??
                  "Upload failed. Please check your connection and try again."),
              backgroundColor: Colors.red));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  // ===========================================================================
  // HELPERS & CORE LOGIC
  // ===========================================================================

  void _navigateToChat(String? uid, String? name, {String? existingChatId}) {
    if (uid == null) return;

    // ✅ FIX: Use the REAL chat ID from the database if provided, stopping the Security Rules block.
    String finalChatId = existingChatId ?? "";

    if (finalChatId.isEmpty) {
      List<String> participants = [currentUser!.uid, uid];
      participants.sort();
      finalChatId = participants.join('_');
    }

    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ChatScreen(
                chatId: finalChatId,
                recipientId: uid,
                recipientName: name ?? "Guest")));
  }

  Future<void> _updateAgentProfile() async {
    if (currentUser == null) return;
    try {
      await ApiService.updateUserProfile({
        'id': currentUser!.uid,
        'name': _nameCtrl.text.trim(),
        'bio': _bioCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'whatsapp': _whatsappCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              context.tr('profile_updated') ?? "Profile updated successfully!"),
          backgroundColor: Colors.green));
    } catch (e) {
      debugPrint("Update error: $e");
    }
  }

  Widget _buildLogCard(Map<String, dynamic> log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: ListTile(
        onTap: () => _showLogDetailPopup(log),
        leading: const CircleAvatar(
            backgroundColor: Color(0xFFF1F5F9),
            child: Icon(Icons.event_available, color: Color(0xFF2563EB))),
        title: Text(log['propertyName'] ?? "Property Inquiry",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, fontSize: 14)),
        subtitle: Text("Guest: ${log['userName'] ?? 'Unknown'}",
            style: const TextStyle(fontSize: 12)),
        trailing: Text(log['date'] ?? "",
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2563EB))),
      ),
    );
  }

  void _showLogDetailPopup(Map<String, dynamic> log) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: SafeArea(
          // ✅ FIX: Prevents buttons from hiding under the device's bottom nav bar
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
                mainAxisSize: MainAxisSize
                    .min, // ✅ FIX: Hugs content dynamically based on screen size
                children: [
                  // Modern drag handle
                  Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(10))),
                  const SizedBox(height: 20),
                  Text(context.tr('request_details') ?? "Request Details",
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          color: const Color(0xFF1E293B))),
                  const SizedBox(height: 24),

                  // Modern Property Card Wrap
                  Container(
                    decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: _buildPropertyDetailCard(
                        log['propertyId'], log['propertyName']),
                  ),
                  const SizedBox(height: 24),

                  // Modern User Info Cards
                  Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4))
                          ],
                          border: Border.all(color: const Color(0xFFF1F5F9))),
                      child: Column(children: [
                        _buildModernInfoRow(
                            Icons.person_rounded,
                            context.tr('name') ?? "Name",
                            log['userName'] ?? "Guest",
                            Colors.blue),
                        const Divider(height: 24, color: Color(0xFFF1F5F9)),
                        _buildModernInfoRow(
                            Icons.phone_rounded,
                            context.tr('phone') ?? "Phone",
                            _isPro
                                ? (log['userPhone'] ?? "N/A")
                                : "•••• ••• (Pro)",
                            Colors.green),
                        const Divider(height: 24, color: Color(0xFFF1F5F9)),
                        _buildModernInfoRow(
                            Icons.calendar_today_rounded,
                            context.tr('schedule') ?? "Schedule",
                            "${log['date']} @ ${log['time']}",
                            Colors.orange),
                      ])),

                  const SizedBox(height: 32),

                  // Responsive Buttons
                  Row(children: [
                    Expanded(
                        child: _buildModernActionBtn(
                            context.tr('chat') ?? "CHAT",
                            Icons.chat_bubble_rounded,
                            const Color(0xFF2563EB), () {
                      Navigator.pop(context);
                      _navigateToChat(log['userId'], log['userName']);
                    })),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildModernActionBtn(
                            context.tr('call') ?? "CALL",
                            Icons.call_rounded,
                            const Color(0xFF10B981), () {
                      if (_isPro) {
                        Navigator.pop(context);
                        _launchCall(log['userPhone']);
                      } else {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    "Upgrade to Pro to call leads directly.")));
                      }
                    }, isLocked: !_isPro)),
                  ])
                ]),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStat(String l, String v, IconData i, Color c) => Expanded(
      child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFF1F5F9))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: c.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(i, color: c, size: 18)),
            const SizedBox(height: 16),
            Text(v,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1E293B))),
            Text(l,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF94A3B8)))
          ])));

  Widget _buildActivePlanCard() {
    final expiryTimestamp = _agentData?['planExpiryDate'] as Timestamp?;
    final expiryDate = expiryTimestamp?.toDate();
    final formattedDate = expiryDate != null
        ? DateFormat('MMM dd, yyyy').format(expiryDate)
        : "Active";

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.08),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(28)),
      child: Row(children: [
        const Icon(Icons.workspace_premium_rounded,
            color: Colors.green, size: 32),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "PRO PLAN ACTIVE (${_userPlan.toUpperCase()})",
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.green[800],
                    fontWeight: FontWeight.w900,
                    fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                "Valid until: $formattedDate",
                style: TextStyle(
                    color: Colors.green[700],
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _buildBoostCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF6366F1)]),
          borderRadius: BorderRadius.circular(28)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.rocket_launch, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text(context.tr('boost_sales') ?? "BOOST SALES",
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.white, fontWeight: FontWeight.w800))
        ]),
        const SizedBox(height: 8),
        Text(
            context.tr('unlock_leads_desc') ??
                "Unlock WhatsApp leads and priority listing placement.",
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const SubscriptionScreen(initialIsHotel: false))),
            child: Text(context.tr('upgrade_to_pro') ?? "UPGRADE TO PRO")),
      ]),
    );
  }

  Widget _buildPropertyDetailCard(String? id, String? name) {
    return FutureBuilder<Property?>(
      future: id != null ? ApiService.getPropertyById(id) : Future.value(null),
      builder: (context, snap) {
        final property = snap.data;
        final img = (property != null && property.images.isNotEmpty) ? property.images.first : null;
        
        final city = (property?.location != null && property!.location.containsKey('city')) 
            ? property.location['city'] 
            : "Somaliland";

        return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFF1F5F9)),
                borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: img != null
                      ? CachedNetworkImage(
                          imageUrl: img,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover)
                      : const SizedBox(
                          width: 60, height: 60, child: Icon(Icons.home))),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(name ?? "Property",
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    Text(city,
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey))
                  ]))
            ]));
      },
    );
  }

  Widget _buildMiniLogList() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: ApiService.getTourRequests(currentUser?.uid ?? ''),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Text(context.tr('no_recent_requests') ?? "No recent requests.",
              style: const TextStyle(color: Colors.grey, fontSize: 12));
        }
        
        final logs = snapshot.data!.take(3).toList();
        
        return Column(
            children: logs.map((data) {
          return ListTile(
              title: Text(data['propertyName'] ?? "Property",
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(data['date'] ?? ""),
              trailing: const Icon(Icons.chevron_right));
        }).toList());
      },
    );
  }

  void _launchCall(String? phone) async {
    if (phone != null) await launchUrl(Uri.parse("tel:$phone"));
  }

  Widget _buildEditableField(
          String label, TextEditingController ctrl, IconData icon,
          {bool isBio = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(
            controller: ctrl,
            maxLines: isBio ? 4 : 1,
            decoration: InputDecoration(
                labelText: label,
                prefixIcon: Icon(icon),
                filled: true,
                fillColor: const Color(0xFFF8F9FA),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none))),
      );

  Widget _buildDetailSectionLabel(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(t,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF94A3B8),
              letterSpacing: 1.2)));
  Widget _buildModernSectionTitle(String title) => Text(title,
      style: GoogleFonts.plusJakartaSans(
          fontSize: 16, fontWeight: FontWeight.w800));
  Widget _buildSectionLabel(String t) => Text(t,
      style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF94A3B8)));
  Widget _buildModernInfoRow(
      IconData icon, String label, String value, Color iconColor) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 16),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF64748B),
                fontSize: 13,
                fontWeight: FontWeight.bold)),
        const Spacer(),
        Text(value,
            style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF1E293B),
                fontSize: 14,
                fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _buildModernActionBtn(
      String label, IconData icon, Color color, VoidCallback onTap,
      {bool isLocked = false}) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(isLocked ? Icons.lock_rounded : icon, size: 18),
      label: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5)),
      style: ElevatedButton.styleFrom(
          backgroundColor: isLocked ? Colors.grey[300] : color,
          foregroundColor: isLocked ? Colors.grey[600] : Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          elevation: isLocked ? 0 : 4,
          shadowColor: color.withOpacity(0.4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    );
  }

  Widget _buildEmptyState(String t, String s) => Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey),
        const SizedBox(height: 16),
        Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(s, style: const TextStyle(color: Colors.grey))
      ]));
}

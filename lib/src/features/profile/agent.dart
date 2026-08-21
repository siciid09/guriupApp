import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

// --- IMPORTS ---
// Adjust these paths to match your project structure exactly
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';

class AgentProfileScreen extends StatefulWidget {
  final String agentId;

  const AgentProfileScreen({super.key, required this.agentId});

  @override
  State<AgentProfileScreen> createState() => _AgentProfileScreenState();
}

class _AgentProfileScreenState extends State<AgentProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _agentData; // ✅ REPLACED: DocumentSnapshot is now a JSON Map
  List<Property> _agentProperties = [];
  bool _isVerified = false;
  DateTime? _joinedDate;

  // --- BRAND COLORS ---
  static const Color kPrimaryBlue = Color(0xFF2563EB);

  @override
  void initState() {
    super.initState();
    _fetchAgentDetails();
  }

  Future<void> _fetchAgentDetails() async {
    try {
      // ✅ Fetch Agent Data with nested unwrap protection
      final rawData = await ApiService.getAgent(widget.agentId);
      Map<String, dynamic>? agentData;

      if (rawData != null && rawData['agent'] != null && rawData['agent'] is Map) {
        agentData = Map<String, dynamic>.from(rawData['agent']);
      } else if (rawData != null) {
        agentData = Map<String, dynamic>.from(rawData);
      } else {
        // Fallback to user profile if not in agent table
        agentData = await ApiService.getUserProfile(widget.agentId);
      }

      // ✅ Fetch Agent Properties
      final props = await ApiService.getProperties(agentId: widget.agentId);

      if (mounted) {
        setState(() {
          _agentData = agentData;
          _agentProperties = props;

          if (agentData != null) {
            final plan = (agentData['planTier'] ?? 'free').toString().toLowerCase();

            // ✅ Unified Multi-Tier Logic
            final isPremium = plan != 'free';

            _isVerified = isPremium ||
                agentData['isVerified'] == true ||
                agentData['agentVerified'] == true;

            // Safely parse dates from the API
            if (agentData['createdAt'] != null) {
              if (agentData['createdAt'] is Timestamp) {
                _joinedDate = (agentData['createdAt'] as Timestamp).toDate();
              } else {
                _joinedDate = DateTime.tryParse(agentData['createdAt'].toString());
              }
            }
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading agent: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleCall(String? phone) async {
    if (!_isVerified) {
      _showRestrictedContactDialog(isCall: true);
      return;
    }
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('no_phone')))); // ✅ Localized
      return;
    }
    final Uri url = Uri.parse("tel:$phone");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  void _handleWhatsApp(String? phone) async {
    if (!_isVerified) {
      _showRestrictedContactDialog(isCall: false);
      return;
    }
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('no_whatsapp')))); // ✅ Localized
      return;
    }
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final Uri url = Uri.parse("https://wa.me/$cleanPhone");
    if (await canLaunchUrl(url))
      await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  void _handleChat(Map<String, dynamic> data) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('login_to_chat')))); // ✅ Localized
      return;
    }

    final String generatedChatId = "${currentUser.uid}_${widget.agentId}";

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: generatedChatId,
          recipientId: widget.agentId,
          recipientName: data['name'] ?? context.tr('agent_fallback'),
        ),
      ),
    );
  }

  void _showRestrictedContactDialog({required bool isCall}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Icon(Icons.gpp_bad_outlined, color: Colors.grey[600]),
          const SizedBox(width: 10),
          Text(
              isCall
                  ? context.tr('call_unavailable')
                  : context.tr('whatsapp_unavailable'), // ✅ Localized
              style: GoogleFonts.poppins(
                  fontSize: 16, fontWeight: FontWeight.bold)),
        ]),
        content: Text(
          context.tr('unverified_contact_warning'), // ✅ Localized
          style: GoogleFonts.poppins(height: 1.5, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('understood'), // ✅ Localized
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold, color: kPrimaryBlue)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Height of the Blue Gradient Header
    final double coverHeight = 180.0;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const _SkeletonProfileView(),
      );
    }

    if (_agentData == null) {
      return Scaffold(
          body: Center(
              child: Text(context.tr('agent_not_found') ?? 'Agent not found',
                  style: theme.textTheme.bodyLarge))); // ✅ Localized
    }

    final data = _agentData!;
    final String name = data['agencyName'] ??
        data['businessName'] ??
        data['name'] ??
        data['fullName'] ??
        context.tr('agent_fallback') ??
        'Agent';
    final String? photoUrl = data['photoUrl'] ?? data['profileImageUrl'] ?? data['avatar'];
    final String? coverUrl = data['coverPhoto'] ?? data['coverPhotoUrl'] ?? data['coverImageUrl'];
    final String bio = data['bio'] ??
        data['description'] ??
        context.tr('no_bio'); // ✅ Localized
    
    // ✅ FIX: Safely parse location whether the API sends a String or a Map
    final dynamic loc = data['location'];
    final String city = loc is String 
        ? loc 
        : (loc is Map ? loc['city'] : data['city']) ?? context.tr('somalia') ?? 'Somalia';
        
    final String phone = data['phone'] ?? "";

    final bool showCustomCover =
        _isVerified && coverUrl != null && coverUrl.isNotEmpty;

    final String joinedString = _joinedDate != null
        ? "${context.tr('joined')} ${DateFormat('MMM yyyy').format(_joinedDate!)}" // ✅ Localized
        : context.tr('joined_recently'); // ✅ Localized

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // --- 1. THE COVER & AVATAR (FIXED Z-INDEX) ---
          SliverAppBar(
            expandedHeight: coverHeight,
            floating: false,
            pinned: true,
            backgroundColor: kPrimaryBlue,
            elevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            leading: SafeArea(
              child: IconButton(
                icon: const CircleAvatar(
                  backgroundColor: Colors.black26,
                  child: Icon(Icons.arrow_back, color: Colors.white, size: 20),
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. BACKGROUND IMAGE
                  if (showCustomCover)
                    CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.2), // Adjust focal point
                      placeholder: (context, url) =>
                          Container(color: kPrimaryBlue),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: [kPrimaryBlue, Color(0xFF60A5FA)],
                        ),
                      ),
                      child: Center(
                        child: Text(
                          "GuriUp",
                          style: GoogleFonts.poppins(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: Colors.white.withOpacity(0.15),
                            letterSpacing: 4,
                          ),
                        ),
                      ),
                    ),

                  // 2. DARK OVERLAY
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black12, Colors.black.withOpacity(0.2)],
                      ),
                    ),
                  ),

                  // 3. CUTOUT FILLER (Creates the "Overlap" effect)
                  // This box sits at the bottom of the header and matches the scaffold background
                  Positioned(
                    bottom: -1, // Ensure no gaps
                    left: 0,
                    right: 0,
                    height: 30, // Height of the visual overlap
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)),
                      ),
                    ),
                  ),

                  // 4. AVATAR (Positioned inside header stack so it stays on top)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: theme.scaffoldBackgroundColor, width: 6),
                          boxShadow: [
                            if (!isDark)
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5))
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 55,
                          backgroundColor:
                              isDark ? Colors.grey[800] : Colors.grey[200],
                          backgroundImage:
                              photoUrl != null ? NetworkImage(photoUrl) : null,
                          child: photoUrl == null
                              ? Icon(Icons.person,
                                  size: 60, color: Colors.grey[400])
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- 2. PROFILE BODY ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  // Spacer to separate text from the header cutout
                  const SizedBox(height: 10),

                  // --- NAME & VERIFICATION ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.titleLarge?.color),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_isVerified)
                        const Icon(Icons.verified, size: 22, color: Colors.blue)
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.grey[800] : Colors.grey[200],
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            context.tr('unverified'), // ✅ Localized
                            style: GoogleFonts.poppins(
                                fontSize: 10,
                                color:
                                    isDark ? Colors.white70 : Colors.grey[700],
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 4),
                  Text(
                    "$city • $joinedString",
                    style:
                        GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
                  ),

                  const SizedBox(height: 25),

                  // --- ACTION BUTTONS ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildContactBtn(
                        icon: Icons.chat_bubble_outline,
                        label: context.tr('chat'), // ✅ Localized
                        color: kPrimaryBlue,
                        onTap: () => _handleChat(data),
                        isDark: isDark,
                      ),
                      const SizedBox(width: 15),
                      _buildContactBtn(
                        icon: Icons.call,
                        label: context.tr('call'), // ✅ Localized
                        color: Colors.green,
                        onTap: () => _handleCall(phone),
                        isDark: isDark,
                      ),
                      const SizedBox(width: 15),
                      _buildContactBtn(
                        icon: Icons.message, // WhatsApp
                        label: context.tr('whatsapp'), // ✅ Localized
                        color: const Color(0xFF25D366),
                        onTap: () => _handleWhatsApp(phone),
                        isDark: isDark,
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  // --- BIO CARD ---
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        if (!isDark)
                          BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 15,
                              offset: const Offset(0, 5))
                      ],
                      border: isDark ? Border.all(color: Colors.white10) : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.tr('about_agent'), // ✅ Localized
                            style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: theme.textTheme.titleLarge?.color)),
                        const SizedBox(height: 12),
                        Text(
                          bio,
                          style: GoogleFonts.poppins(
                              fontSize: 14,
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[700],
                              height: 1.6),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),

                  // --- LISTINGS HEADER ---
                  Row(
                    children: [
                      Text(context.tr('active_listings'), // ✅ Localized
                          style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.titleLarge?.color)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            color: isDark
                                ? Colors.blue.withOpacity(0.2)
                                : Colors.blue[50],
                            borderRadius: BorderRadius.circular(12)),
                        child: Text("${_agentProperties.length}",
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.blue[200]
                                    : Colors.blue[800])),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // --- 3. LISTINGS GRID ---
          if (_agentProperties.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.home_work_outlined,
                          size: 60,
                          color: isDark ? Colors.white24 : Colors.grey[300]),
                      const SizedBox(height: 10),
                      Text(context.tr('no_active_listings'), // ✅ Localized
                          style: GoogleFonts.poppins(color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 50),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.72,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final property = _agentProperties[index];
                    return _buildPropertyCard(property, theme, isDark);
                  },
                  childCount: _agentProperties.length,
                ),
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 50)),
        ],
      ),
    );
  }

  // --- WIDGET HELPERS ---

  Widget _buildContactBtn(
      {required IconData icon,
      required String label,
      required Color color,
      required VoidCallback onTap,
      required bool isDark}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              if (!isDark)
                BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4))
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPropertyCard(Property property, ThemeData theme, bool isDark) {
    String statusText = "";
    Color statusColor = Colors.transparent;

    if (property.status.toLowerCase() == 'sold') {
      statusText = context.tr('sold'); // ✅ Localized
      statusColor = Colors.red;
    } else if (property.status.toLowerCase() == 'rented' ||
        property.status.toLowerCase() == 'rented_out') {
      statusText = context.tr('rented'); // ✅ Localized
      statusColor = Colors.red;
    } else {
      statusText = property.isForSale
          ? context.tr('for_sale')
          : context.tr('for_rent'); // ✅ Localized
      statusColor = property.isForSale ? Colors.blue[700]! : Colors.green[700]!;
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(property: property)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
          ],
          border: isDark ? Border.all(color: Colors.white10) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: property.images.isNotEmpty
                          ? property.images.first
                          : '',
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                          color: isDark ? Colors.grey[800] : Colors.grey[200]),
                      errorWidget: (context, url, error) => Container(
                          color: isDark ? Colors.grey[800] : Colors.grey[200]),
                    ),
                    if (!_isVerified)
                      Center(
                        child: Transform.rotate(
                          angle: -math.pi / 6,
                          child: Text(
                            "GuriUp.com",
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white.withOpacity(0.56),
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusText,
                          style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      property.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: theme.textTheme.bodyLarge?.color),
                    ),
                    Text(
                      "${property.city}, ${property.area}",
                      maxLines: 1,
                      style:
                          GoogleFonts.poppins(fontSize: 11, color: Colors.grey),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "\$${property.price}",
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              color: kPrimaryBlue,
                              fontSize: 14),
                        ),
                        Icon(Icons.arrow_forward,
                            size: 14, color: Colors.grey[400])
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- SKELETON LOADER CLASS ---
class _SkeletonProfileView extends StatefulWidget {
  const _SkeletonProfileView();
  @override
  State<_SkeletonProfileView> createState() => _SkeletonProfileViewState();
}

class _SkeletonProfileViewState extends State<_SkeletonProfileView>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500))
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double safeOpacity = (0.5 + (0.5 * _controller.value)).clamp(0.0, 1.0);
        return Opacity(
          opacity: safeOpacity,
          child: CustomScrollView(
            physics: const NeverScrollableScrollPhysics(),
            slivers: [
              // Skeleton Header
              SliverAppBar(
                expandedHeight: 180.0,
                floating: false,
                pinned: true,
                backgroundColor: baseColor,
                elevation: 0,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: baseColor),
                      Positioned(
                        bottom: -1,
                        left: 0,
                        right: 0,
                        height: 30,
                        child: Container(
                            decoration: BoxDecoration(
                                color: theme.scaffoldBackgroundColor,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(20)))),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: CircleAvatar(
                            radius: 55,
                            backgroundColor: theme.scaffoldBackgroundColor,
                            child: CircleAvatar(
                                radius: 50,
                                backgroundColor:
                                    isDark ? Colors.grey[700] : Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Skeleton Body
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      Container(
                          height: 24,
                          width: 180,
                          decoration: BoxDecoration(
                              color: baseColor,
                              borderRadius: BorderRadius.circular(6))),
                      const SizedBox(height: 8),
                      Container(
                          height: 14,
                          width: 120,
                          decoration: BoxDecoration(
                              color: baseColor,
                              borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 25),
                      // Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                              child: Container(
                                  height: 52,
                                  decoration: BoxDecoration(
                                      color: baseColor,
                                      borderRadius:
                                          BorderRadius.circular(14)))),
                          const SizedBox(width: 15),
                          Expanded(
                              child: Container(
                                  height: 52,
                                  decoration: BoxDecoration(
                                      color: baseColor,
                                      borderRadius:
                                          BorderRadius.circular(14)))),
                          const SizedBox(width: 15),
                          Expanded(
                              child: Container(
                                  height: 52,
                                  decoration: BoxDecoration(
                                      color: baseColor,
                                      borderRadius:
                                          BorderRadius.circular(14)))),
                        ],
                      ),
                      const SizedBox(height: 30),
                      // Bio Box
                      Container(
                          height: 140,
                          decoration: BoxDecoration(
                              color: baseColor.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(20))),
                      const SizedBox(height: 30),
                      // Listings Header
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                              height: 20,
                              width: 140,
                              decoration: BoxDecoration(
                                  color: baseColor,
                                  borderRadius: BorderRadius.circular(6)))),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              // Skeleton Properties Grid
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 50),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Container(
                      decoration: BoxDecoration(
                          color: baseColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    childCount: 4,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

// --- EXTERNAL IMPORTS ---
import 'package:guriup/src/features/admin/screens/add_pro.dart';
import 'package:guriup/src/features/admin/screens/edit_prop.dart';
//import 'package:guriup/src/features/subscription/subscription_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:provider/provider.dart';

class AgentPropertyManagementScreen extends StatefulWidget {
  const AgentPropertyManagementScreen({super.key});

  @override
  State<AgentPropertyManagementScreen> createState() =>
      _AgentPropertyManagementScreenState();
}

class _AgentPropertyManagementScreenState
    extends State<AgentPropertyManagementScreen>
    with SingleTickerProviderStateMixin {
  // --- CORE STATE ---
  final User? currentUser = FirebaseAuth.instance.currentUser;
  DateTime? _planExpiryDate;
  bool _isLoading = true;

  // --- FILTER & SEARCH STATE ---
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  String _selectedFilter = 'All';
  String _sortBy = 'Newest';
  late TabController _tabController;

  // --- FREEMIUM LIMITS ---
  final int _freeLimit = 3;

  // ✅ ADDED: Future for properties
  Future<List<Property>>? _propertiesFuture;

  void _refreshProperties() {
    if (currentUser != null) {
      setState(() {
        _propertiesFuture = ApiService.getProperties(agentId: currentUser!.uid, limit: 200);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // ✅ PART 1: Updated to 8 Tabs
    _tabController = TabController(length: 8, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          switch (_tabController.index) {
            case 0:
              _selectedFilter = 'All';
              break;
            case 1:
              _selectedFilter = 'Active';
              break;
            case 2:
              _selectedFilter = 'For Rent';
              break;
            case 3:
              _selectedFilter = 'For Sale';
              break;
            case 4:
              _selectedFilter = 'Land';
              break;
            case 5:
              _selectedFilter = 'Rented';
              break;
            case 6:
              _selectedFilter = 'Sold';
              break;
            case 7:
              _selectedFilter = 'Archived';
              break;
          }
        });
      }
    });
    _fetchUserPlan();
    _refreshProperties(); // ✅ Fetch properties from API
  }

  Future<void> _fetchUserPlan() async {
    if (currentUser != null) {
      try {
        // ✅ REPLACED: Fetching agent plan strictly via Supabase API
        final agentData = await ApiService.getAgent(currentUser!.uid);
        
        if (mounted && agentData != null) {
          setState(() {
            if (agentData['planExpiryDate'] != null) {
               _planExpiryDate = DateTime.tryParse(agentData['planExpiryDate'].toString());
            }
            _isLoading = false;
          });
        } else {
          if (mounted) setState(() => _isLoading = false);
        }
      } catch (e) {
        debugPrint("Error fetching plan: $e");
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _showUpgradeDialog(String reason) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.workspace_premium, color: Colors.amber, size: 28),
            const SizedBox(width: 8),
            Text("Go Pro",
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reason, style: GoogleFonts.poppins(color: Colors.grey[700])),
            const SizedBox(height: 20),
            _benefitItem("Unlimited Property Listings"),
            _benefitItem("Detailed Analytics & Insights"),
            _benefitItem("Priority Search Ranking"),
            _benefitItem("Verified Agent Badge"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Maybe Later",
                style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E293B)),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const SubscriptionScreen()));
            },
            child: Text("Upgrade Now",
                style: GoogleFonts.poppins(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _benefitItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 18),
          const SizedBox(width: 8),
          Text(text, style: GoogleFonts.poppins(fontSize: 13)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ✅ REAL-TIME UI SYNC
    final _isPro = context.watch<SubscriptionProvider>().isPro;

    if (_isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Property Management",
                style: GoogleFonts.poppins(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
            if (_isPro) ...[
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      "PRO",
                      style: GoogleFonts.poppins(
                          color: Colors.blue,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (_planExpiryDate != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      "Valid until: ${DateFormat('MMM dd, yyyy').format(_planExpiryDate!)}",
                      style: GoogleFonts.poppins(
                          color: Colors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ]
                ],
              )
            ]
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: _showSortOptions,
            tooltip: "Sort Properties",
          ),
        ],
        // ✅ PART 2: TabBar Updated with 8 Categories
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: const Color(0xFF2563EB),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF2563EB),
          indicatorWeight: 3,
          labelStyle:
              GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: "All"),
            Tab(text: "Active"),
            Tab(text: "For Rent"),
            Tab(text: "For Sale"),
            Tab(text: "Land"),
            Tab(text: "Rented"),
            Tab(text: "Sold"),
            Tab(text: "Archived"),
          ],
        ),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Search by title, location...",
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          // Property List
          Expanded(
            child: FutureBuilder<List<Property>>(
              future: _propertiesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return const Center(child: Text("Failed to load properties."));
                }

                final allProps = snapshot.data ?? [];

                // Secondary client filtering for complex conditions
                final filteredProps = allProps.where((prop) {
                  final title = prop.title.toLowerCase();
                  final address = (prop.location['address'] ?? '').toString().toLowerCase();
                  final isForSale = prop.isForSale;
                  final type = prop.type.toLowerCase();
                  final status = prop.status.toLowerCase();
                  final isArchived = prop.isArchived;

                  if (_searchQuery.isNotEmpty &&
                      !title.contains(_searchQuery) &&
                      !address.contains(_searchQuery)) {
                    return false;
                  }

                  if (_selectedFilter == 'All') return isArchived == false;
                  if (_selectedFilter == 'For Rent')
                    return !isForSale &&
                        (status == 'active' || status == 'available') &&
                        !isArchived;
                  if (_selectedFilter == 'For Sale')
                    return isForSale &&
                        (status == 'active' || status == 'available') &&
                        !isArchived;
                  if (_selectedFilter == 'Land')
                    return type == 'land' &&
                        !isArchived;
                  if (_selectedFilter == 'Rented')
                    return (status == 'sold' || status == 'rented_out') &&
                        !isArchived;

                  return true;
                }).toList();

                // ✅ FIX: Added the 'Newest' sort logic
                if (_sortBy == 'Newest') {
                  filteredProps.sort((a, b) => b.createdAt.compareTo(a.createdAt));
                } else if (_sortBy == 'Price High') {
                  filteredProps.sort((a, b) => b.price.compareTo(a.price));
                } else if (_sortBy == 'Price Low') {
                  filteredProps.sort((a, b) => a.price.compareTo(b.price));
                }

                if (filteredProps.isEmpty) return _buildEmptyState();

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: filteredProps.length,
                  itemBuilder: (context, index) {
                    final prop = filteredProps[index];
                    // Create a safe mock rawData to prevent UI crashes since API model abstracts it
                    final rawData = {'tenantName': null, 'tenantPhone': null}; 
                    
                    return _AdminPropertyCard(
                      property: prop,
                      rawData: rawData,
                      isPro: _isPro,
                      onEdit: () => _handleEditWithCooldown(prop),
                      onViewStats: () {
                        if (_isPro) {
                          _showStatsSheet(prop);
                        } else {
                          _showUpgradeDialog(
                              "Upgrade to see your performance metrics.");
                        }
                      },
                      onDelete: () => _confirmDelete(prop.id),
                      onToggleStatus: () => _toggleStatus(prop),
                      onArchive: () => _toggleArchive(prop), // ✅ Added Archive Callback
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FutureBuilder<List<Property>>(
          future: _propertiesFuture,
          builder: (context, snapshot) {
            int count = snapshot.hasData ? snapshot.data!.length : 0;
            bool canAdd = _isPro || count < _freeLimit;

            return FloatingActionButton.extended(
              onPressed: () {
                if (canAdd) {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AddPropertyScreen()));
                } else {
                  _showUpgradeDialog(
                      "Free Limit Reached.\nUpgrade to list more properties.");
                }
              },
              backgroundColor: canAdd ? const Color(0xFF1E293B) : Colors.grey,
              icon: Icon(canAdd ? Icons.add : Icons.lock, color: Colors.white),
              label: Text("Add Property",
                  style: GoogleFonts.poppins(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            );
          }),
    );
  }

  // --- UNLIMITED EDITS (Cooldown Logic Removed) ---
  Future<void> _handleEditWithCooldown(Property prop) async {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => EditPropertyScreen(property: prop)));
  }

  void _showSortOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text("Sort Properties",
                style: GoogleFonts.poppins(
                    fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          _sortOption("Newest First", "Newest"),
          _sortOption("Price: High to Low", "Price High"),
          _sortOption("Price: Low to High", "Price Low"),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _sortOption(String label, String value) {
    bool isSelected = _sortBy == value;
    return ListTile(
      title: Text(label,
          style: GoogleFonts.poppins(
              color: isSelected ? Colors.blue : Colors.black,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      trailing: isSelected ? const Icon(Icons.check, color: Colors.blue) : null,
      onTap: () {
        setState(() => _sortBy = value);
        Navigator.pop(context);
      },
    );
  }

  void _confirmDelete(String propId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Delete Listing?",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text("This action cannot be undone. All data will be removed.",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                Navigator.pop(ctx);
                // ✅ DELETE VIA SUPABASE API
                final success = await ApiService.deleteProperty(propId);
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property deleted")));
                  _refreshProperties();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to delete property"), backgroundColor: Colors.red));
                }
              },
              child:
                  const Text("Delete", style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  Future<void> _toggleStatus(Property prop) async {
    String newStatus = (prop.status.toLowerCase() == 'active' || prop.status.toLowerCase() == 'available')
        ? 'Sold'
        : 'Active';
        
    // ✅ UPDATE VIA SUPABASE API
    final success = await ApiService.updatePropertyFields(prop.id, {
      'status': newStatus,
      'isArchived': false
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Status updated to $newStatus")));
      _refreshProperties();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to update status"), backgroundColor: Colors.red));
    }
  }

  Future<void> _toggleArchive(Property prop) async {
    // ✅ ARCHIVE VIA SUPABASE API
    final success = await ApiService.updatePropertyFields(prop.id, {
      'isArchived': !prop.isArchived
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(prop.isArchived ? "Property Unarchived" : "Property Archived")));
      _refreshProperties();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to archive property"), backgroundColor: Colors.red));
    }
  }

  void _showStatsSheet(Property prop) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PropertyAnalyticsSheet(property: prop),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration:
                BoxDecoration(color: Colors.blue[50], shape: BoxShape.circle),
            child: Icon(Icons.home_work_outlined,
                size: 40, color: Colors.blue[300]),
          ),
          const SizedBox(height: 20),
          Text("Nothing here",
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          Text("Try changing your tab or add a listing.",
              style: GoogleFonts.poppins(color: Colors.grey)),
        ],
      ),
    );
  }
}

// ############################################################################
// 2. PROPERTY CARD WIDGET
// ############################################################################
class _AdminPropertyCard extends StatelessWidget {
  final Property property;
  final Map<String, dynamic> rawData;
  final bool isPro;
  final VoidCallback onEdit;
  final VoidCallback onViewStats;
  final VoidCallback onDelete;
  final VoidCallback onToggleStatus;
  final VoidCallback onArchive; // ✅ Added Archive Parameter

  const _AdminPropertyCard({
    super.key,
    required this.property,
    required this.rawData,
    required this.isPro,
    required this.onEdit,
    required this.onViewStats,
    required this.onDelete,
    required this.onToggleStatus,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSold = property.status.toLowerCase() == 'sold';
    final bool isArchived = property.isArchived;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: onEdit,
                child: Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(16)),
                    image: DecorationImage(
                      image: (property.images.isNotEmpty)
                          ? CachedNetworkImageProvider(property.images.first)
                          : const AssetImage('assets/images/placeholder.png')
                              as ImageProvider,
                      fit: BoxFit.cover,
                      colorFilter: (isSold || isArchived)
                          ? ColorFilter.mode(Colors.grey.withOpacity(0.8),
                              BlendMode.saturation)
                          : null,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSold
                        ? Colors.red
                        : (isArchived ? Colors.grey : const Color(0xFF10B981)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isArchived ? "ARCHIVED" : (isSold ? "SOLD" : "ACTIVE"),
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert,
                        color: Colors.white, size: 20),
                    onSelected: (val) {
                      if (val == 'archive') {
                        onArchive(); // ✅ Fire API Archive Callback
                      } else if (val == 'delete') {
                        onDelete(); // ✅ Fire API Delete Callback
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'archive',
                        child: Row(
                          children: [
                            Icon(isArchived ? Icons.unarchive : Icons.archive,
                                size: 18),
                            const SizedBox(width: 8),
                            Text(isArchived ? "Unarchive" : "Archive"),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 18, color: Colors.red),
                            const SizedBox(width: 8),
                            Text("Delete", style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        property.title,
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      "\$${NumberFormat.compact().format(property.price)}",
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E293B)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        property.city,
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.grey[600]),
                      ),
                    ),
                  ],
                ),
                if (rawData['tenantName'] != null) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.person_rounded,
                          size: 14, color: Colors.green[700]),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          "${rawData['tenantName']}  ·  ${rawData['tenantPhone'] ?? ''}",
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.green[700],
                              fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _actionChip(
                        Icons.edit_note_rounded, "Edit", onEdit, Colors.blue),
                    GestureDetector(
                      onTap: onViewStats,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                            color: Colors.purple[50],
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            Icon(
                                isPro
                                    ? Icons.bar_chart_rounded
                                    : Icons.lock_outline,
                                size: 16,
                                color: Colors.purple),
                            const SizedBox(width: 4),
                            Text("Stats",
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors.purple,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: onToggleStatus,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                            color:
                                isSold ? Colors.green[50] : Colors.orange[50],
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            Icon(
                                isSold
                                    ? Icons.undo_rounded
                                    : Icons.check_circle_rounded,
                                size: 16,
                                color: isSold ? Colors.green : Colors.orange),
                            const SizedBox(width: 4),
                            Text(isSold ? "Relist" : "Mark Sold",
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color:
                                        isSold ? Colors.green : Colors.orange,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _actionChip(
      IconData icon, String label, VoidCallback onTap, Color color) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ############################################################################
// 3. ANALYTICS SHEET
// ############################################################################
class _PropertyAnalyticsSheet extends StatelessWidget {
  final Property property;
  const _PropertyAnalyticsSheet({required this.property});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text("Engagement Overview",
                style: GoogleFonts.poppins(
                    fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                    child: _detailStat(
                        "Total Views", "0", Icons.visibility, Colors.blue)),
                const SizedBox(width: 16),
                Expanded(
                    child: _detailStat(
                        "Click Rate", "4.2%", Icons.touch_app, Colors.purple)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                    child: _detailStat(
                        "Favorites", "85", Icons.favorite, Colors.red)),
                const SizedBox(width: 16),
                Expanded(
                    child: _detailStat(
                        "Inquiries", "12", Icons.forum, Colors.green)),
              ],
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E293B),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("Close Dashboard",
                    style: TextStyle(color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _detailStat(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 12),
          Text(value,
              style: GoogleFonts.poppins(
                  fontSize: 20, fontWeight: FontWeight.bold)),
          Text(title,
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }
}
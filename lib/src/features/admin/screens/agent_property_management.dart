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
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:provider/provider.dart';

// --- MODERN BRANDING COLORS ---
const Color thickBlue = Color(0xFF0052FF);
const Color thickBlueLight = Color(0xFFE5EDFF);
const Color surfaceBg = Color(0xFFF8FAFC);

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
    _tabController = TabController(length: 8, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          switch (_tabController.index) {
            case 0: _selectedFilter = 'All'; break;
            case 1: _selectedFilter = 'Active'; break;
            case 2: _selectedFilter = 'For Rent'; break;
            case 3: _selectedFilter = 'For Sale'; break;
            case 4: _selectedFilter = 'Land'; break;
            case 5: _selectedFilter = 'Rented'; break;
            case 6: _selectedFilter = 'Sold'; break;
            case 7: _selectedFilter = 'Archived'; break;
          }
        });
      }
    });
    _fetchUserPlan();
    _refreshProperties();
  }

  Future<void> _fetchUserPlan() async {
    if (currentUser != null) {
      try {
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.amber.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 28),
            ),
            const SizedBox(width: 12),
            Text("Go Pro", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -0.5)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reason, style: GoogleFonts.poppins(color: Colors.grey[600], fontWeight: FontWeight.w500)),
            const SizedBox(height: 24),
            _benefitItem("Unlimited Property Listings"),
            _benefitItem("Detailed Analytics & Insights"),
            _benefitItem("Priority Search Ranking"),
            _benefitItem("Verified Agent Badge"),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Maybe Later", style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: thickBlue,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscriptionScreen()));
            },
            child: Text("Upgrade Now", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _benefitItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
          const SizedBox(width: 12),
          Text(text, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _isPro = context.watch<SubscriptionProvider>().isPro;

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: surfaceBg,
        body: Center(child: CircularProgressIndicator(color: thickBlue))
      );
    }

    return Scaffold(
      backgroundColor: surfaceBg,
      appBar: AppBar(
        toolbarHeight: 80,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: thickBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.maps_home_work_rounded, color: thickBlue, size: 24),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Properties",
                    style: GoogleFonts.poppins(color: const Color(0xFF0F172A), fontWeight: FontWeight.w900, fontSize: 24, letterSpacing: -0.5)),
                if (_isPro) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: thickBlue.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                        child: Text("PRO", style: GoogleFonts.poppins(color: thickBlue, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                      ),
                      if (_planExpiryDate != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          "Valid till ${DateFormat('MMM dd, yyyy').format(_planExpiryDate!)}",
                          style: GoogleFonts.poppins(color: const Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ]
                    ],
                  )
                ]
              ],
            ),
          ],
        ),
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!)
            ),
            child: IconButton(
              icon: const Icon(Icons.sort_rounded, color: Color(0xFF475569)),
              onPressed: _showSortOptions,
              tooltip: "Sort Properties",
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          splashFactory: NoSplash.splashFactory,
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          indicator: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: thickBlue.withOpacity(0.15),
          ),
          labelColor: thickBlue,
          unselectedLabelColor: const Color(0xFF64748B),
          labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.2),
          unselectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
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
          // Modern Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey[200]!),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: "Search listings, areas...",
                  hintStyle: GoogleFonts.poppins(color: Colors.grey[400], fontWeight: FontWeight.w500),
                  prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                ),
              ),
            ),
          ),

          // Property List
          Expanded(
            child: FutureBuilder<List<Property>>(
              future: _propertiesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: thickBlue));
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text("Failed to load properties.", style: GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.bold)),
                  );
                }

                final allProps = snapshot.data ?? [];

                final filteredProps = allProps.where((prop) {
                  final title = prop.title.toLowerCase();
                  final address = (prop.location['address'] ?? '').toString().toLowerCase();
                  final isForSale = prop.isForSale;
                  final type = prop.type.toLowerCase();
                  final status = prop.status.toLowerCase();
                  final isArchived = prop.isArchived;

                  if (_searchQuery.isNotEmpty && !title.contains(_searchQuery) && !address.contains(_searchQuery)) return false;

                  if (_selectedFilter == 'All') return isArchived == false;
                  if (_selectedFilter == 'For Rent') return !isForSale && (status == 'active' || status == 'available') && !isArchived;
                  if (_selectedFilter == 'For Sale') return isForSale && (status == 'active' || status == 'available') && !isArchived;
                  if (_selectedFilter == 'Land') return type == 'land' && !isArchived;
                  if (_selectedFilter == 'Rented') return (status == 'rented_out' || status == 'rented') && !isArchived;
                  if (_selectedFilter == 'Sold') return status == 'sold' && !isArchived;
                  if (_selectedFilter == 'Archived') return isArchived == true;

                  return true;
                }).toList();

                if (_sortBy == 'Newest') {
                  filteredProps.sort((a, b) => b.createdAt.compareTo(a.createdAt));
                } else if (_sortBy == 'Price High') {
                  filteredProps.sort((a, b) => b.price.compareTo(a.price));
                } else if (_sortBy == 'Price Low') {
                  filteredProps.sort((a, b) => a.price.compareTo(b.price));
                }

                if (filteredProps.isEmpty) return _buildEmptyState();

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
                  itemCount: filteredProps.length,
                  itemBuilder: (context, index) {
                    final prop = filteredProps[index];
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
                          _showUpgradeDialog("Upgrade to unlock detailed performance metrics.");
                        }
                      },
                      onDelete: () => _confirmDelete(prop.id),
                      onToggleStatus: () => _toggleStatus(prop),
                      onArchive: () => _toggleArchive(prop), 
                      onAssign: () => _showAssignPopup(context, prop),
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
              onPressed: () async {
                if (canAdd) {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddPropertyScreen()));
                  _refreshProperties(); // <-- Auto-refreshes data when returning
                } else {
                  _showUpgradeDialog("Free Limit Reached.\nUpgrade to list more properties.");
                }
              },
              backgroundColor: canAdd ? thickBlue : Colors.grey[400],
              elevation: canAdd ? 8 : 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              icon: Icon(canAdd ? Icons.add_rounded : Icons.lock_rounded, color: Colors.white, size: 22),
              label: Text("Add Property", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: 0.5)),
            );
          }),
    );
  }

  Future<void> _handleEditWithCooldown(Property prop) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => EditPropertyScreen(property: prop)));
    _refreshProperties(); // <-- Auto-refreshes data when returning
  }

  void _showSortOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(width: 48, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(4))),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text("Sort Properties", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
            ),
            _sortOption("Newest First", "Newest", Icons.access_time_rounded),
            _sortOption("Price: High to Low", "Price High", Icons.trending_down_rounded),
            _sortOption("Price: Low to High", "Price Low", Icons.trending_up_rounded),
          ],
        ),
      ),
    );
  }

  Widget _sortOption(String label, String value, IconData icon) {
    bool isSelected = _sortBy == value;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: isSelected ? thickBlue.withOpacity(0.1) : Colors.grey[100], borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: isSelected ? thickBlue : Colors.grey[500], size: 20),
      ),
      title: Text(label, style: GoogleFonts.poppins(color: isSelected ? thickBlue : const Color(0xFF1E293B), fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600)),
      trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: thickBlue) : null,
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("Delete Listing?", style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 22)),
        content: Text("This action cannot be undone. All data will be permanently removed.", style: GoogleFonts.poppins(color: Colors.grey[700], fontWeight: FontWeight.w500)),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text("Cancel", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.grey[500]))),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () async {
                Navigator.pop(ctx);
                final success = await ApiService.deleteProperty(propId);
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Property deleted", style: GoogleFonts.poppins(fontWeight: FontWeight.bold))));
                  _refreshProperties();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to delete property", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)), backgroundColor: Colors.red));
                }
              },
              child: const Text("Delete", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Future<void> _toggleStatus(Property prop) async {
    String newStatus;
    if (prop.status.toLowerCase() == 'active' || prop.status.toLowerCase() == 'available') {
      newStatus = prop.isForSale ? 'sold' : 'rented_out';
    } else {
      newStatus = 'active';
    }
        
    final success = await ApiService.updatePropertyFields(prop.id, {
      'status': newStatus,
      'isArchived': false
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("Status updated to ${newStatus.toUpperCase()}", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)), 
        backgroundColor: const Color(0xFF10B981)
      ));
      _refreshProperties();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to update status"), backgroundColor: Colors.red));
    }
  }

  Future<void> _toggleArchive(Property prop) async {
    final success = await ApiService.updatePropertyFields(prop.id, {
      'isArchived': !prop.isArchived
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(prop.isArchived ? "Listing Unarchived" : "Listing Archived", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)), 
        backgroundColor: thickBlue
      ));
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

  void _showAssignPopup(BuildContext context, Property property) {
    String selectedTenantId = '';
    final rentCtrl = TextEditingController(text: property.price.toString());
    final startCtrl = TextEditingController(text: DateTime.now().toString().split(' ')[0]);
    bool isSaving = false;
    List<Map<String, dynamic>> tenants = [];
    bool isLoadingTenants = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (isLoadingTenants) {
            ApiService.getTenants(FirebaseAuth.instance.currentUser!.uid).then((t) {
              if (mounted) {
                setModalState(() {
                  tenants = t.where((x) => x['propertyId'] == null).toList();
                  isLoadingTenants = false;
                });
              }
            });
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 24, right: 24, top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Assign Tenant", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                if (isLoadingTenants) const CircularProgressIndicator(color: thickBlue)
                else DropdownButtonFormField<String>(
                  decoration: InputDecoration(labelText: "Select Tenant", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  items: tenants.map((t) => DropdownMenuItem(value: (t['id'] ?? t['_id']).toString(), child: Text(t['name']))).toList(),
                  onChanged: (val) => setModalState(() => selectedTenantId = val ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(controller: rentCtrl, decoration: InputDecoration(labelText: "Monthly Rent", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))), keyboardType: TextInputType.number),
                const SizedBox(height: 12),
                TextField(controller: startCtrl, decoration: InputDecoration(labelText: "Lease Start (YYYY-MM-DD)", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: thickBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: isSaving ? null : () async {
                      if (selectedTenantId.isEmpty) return;
                      setModalState(() => isSaving = true);
                      try {
                        await ApiService.updatePropertyFields(property.id, {'status': 'rented_out', 'tenantId': selectedTenantId});
                        await ApiService.saveTenant({
                          'id': selectedTenantId,
                          'propertyId': property.id,
                          'rentAmount': num.tryParse(rentCtrl.text) ?? property.price,
                          'leaseStart': startCtrl.text,
                          'status': 'active'
                        }, isUpdate: true);
                        Navigator.pop(ctx);
                        _refreshProperties();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Tenant Assigned!"), backgroundColor: Colors.green));
                      } catch(e) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to assign"), backgroundColor: Colors.red));
                      } finally {
                        setModalState(() => isSaving = false);
                      }
                    },
                    child: isSaving ? const CircularProgressIndicator(color: Colors.white) : Text("CONFIRM ASSIGNMENT", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
                  )
                ),
                const SizedBox(height: 24),
              ]
            )
          );
        }
      )
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: thickBlue.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.maps_home_work_rounded, size: 56, color: thickBlue),
          ),
          const SizedBox(height: 24),
          Text("No Properties Found", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
          const SizedBox(height: 8),
          Text("Try changing your filters or add a new listing.", style: GoogleFonts.poppins(color: Colors.grey[500], fontWeight: FontWeight.w500)),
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
  final VoidCallback onArchive; 
  final VoidCallback onAssign;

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
    required this.onAssign,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSoldOrRented = property.status.toLowerCase() == 'sold' || property.status.toLowerCase() == 'rented_out' || property.status.toLowerCase() == 'rented';
    final bool isArchived = property.isArchived;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey[200]!, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8))
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: () => _showModernPropertyPopup(context, property, rawData, onEdit),
                child: Container(
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                    image: DecorationImage(
                      image: (property.images.isNotEmpty)
                          ? CachedNetworkImageProvider(property.images.first)
                          : const AssetImage('assets/images/placeholder.png') as ImageProvider,
                      fit: BoxFit.cover,
                      colorFilter: (isSoldOrRented || isArchived)
                          ? ColorFilter.mode(Colors.grey.withOpacity(0.9), BlendMode.saturation)
                          : null,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isArchived ? const Color(0xFF1E293B) : (isSoldOrRented ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8)],
                  ),
                  child: Text(
                    isArchived ? "ARCHIVED" : (isSoldOrRented ? (property.isForSale ? "SOLD" : "RENTED") : "ACTIVE"),
                    style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 22),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: (val) {
                      if (val == 'assign') {
                        onAssign();
                      } else if (val == 'archive') {
                        onArchive(); 
                      } else if (val == 'delete') {
                        onDelete(); 
                      }
                    },
                    itemBuilder: (context) => [
                      // ONLY show Assign if it's NOT archived, NOT sold/rented, and NOT for sale (meaning it is For Rent)
                      if (!isArchived && !isSoldOrRented && !property.isForSale)
                        PopupMenuItem(
                          value: 'assign',
                          child: Row(
                            children: [
                              const Icon(Icons.vpn_key_rounded, size: 20, color: thickBlue),
                              const SizedBox(width: 12),
                              Text("Assign Tenant", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: thickBlue)),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'archive',
                        child: Row(
                          children: [
                            Icon(isArchived ? Icons.unarchive_rounded : Icons.archive_rounded, size: 20, color: const Color(0xFF0F172A)),
                            const SizedBox(width: 12),
                            Text(isArchived ? "Unarchive" : "Archive", style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(Icons.delete_rounded, size: 20, color: Color(0xFFEF4444)),
                            const SizedBox(width: 12),
                            Text("Delete", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: const Color(0xFFEF4444))),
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
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        property.title,
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5, color: const Color(0xFF0F172A)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: surfaceBg, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        "\$${NumberFormat.compact().format(property.price)}",
                        style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w900, color: thickBlue),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on_rounded, size: 16, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        "${property.location['area'] ?? 'N/A'}, ${property.city}",
                        style: GoogleFonts.poppins(fontSize: 13, color: const Color(0xFF64748B), fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                if (rawData['tenantName'] != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: thickBlueLight.withOpacity(0.5), borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      children: [
                        const Icon(Icons.person_rounded, size: 16, color: thickBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "${rawData['tenantName']}  ·  ${rawData['tenantPhone'] ?? ''}",
                            style: GoogleFonts.poppins(fontSize: 12, color: thickBlue, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: onEdit,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(color: thickBlue.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.edit_rounded, size: 16, color: thickBlue),
                              const SizedBox(width: 6),
                              Text("Edit", style: GoogleFonts.poppins(fontSize: 13, color: thickBlue, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: onViewStats,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(color: const Color(0xFFA855F7).withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(isPro ? Icons.bar_chart_rounded : Icons.lock_rounded, size: 16, color: const Color(0xFFA855F7)),
                              const SizedBox(width: 6),
                              Text("Stats", style: GoogleFonts.poppins(fontSize: 13, color: const Color(0xFFA855F7), fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: GestureDetector(
                        onTap: onToggleStatus,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                              color: isSoldOrRented ? const Color(0xFF10B981) : (property.isForSale ? const Color(0xFFEF4444) : const Color(0xFFF59E0B)),
                              borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(isSoldOrRented ? Icons.arrow_upward_rounded : Icons.check_circle_rounded, size: 16, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(isSoldOrRented ? "Relist" : (property.isForSale ? "Sold" : "Rented"),
                                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w800)),
                            ],
                          ),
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
}

void _showModernPropertyPopup(BuildContext context, Property property, Map<String, dynamic> rawData, VoidCallback onEdit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 250,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    image: DecorationImage(
                      image: property.images.isNotEmpty 
                        ? CachedNetworkImageProvider(property.images.first) 
                        : const AssetImage('assets/images/placeholder.png') as ImageProvider,
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.black.withOpacity(0.7), Colors.transparent],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    ),
                  ),
                ),
                Positioned(
                  top: 20, right: 20,
                  child: IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: Colors.white, size: 24),
                    style: IconButton.styleFrom(backgroundColor: Colors.black45),
                  )
                ),
                Positioned(
                  bottom: 20, left: 20, right: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                            child: Text(property.isForSale ? "FOR SALE" : "FOR RENT", style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: property.status == 'sold' || property.status == 'rented_out' ? Colors.redAccent : Colors.greenAccent, borderRadius: BorderRadius.circular(8)),
                            child: Text(property.status.toUpperCase(), style: GoogleFonts.poppins(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(property.title, style: GoogleFonts.poppins(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.white70, size: 16),
                          const SizedBox(width: 4),
                          Text("${property.location['area'] ?? ''}, ${property.city}", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14)),
                        ],
                      )
                    ],
                  )
                )
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Listed Price", style: GoogleFonts.poppins(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                          Text("\$${NumberFormat.compact().format(property.price)}", style: GoogleFonts.poppins(color: thickBlue, fontSize: 32, fontWeight: FontWeight.w900)),
                        ],
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: thickBlue.withOpacity(0.1), elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onEdit();
                        },
                        icon: const Icon(Icons.edit, color: thickBlue, size: 18),
                        label: Text("Edit", style: GoogleFonts.poppins(color: thickBlue, fontWeight: FontWeight.bold)),
                      )
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(child: _buildInfoCard(Icons.home, "Type", property.type)),
                      const SizedBox(width: 12),
                      Expanded(child: _buildInfoCard(Icons.remove_red_eye, "Views", "0")), // Fixed: Hardcoded to 0 for now
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (property.description.isNotEmpty) ...[
                    Text("Description", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(property.description, style: GoogleFonts.poppins(color: Colors.grey[700], height: 1.6)),
                  ]
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.grey[500], size: 24),
          const SizedBox(height: 12),
          Text(title, style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.bold)),
          Text(value.toUpperCase(), style: GoogleFonts.poppins(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 32),
            Text("Engagement Overview", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: const Color(0xFF0F172A))),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: _detailStat("Total Views", "0", Icons.visibility_rounded, thickBlue, thickBlueLight)),
                const SizedBox(width: 16),
                Expanded(child: _detailStat("Click Rate", "4.2%", Icons.touch_app_rounded, const Color(0xFFA855F7), const Color(0xFFF3E8FF))),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _detailStat("Favorites", "85", Icons.favorite_rounded, const Color(0xFFEF4444), const Color(0xFFFEE2E2))),
                const SizedBox(width: 16),
                Expanded(child: _detailStat("Inquiries", "12", Icons.forum_rounded, const Color(0xFF10B981), const Color(0xFFD1FAE5))),
              ],
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text("Close Dashboard", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _detailStat(String title, String value, IconData icon, Color iconColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey[200]!),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 16),
          Text(value, style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
          Text(title, style: GoogleFonts.poppins(fontSize: 13, color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
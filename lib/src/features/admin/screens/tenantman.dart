import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_screen.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:url_launcher/url_launcher.dart';

// IMPORTANT: Adjust these imports to match your project structure
import 'package:guriup/src/features/admin/screens/addedittenant.dart';
import 'package:guriup/src/features/admin/screens/tenantviewer.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
//import 'package:guriup/src/features/subscription/subscription_screen.dart';

class TenantManagementScreen extends StatefulWidget {
  const TenantManagementScreen({super.key});

  @override
  State<TenantManagementScreen> createState() => _TenantManagementScreenState();
}

class _TenantManagementScreenState extends State<TenantManagementScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = "";
  String _selectedTab = 'All'; // 'All', 'Assigned', 'Unassigned'

  // --- PLAN CHECKING STATE ---
  bool _isLoadingPlan = true;
  bool _isLocked = true;

  // ✅ ADDED: Future for tenants
  Future<List<Map<String, dynamic>>>? _tenantsFuture;

  void _refreshTenants() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      setState(() {
        _tenantsFuture = ApiService.getTenants(uid);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchUserPlanAndCheckLock();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // --- FETCH PLAN LOGIC ---
  Future<void> _fetchUserPlanAndCheckLock() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _isLoadingPlan = false);
      return;
    }

    try {
      // ✅ Fetch Agent details via Supabase API
      final agentData = await ApiService.getAgent(uid);

      if (agentData != null) {
        String tierString = agentData['planTier'] ?? 'free';
        bool isPro = PlanConfig.isPro(PlanConfig.parseTier(tierString));

        if (mounted) {
          setState(() {
            _isLocked = !isPro;
            _isLoadingPlan = false;
          });
          if (isPro) _refreshTenants(); // Trigger tenant fetch if Pro
        }
      } else {
        if (mounted) setState(() => _isLoadingPlan = false);
      }
    } catch (e) {
      debugPrint("Error fetching plan: $e");
      if (mounted) setState(() => _isLoadingPlan = false);
    }
  }

  void _makeCall(String phone) async {
    final Uri url = Uri.parse("tel:$phone");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA);
    final surfaceColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final uid = FirebaseAuth.instance.currentUser?.uid;

    // --- 1. SHOW LOADING ---
    if (_isLoadingPlan) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
            backgroundColor: bgColor,
            elevation: 0,
            leading: const BackButton(color: Colors.grey)),
        body: const Center(
            child: CircularProgressIndicator(color: Color(0xFF2563EB))),
      );
    }

    // --- 2. SHOW LOCKED SCREEN FOR FREE USERS ---
    if (_isLocked) {
      return _buildLockedScreen(bgColor, textColor);
    }

    // --- 3. SHOW FULL TENANT DIRECTORY FOR PRO USERS ---
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          "Tenant Directory",
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddEditTenantScreen()),
              );
            },
            icon: CircleAvatar(
              backgroundColor: const Color(0xFF2563EB).withOpacity(0.1),
              child: const Icon(Icons.person_add_alt_1_rounded,
                  color: Color(0xFF2563EB), size: 20),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // --- SEARCH & TABS ---
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase()),
              style: GoogleFonts.plusJakartaSans(
                  color: textColor, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: "Search by name, phone, or unit...",
                hintStyle: GoogleFonts.plusJakartaSans(color: Colors.grey),
                prefixIcon:
                    const Icon(Icons.search_rounded, color: Colors.grey),
                filled: true,
                fillColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: isDark
                      ? BorderSide.none
                      : BorderSide(color: Colors.grey[200]!),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: isDark
                      ? BorderSide.none
                      : BorderSide(color: Colors.grey[200]!),
                ),
              ),
            ),
          ),

          // --- TABS ---
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: ['All', 'Assigned', 'Unassigned'].map((tab) {
                final isSelected = _selectedTab == tab;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0, bottom: 12.0),
                  child: ChoiceChip(
                    label: Text(tab, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedTab = tab);
                    },
                    selectedColor: const Color(0xFF2563EB),
                    labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.grey[700]),
                    backgroundColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                    side: BorderSide(color: isSelected ? Colors.transparent : Colors.grey[300]!),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              }).toList(),
            ),
          ),

          // --- TENANT LIST API ---
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _tenantsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildSkeletonLoading(isDark);
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return _buildEmptyState();
                }

                // Client-side filtering
                final filteredDocs = snapshot.data!.where((data) {
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final phone = (data['phone'] ?? '').toString().toLowerCase();
                  final unit = (data['unitNumber'] ?? '').toString().toLowerCase();
                  final propertyId = data['propertyId'];
                  
                  final matchesSearch = name.contains(_searchQuery) ||
                      phone.contains(_searchQuery) ||
                      unit.contains(_searchQuery);
                      
                  if (!matchesSearch) return false;
                  
                  final isAssigned = propertyId != null && propertyId.toString().isNotEmpty;
                  if (_selectedTab == 'Assigned') return isAssigned;
                  if (_selectedTab == 'Unassigned') return !isAssigned;
                  return true;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return Center(
                    child: Text(
                      "No tenants match your search.",
                      style: GoogleFonts.plusJakartaSans(color: Colors.grey),
                    ),
                  );
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final data = filteredDocs[index];
                    final docId = data['id'] ?? data['_id'];
                    return _buildTenantCard(
                        context, docId, data, surfaceColor, textColor, isDark);
                  },
                );
              },
            ),
          ),
        ],
      ),
      // --- FLOATING ACTION BUTTON ---
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 4,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text("Add Tenant",
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold, color: Colors.white)),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditTenantScreen()),
          ).then((_) => _refreshTenants()); // ✅ Refresh after adding
        },
      ),
    );
  }

  // --- LOCKED SCREEN UI ---
  Widget _buildLockedScreen(Color bgColor, Color textColor) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: BackButton(color: textColor),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_outline_rounded,
                    size: 64, color: Color(0xFF2563EB)),
              ),
              const SizedBox(height: 32),
              Text(
                "Tenant Management is Locked",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Upgrade to PRO to unlock the full tenant directory, assign tenants to properties, manage ledgers, and automate rent reminders.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SubscriptionScreen()));
                  },
                  child: Text(
                    "UPGRADE TO PRO",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTenantCard(
      BuildContext context,
      String docId,
      Map<String, dynamic> data,
      Color surfaceColor,
      Color textColor,
      bool isDark) {
    final name = data['name'] ?? 'Unknown Tenant';
    final propertyId = data['propertyId'];
    final unit = data['unitNumber'] ?? '';
    final isAssigned = propertyId != null && propertyId.toString().isNotEmpty;
    final assignedText = isAssigned ? "Assigned to Unit $unit" : "Not Assigned";
    final rent = data['rentAmount']?.toString() ?? '0';
    final phone = data['phone'] ?? '';
    final status = data['status'] ?? 'active';

    final isStatusActive = status.toLowerCase() == 'active';
    final statusColor =
        isStatusActive ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
        border: isDark
            ? Border.all(color: Colors.grey[800]!)
            : Border.all(color: Colors.grey[100]!),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            // Open Detailed Viewer
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => TenantViewerScreen(tenantId: docId)),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    // Avatar
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFF2563EB).withOpacity(0.1),
                      child: Text(
                        name.substring(0, 1).toUpperCase(),
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: const Color(0xFF2563EB),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Name & Unit
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: textColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(isAssigned ? Icons.vpn_key_rounded : Icons.meeting_room_rounded,
                                  size: 14, color: isAssigned ? const Color(0xFF2563EB) : Colors.grey[500]),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  assignedText,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: isAssigned ? const Color(0xFF2563EB) : Colors.grey[500],
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Quick Action Menu
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert, color: Colors.grey[400]),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      color: surfaceColor,
                      onSelected: (value) {
                        if (value == 'assign') {
                          _showAssignPopup(context, docId, data);
                        } else if (value == 'unassign') {
                          _unassignTenant(docId, propertyId);
                        } else if (value == 'edit') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AddEditTenantScreen(
                                  tenantId: docId, tenantData: data),
                            ),
                          ).then((_) => _refreshTenants()); 
                        } else if (value == 'call') {
                          _makeCall(phone);
                        } else if (value == 'delete') {
                          _confirmDelete(context, docId);
                        }
                      },
                      itemBuilder: (context) => [
                        if (isAssigned)
                          PopupMenuItem(
                            value: 'unassign',
                            child: Row(children: [
                              const Icon(Icons.link_off_rounded,
                                  size: 18, color: Colors.orange),
                              const SizedBox(width: 12),
                              Text("Unassign Property",
                                  style: TextStyle(color: textColor))
                            ]),
                          )
                        else
                          PopupMenuItem(
                            value: 'assign',
                            child: Row(children: [
                              const Icon(Icons.vpn_key_rounded,
                                  size: 18, color: Colors.blue),
                              const SizedBox(width: 12),
                              Text("Assign to Property",
                                  style: TextStyle(color: textColor))
                            ]),
                          ),
                        PopupMenuItem(
                          value: 'call',
                          child: Row(children: [
                            const Icon(Icons.call,
                                size: 18, color: Colors.green),
                            const SizedBox(width: 12),
                            Text("Call Tenant",
                                style: TextStyle(color: textColor))
                          ]),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(children: [
                            const Icon(Icons.edit,
                                size: 18, color: Colors.blue),
                            const SizedBox(width: 12),
                            Text("Edit Profile",
                                style: TextStyle(color: textColor))
                          ]),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(children: [
                            const Icon(Icons.delete,
                                size: 18, color: Colors.red),
                            const SizedBox(width: 12),
                            Text("Remove Tenant",
                                style: TextStyle(color: Colors.red))
                          ]),
                        ),
                      ],
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),

                // Footer Row: Status & Rent
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                  color: statusColor, shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Text(
                            status.toUpperCase(),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          "Rent: ",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, color: Colors.grey[500]),
                        ),
                        Text(
                          "\$$rent",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unassignTenant(String tenantId, String? propertyId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Unassign Tenant?", style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
        content: const Text("This will remove the property link and mark the property as available."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("CANCEL")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("UNASSIGN", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiService.saveTenant({
        'id': tenantId,
        'propertyId': null,
        'unitNumber': '',
        'rentAmount': 0,
      }, isUpdate: true);

      if (propertyId != null) {
        await ApiService.updatePropertyFields(propertyId, {
          'status': 'available',
          'tenantId': null
        });
      }
      _refreshTenants();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Tenant unassigned"), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Error unassigning tenant"), backgroundColor: Colors.red));
    }
  }

  void _showAssignPopup(BuildContext context, String tenantId, Map<String, dynamic> tenant) {
    String selectedPropId = '';
    final rentCtrl = TextEditingController();
    final startCtrl = TextEditingController(text: DateTime.now().toString().split(' ')[0]);
    bool isSaving = false;
    List<Map<String, dynamic>> properties = [];
    bool isLoadingProps = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (isLoadingProps) {
            ApiService.getProperties(agentId: FirebaseAuth.instance.currentUser!.uid).then((p) {
              if (mounted) {
                setModalState(() {
                  properties = p.where((x) => !x.isForSale && (x.status == 'active' || x.status == 'available')).map((x) => {'id': x.id, 'title': x.title, 'price': x.price}).toList();
                  isLoadingProps = false;
                });
              }
            });
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 24, right: 24, top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Assign Property", style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                if (isLoadingProps) const CircularProgressIndicator()
                else DropdownButtonFormField<String>(
                  decoration: InputDecoration(labelText: "Select Property", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  items: properties.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text("${p['title']} - \$${p['price']}"))).toList(),
                  onChanged: (val) {
                    setModalState(() {
                      selectedPropId = val ?? '';
                      final p = properties.firstWhere((x) => x['id'] == selectedPropId);
                      rentCtrl.text = p['price'].toString();
                    });
                  },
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
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: isSaving ? null : () async {
                      if (selectedPropId.isEmpty) return;
                      setModalState(() => isSaving = true);
                      try {
                        await ApiService.updatePropertyFields(selectedPropId, {'status': 'rented_out', 'tenantId': tenantId});
                        await ApiService.saveTenant({
                          'id': tenantId,
                          'propertyId': selectedPropId,
                          'rentAmount': num.tryParse(rentCtrl.text) ?? 0,
                          'leaseStart': startCtrl.text,
                          'status': 'active'
                        }, isUpdate: true);
                        Navigator.pop(ctx);
                        _refreshTenants();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property Assigned!"), backgroundColor: Colors.green));
                      } catch(e) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to assign"), backgroundColor: Colors.red));
                      } finally {
                        setModalState(() => isSaving = false);
                      }
                    },
                    child: isSaving ? const CircularProgressIndicator(color: Colors.white) : Text("CONFIRM ASSIGNMENT", style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold)),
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

  void _confirmDelete(BuildContext context, String docId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Remove Tenant?",
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
        content: const Text(
            "This action cannot be undone. All tenant records will be permanently deleted."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("CANCEL",
                style: GoogleFonts.plusJakartaSans(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await ApiService.deleteTenant(docId);
              if (success) {
                _refreshTenants();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to delete tenant"), backgroundColor: Colors.red));
              }
            },
            child: Text("DELETE",
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoading(bool isDark) {
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: 4,
      itemBuilder: (context, index) => Container(
        height: 120,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: baseColor, borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_shared_outlined, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            "No Tenants Yet",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Add your first tenant to start managing\nleases, payments, and communications.",
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(color: Colors.grey[500]),
          ),
          const SizedBox(height: 80), // Space for FAB
        ],
      ),
    );
  }
}

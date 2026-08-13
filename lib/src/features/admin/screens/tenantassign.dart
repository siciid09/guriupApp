import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/addedittenant.dart';
import 'package:guriup/src/features/admin/screens/newdash/premium_lock_widget.dart';
import 'package:guriup/src/features/hotels/api_service.dart';

// IMPORTANT: Adjust this import to match where your AddEditTenantScreen is located!
//import 'package:guriup/src/features/tenant/add_edit_tenant.dart';
//import 'package:guriup/src/features/widgets/premium_lock_widget.dart'; // Ensure this exists

class TenantAssignerWidget extends StatelessWidget {
  final bool isPro;
  final String? selectedTenantId;
  final Map<String, dynamic>? selectedTenantData;
  final Function(String? id, Map<String, dynamic>? data) onTenantAssigned;

  const TenantAssignerWidget({
    super.key,
    required this.isPro,
    required this.selectedTenantId,
    required this.selectedTenantData,
    required this.onTenantAssigned,
  });

  @override
  Widget build(BuildContext context) {
    return PremiumLockWidget(
      isLocked: !isPro,
      lockLabel: "Upgrade to PRO to assign and manage tenants.",
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selectedTenantId == null
              ? Colors.blue.withOpacity(0.05)
              : Colors.green.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selectedTenantId == null
                ? Colors.blue.withOpacity(0.3)
                : Colors.green.withOpacity(0.5),
            width: 1.5,
          ),
        ),
        child: selectedTenantId == null
            ? _buildEmptyState(context)
            : _buildAssignedState(context),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.person_add_alt_1_rounded, color: Colors.blue),
            const SizedBox(width: 10),
            Text(
              "No Tenant Assigned",
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold, color: Colors.blue[800]),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: () => _showTenantSelector(context),
            child: const Text("Select or Add Tenant"),
          ),
        ),
      ],
    );
  }

  Widget _buildAssignedState(BuildContext context) {
    final name = selectedTenantData?['name'] ?? 'Unknown Tenant';
    final phone = selectedTenantData?['phone'] ?? 'No Phone';

    return Row(
      children: [
        CircleAvatar(
          backgroundColor: Colors.green,
          radius: 24,
          child: Text(
            name.substring(0, 1).toUpperCase(),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800, fontSize: 16),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                phone,
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.grey[700], fontSize: 13),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => _showTenantSelector(context),
          icon: const Icon(Icons.swap_horiz_rounded, color: Colors.blue),
          tooltip: "Change Tenant",
        ),
        IconButton(
          onPressed: () => onTenantAssigned(null, null),
          icon: const Icon(Icons.close, color: Colors.red),
          tooltip: "Remove Tenant",
        ),
      ],
    );
  }

  void _showTenantSelector(BuildContext parentContext) {
    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      isDismissible: false, // Non-closable by tapping outside
      enableDrag: false, // Non-closable by dragging down
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TenantSelectorModal(
        onSelected: (id, data) {
          onTenantAssigned(id, data);
          Navigator.pop(ctx);
        },
      ),
    );
  }
}

// --- INTERNAL MODAL SHEET WITH SEARCH & AUTO-ASSIGN LOGIC ---
class _TenantSelectorModal extends StatefulWidget {
  final Function(String, Map<String, dynamic>) onSelected;

  const _TenantSelectorModal({required this.onSelected});

  @override
  State<_TenantSelectorModal> createState() => _TenantSelectorModalState();
}

class _TenantSelectorModalState extends State<_TenantSelectorModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // Magic Auto-Assign Logic
  Future<void> _routeToAddTenantAndAutoAssign() async {
    // 1. Go to Add Screen
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const AddEditTenantScreen()));

    // 2. When they come back, find the absolute newest tenant created by this agent
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      // ✅ Use API to fetch tenants, which are sorted by createdAt desc by default
      final tenants = await ApiService.getTenants(uid);

      if (tenants.isNotEmpty) {
        final newest = tenants.first;
        final createdAtStr = newest['createdAt'];
        DateTime? newestTime;
        
        if (createdAtStr != null) {
          newestTime = DateTime.tryParse(createdAtStr.toString());
        }

        // If it was created in the last 2 minutes, it's definitely the one they just made. Auto-assign!
        if (newestTime != null &&
            DateTime.now().difference(newestTime).inMinutes < 2) {
          widget.onSelected(newest['id'] ?? newest['_id'], newest);
        }
      }
    } catch (e) {
      debugPrint("Auto-assign failed: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header with X
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Select Tenant",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.grey),
                )
              ],
            ),
          ),

          // Add New Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: _routeToAddTenantAndAutoAssign,
                icon: const Icon(Icons.add),
                label: Text("Create New Tenant",
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Search by name or phone...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),

          // List of Tenants
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              // ✅ FIXED: Added null-aware operator fallback (?? '')
              future: ApiService.getTenants(uid ?? ''),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("No tenants found. Add one above."));
                }

                // Filter by search query
                final filteredDocs = snapshot.data!.where((data) {
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final phone = (data['phone'] ?? '').toString().toLowerCase();
                  return name.contains(_searchQuery) ||
                      phone.contains(_searchQuery);
                }).toList();

                if (filteredDocs.isEmpty) {
                  return const Center(
                      child: Text("No matching tenants found."));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final data = filteredDocs[index];
                    final id = data['id'] ?? data['_id'];
                    return Card(
                      elevation: 0,
                      color: Colors.grey[50],
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              const Color(0xFF2563EB).withOpacity(0.1),
                          child: const Icon(Icons.person,
                              color: Color(0xFF2563EB)),
                        ),
                        title: Text(data['name'] ?? 'Unknown',
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold)),
                        subtitle: Text(data['phone'] ?? 'No phone'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => widget.onSelected(id, data),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Cancel Button at Bottom
          Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  side: BorderSide(color: Colors.grey[300]!),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text("CANCEL",
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold, color: Colors.grey[700])),
              ),
            ),
          )
        ],
      ),
    );
  }
}

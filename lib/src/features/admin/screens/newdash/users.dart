import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  // --- SEARCH & FILTER STATE ---
  String _searchQuery = "";
  String _statusFilter = "All"; // All, Paid, Free
  final TextEditingController _searchController = TextEditingController();

  // --- CORE SYNC LOGIC: BAN/UNBAN (Clean Reference Architecture) ---
  Future<void> _toggleBanUser(String userId, bool currentBanStatus) async {
    final bool newBanStatus = !currentBanStatus;

    try {
      // ✅ FIX: Complete Bans. Cascade the ban to hide their properties from the public marketplace.
      final batch = FirebaseFirestore.instance.batch();
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(userId);
      batch.update(userRef, {'isBanned': newBanStatus});

      final propsQuery = await FirebaseFirestore.instance
          .collection('property')
          .where('agentId', isEqualTo: userId)
          .get();

      for (var prop in propsQuery.docs) {
        batch.update(prop.reference, {'isArchived': newBanStatus});
      }

      await batch.commit();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                newBanStatus ? 'User & Properties Banned' : 'User Activated')),
      );
    } catch (e) {
      debugPrint("Ban Sync Error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update user: $e')),
      );
    }
  }

  // --- CORE SYNC LOGIC: PRO/FREE UPGRADE (Clean Reference Architecture) ---
  Future<void> _syncUserPlan(
      String userId, String newTier, Timestamp? expiryDate) async {
    final bool isPro = PlanConfig.isPro(PlanConfig.parseTier(newTier));

    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'planTier': newTier,
        'subscriptionStatus': isPro ? 'paid' : 'free',
        'planExpiryDate': expiryDate,
        // ✅ FIX: Removed 'agentVerified: isPro' to separate identity verification from subscription payment
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Agent plan updated to $newTier!')),
      );
    } catch (e) {
      debugPrint("Plan Sync Error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update plan: $e')),
      );
    }
  }

  // --- HELPERS ---
  String _calculateStatus(Map<String, dynamic> data, String docId) {
    String planTier = data['planTier'] ?? 'free';
    if (planTier == 'free') return 'Free';

    Timestamp? expiresAt =
        data['planExpiryDate'] ?? data['subscriptionExpiresAt'];
    if (expiresAt == null || DateTime.now().isAfter(expiresAt.toDate())) {
      // ✅ FIX: Actively sweep and downgrade the user in the database instead of just spoofing the UI
      FirebaseFirestore.instance
          .collection('users')
          .doc(docId)
          .update({'planTier': 'free', 'subscriptionStatus': 'free'});
      return 'Expired';
    }
    return 'Paid';
  }

  // --- DIALOGS & SHEETS ---
  void _openPlanBottomSheet(
      BuildContext context, String docId, String name, String currentTier) {
    String selectedTier =
        (currentTier == 'free' || currentTier.isEmpty) ? 'pro' : currentTier;
    // Default to 1 month from today for new upgrades
    DateTime selectedDate = DateTime.now().add(const Duration(days: 30));

    // Ensure selectedTier is valid for dropdown
    if (!['pro', 'premium', 'agent_pro', 'admin'].contains(selectedTier)) {
      selectedTier = 'pro';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Update Plan for $name",
                  style: GoogleFonts.poppins(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: selectedTier,
                decoration: InputDecoration(
                  labelText: "Select Plan Tier",
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                items: const [
                  DropdownMenuItem(value: 'pro', child: Text("Pro")),
                  DropdownMenuItem(value: 'premium', child: Text("Premium")),
                  DropdownMenuItem(
                      value: 'agent_pro', child: Text("Agent Pro")),
                  DropdownMenuItem(value: 'admin', child: Text("Admin")),
                ],
                onChanged: (val) => setSheetState(() => selectedTier = val!),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setSheetState(() => selectedDate = picked);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: "Plan Expiry Date",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(DateFormat('MMM dd, yyyy').format(selectedDate),
                          style: GoogleFonts.poppins(fontSize: 14)),
                      const Icon(Icons.calendar_today,
                          size: 18, color: Colors.blue)
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        _syncUserPlan(docId, 'free', null);
                        Navigator.pop(ctx);
                      },
                      child: Text("Downgrade to Free",
                          style:
                              GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        _syncUserPlan(docId, selectedTier,
                            Timestamp.fromDate(selectedDate));
                        Navigator.pop(ctx);
                      },
                      child: Text("Update Plan",
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar:
          AppBar(backgroundColor: Colors.white, elevation: 0, toolbarHeight: 0),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allDocs = snapshot.data!.docs;
          int paid = 0, free = 0;
          for (var doc in allDocs) {
            _calculateStatus(doc.data() as Map<String, dynamic>, doc.id) ==
                    'Paid'
                ? paid++
                : free++;
          }

          final filtered = allDocs.where((doc) {
            final d = doc.data() as Map<String, dynamic>;
            final String search =
                "${d['name']} ${d['email']} ${d['phone']} ${d['agencyName'] ?? ''} ${d['hotelName'] ?? ''}"
                    .toLowerCase();
            final String status = _calculateStatus(d, doc.id);
            return search.contains(_searchQuery.toLowerCase()) &&
                (_statusFilter == "All" || _statusFilter == status);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _box("Total: ${allDocs.length}", Colors.blue),
                    _box("Paid: $paid", Colors.green),
                    _box("Free: $free", Colors.grey),
                    SizedBox(
                      width: MediaQuery.of(context).size.width > 700
                          ? 300
                          : double.infinity,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                            hintText: "Search Name, Email, Phone...",
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none)),
                      ),
                    ),
                    _filters(),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final d = filtered[index].data() as Map<String, dynamic>;
                    final bool isBanned = d['isBanned'] ?? false;
                    final status = _calculateStatus(d, filtered[index].id);

                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: Colors.grey[200]!)),
                      color: isBanned ? Colors.red[50] : Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(d['name'] ?? "User",
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15)),
                                      Text(
                                          "${d['email'] ?? ''} • ${d['phone'] ?? ''}",
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600])),
                                      if (d['agencyName'] != null ||
                                          d['hotelName'] != null)
                                        Text(
                                            "Managed: ${d['agencyName'] ?? d['hotelName']}",
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.purple,
                                                fontWeight: FontWeight.bold)),
                                    ])),
                                _badge(status),
                              ],
                            ),
                            const Divider(height: 20),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  DropdownButton<String>(
                                    value: [
                                      'user',
                                      'reagent',
                                      'hoadmin',
                                      'admin'
                                    ].contains(d['role'])
                                        ? d['role']
                                        : 'user',
                                    underline: const SizedBox(),
                                    isDense: true,
                                    items: const [
                                      DropdownMenuItem(
                                          value: 'user', child: Text("User")),
                                      DropdownMenuItem(
                                          value: 'reagent',
                                          child: Text("Agent")),
                                      DropdownMenuItem(
                                          value: 'hoadmin',
                                          child: Text("Hotel")),
                                      DropdownMenuItem(
                                          value: 'admin', child: Text("Admin")),
                                    ],
                                    onChanged: (v) => FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(filtered[index].id)
                                        .update({'role': v}),
                                  ),
                                  const SizedBox(width: 12),
                                  _btn(
                                      Icons.star,
                                      "Plan",
                                      Colors.blue,
                                      () => _openPlanBottomSheet(
                                          context,
                                          filtered[index].id,
                                          d['name'] ?? "User",
                                          d['planTier'] ?? 'free')),
                                  _btn(
                                      isBanned ? Icons.lock_open : Icons.block,
                                      isBanned ? "Unban" : "Ban",
                                      isBanned ? Colors.green : Colors.red,
                                      () => _toggleBanUser(
                                          filtered[index].id, isBanned)),
                                  _btn(Icons.delete_outline, "Del",
                                      Colors.grey[600]!, () {
                                    FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(filtered[index].id)
                                        .delete();
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _box(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(t,
          style:
              TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13)));

  Widget _badge(String s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: (s == 'Paid' ? Colors.green : Colors.grey).withOpacity(0.1),
          borderRadius: BorderRadius.circular(6)),
      child: Text(s,
          style: TextStyle(
              color: s == 'Paid' ? Colors.green : Colors.grey,
              fontWeight: FontWeight.bold,
              fontSize: 11)));

  Widget _btn(IconData i, String l, Color c, VoidCallback o) => TextButton.icon(
      onPressed: o,
      icon: Icon(i, size: 16, color: c),
      label: Text(l,
          style:
              TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)));

  Widget _filters() => Row(
      mainAxisSize: MainAxisSize.min,
      children: ["All", "Paid", "Free"]
          .map((t) => Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ChoiceChip(
                  label: Text(t,
                      style: TextStyle(
                          fontSize: 12,
                          color: _statusFilter == t
                              ? Colors.white
                              : Colors.black)),
                  selected: _statusFilter == t,
                  onSelected: (v) => setState(() => _statusFilter = t),
                  selectedColor: Colors.blue)))
          .toList());
}

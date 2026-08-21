import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/api_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class TenantViewerScreen extends StatefulWidget {
  final String tenantId;

  const TenantViewerScreen({super.key, required this.tenantId});

  @override
  State<TenantViewerScreen> createState() => _TenantViewerScreenState();
}

class _TenantViewerScreenState extends State<TenantViewerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- COMMUNICATOR ENGINE ---
  void _makeCall(String phone) async {
    final Uri url = Uri.parse("tel:$phone");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  void _sendSMS(String phone, String name, String unit, String amount) async {
    final String message =
        "Hello $name, this is a friendly reminder that your rent of \$$amount for Unit $unit is due soon. Thank you!";
    final Uri url =
        Uri.parse("sms:$phone?body=${Uri.encodeComponent(message)}");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  void _sendWhatsApp(
      String phone, String name, String unit, String amount) async {
    // Sanitize phone number for global format if necessary
    final String message =
        "Hello *$name* 👋,\n\nThis is a rent reminder for *Unit $unit*. Your monthly payment of *\$$amount* is due. Please let us know if you have any questions.\n\nThank you!";
    final Uri url =
        Uri.parse("https://wa.me/$phone?text=${Uri.encodeComponent(message)}");
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA);
    final surfaceColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: ApiService.getTenants(uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
              backgroundColor: bgColor,
              body: const Center(
                  child: CircularProgressIndicator(color: Color(0xFF2563EB))));
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Scaffold(
              backgroundColor: bgColor,
              body: const Center(
                  child: Text("Tenant records could not be found.")));
        }

        final tenants = snapshot.data!;
        final data = tenants.firstWhere(
          (t) => t['id'] == widget.tenantId || t['_id'] == widget.tenantId, 
          orElse: () => <String, dynamic>{}
        );

        if (data.isEmpty) {
          return Scaffold(
              backgroundColor: bgColor,
              body: const Center(
                  child: Text("Tenant records could not be found.")));
        }

        final String name = data['name'] ?? 'Tenant';
        final String phone = data['phone'] ?? '';
        final String email = data['email'] ?? 'No email provided';
        final String unit = data['unitNumber'] ?? 'N/A';
        final String rent = (data['rentAmount'] ?? 0).toString();
        final String deposit = (data['depositAmount'] ?? 0).toString();
        final Map<String, dynamic> guarantor = data['guarantor'] ?? {};

        // Date calculations from JSON strings
        final DateTime start = data['leaseStart'] != null ? DateTime.tryParse(data['leaseStart'].toString()) ?? DateTime.now() : DateTime.now();
        final DateTime end = data['leaseEnd'] != null ? DateTime.tryParse(data['leaseEnd'].toString()) ?? DateTime.now() : DateTime.now();
        final String nextDueDate = DateFormat('MMM dd, yyyy').format(
            DateTime(DateTime.now().year, DateTime.now().month + 1, start.day));

        return Scaffold(
          backgroundColor: bgColor,
          body: CustomScrollView(
            slivers: [
              // 1. DYNAMIC FLUID PROFILE HEADER
              SliverAppBar(
                expandedHeight: 240,
                pinned: true,
                backgroundColor:
                    isDark ? const Color(0xFF1F2937) : const Color(0xFF2563EB),
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.edit_note_rounded,
                        color: Colors.white, size: 28),
                    onPressed: () => _showEditProfileModal(
                        context, widget.tenantId, data, isDark), // ✅ FIXED: Uses widget.tenantId instead of snapshot
                  )
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [
                                    const Color(0xFF374151),
                                    const Color(0xFF111827)
                                  ]
                                : [
                                    const Color(0xFF3B82F6),
                                    const Color(0xFF1D4ED8)
                                  ],
                          ),
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 50),
                          CircleAvatar(
                            radius: 42,
                            backgroundColor: Colors.white.withOpacity(0.2),
                            child: CircleAvatar(
                              radius: 38,
                              backgroundColor: surfaceColor,
                              child: Text(name.substring(0, 1).toUpperCase(),
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF2563EB))),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(name,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                          Text("Unit $unit • Rent Active",
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: Colors.white.withOpacity(0.8),
                                  fontWeight: FontWeight.w500)),
                        ],
                      )
                    ],
                  ),
                ),
              ),

              // 2. STICKY TAB NAVIGATOR BAR
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverTabBarDelegate(
                  TabBar(
                    controller: _tabController,
                    labelColor: const Color(0xFF2563EB),
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: const Color(0xFF2563EB),
                    indicatorSize: TabBarIndicatorSize.label,
                    tabs: const [
                      Tab(text: "Overview"),
                      Tab(text: "Ledger"),
                      Tab(text: "Guarantor"),
                    ],
                  ),
                  surfaceColor,
                ),
              ),

              // 3. CORE VIEWER BODY CONTAINER
              SliverFillRemaining(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // TAB 1: OVERVIEW & QUICK ACTIONS
                    ListView(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        _buildActionHub(phone, name, unit, rent, isDark),
                        const SizedBox(height: 24),
                        _buildSectionLabel("Lease Matrix", textColor),
                        const SizedBox(height: 12),
                        _buildMatrixGrid(rent, deposit, nextDueDate, start, end,
                            surfaceColor, isDark),
                        const SizedBox(height: 24),
                        _buildSectionLabel("Contact Dossier", textColor),
                        const SizedBox(height: 12),
                        _buildContactCard(phone, email, surfaceColor, isDark),
                      ],
                    ),

                    // TAB 2: LEDGER (INVOICES & PAYMENT HISTORY)
                    _buildLedgerTab(widget.tenantId, surfaceColor, isDark),

                    // TAB 3: GUARANTOR DOSSIER
                    _buildGuarantorTab(guarantor, surfaceColor, isDark),
                  ],
                ),
              )
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // MODULES & UI COMPONENT ARCHITECTURE
  // ===========================================================================

  Widget _buildActionHub(
      String phone, String name, String unit, String rent, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildActionButton("Call", Icons.phone_forwarded_rounded,
            const Color(0xFF10B981), () => _makeCall(phone)),
        _buildActionButton("SMS Reminder", Icons.chat_bubble_outline_rounded,
            const Color(0xFF3B82F6), () => _sendSMS(phone, name, unit, rent)),
        _buildActionButton(
            "WhatsApp",
            Icons.rocket_launch_rounded,
            const Color(0xFF22C55E),
            () => _sendWhatsApp(phone, name, unit, rent)),
      ],
    );
  }

  Widget _buildActionButton(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 16, color: Colors.white),
          label: Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 0,
          ),
        ),
      ),
    );
  }

  Widget _buildMatrixGrid(String rent, String deposit, String due,
      DateTime start, DateTime end, Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cardColor, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMatrixItem(
                  "Monthly Rent", "\$$rent", const Color(0xFF2563EB)),
              _buildMatrixItem(
                  "Security Deposit", "\$$deposit", const Color(0xFF6366F1)),
            ],
          ),
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMatrixItem("Next Due Date", due, const Color(0xFFF59E0B)),
              _buildMatrixItem(
                  "Lease Expiry",
                  DateFormat('MMM dd, yyyy').format(end),
                  const Color(0xFFEF4444)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMatrixItem(String title, String value, Color highlight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16, fontWeight: FontWeight.w800, color: highlight)),
      ],
    );
  }

  Widget _buildContactCard(
      String phone, String email, Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cardColor, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.phone_iphone_rounded, color: Colors.grey),
              const SizedBox(width: 14),
              Text(phone,
                  style:
                      GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.alternate_email_rounded, color: Colors.grey),
              const SizedBox(width: 14),
              Text(email,
                  style:
                      GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerTab(String tenantId, Color cardColor, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_rounded, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text("No Ledger Records", style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text("Invoices and payment history will appear here once generated.", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
        ],
      ),
    );
  }

  Widget _buildInvoiceRow(String id, String label, String status, String amt,
      Color statusColor, Color cardColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: cardColor, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          CircleAvatar(
              backgroundColor: statusColor.withOpacity(0.1),
              child: Icon(Icons.receipt_long_rounded, color: statusColor)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold, fontSize: 14)),
                Text(id,
                    style: const TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(amt,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800, fontSize: 14)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(status,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
              )
            ],
          )
        ],
      ),
    );
  }

  Widget _buildGuarantorTab(
      Map<String, dynamic> guarantor, Color cardColor, bool isDark) {
    if (guarantor.isEmpty || guarantor['name'] == '') {
      return const Center(
          child: Text("No guarantor assigned to this tenant ledger."));
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: cardColor, borderRadius: BorderRadius.circular(24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(guarantor['name'] ?? 'N/A',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Text("Relation: ${guarantor['relation'] ?? 'N/A'}",
                  style: const TextStyle(color: Colors.grey, fontSize: 13)),
              const Divider(height: 30),
              _buildDetailRow(
                  Icons.phone, "Phone Number", guarantor['phone'] ?? 'N/A'),
              const SizedBox(height: 12),
              _buildDetailRow(Icons.badge, "National ID Document",
                  guarantor['idNumber'] ?? 'N/A'),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String val) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
            Text(val,
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        )
      ],
    );
  }

  Widget _buildSectionLabel(String t, Color color) => Text(t,
      style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color.withOpacity(0.4),
          letterSpacing: 1.1));

  // --- INTERACTIVE PROFILE EDITOR OVERLAY ---
  void _showEditProfileModal(BuildContext context, String docId,
      Map<String, dynamic> currentData, bool isDark) {
    final nameCtrl = TextEditingController(text: currentData['name']);
    final phoneCtrl = TextEditingController(text: currentData['phone']);
    final emailCtrl = TextEditingController(text: currentData['email']);
    final rentCtrl =
        TextEditingController(text: currentData['rentAmount']?.toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text("Edit Tenant File",
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                children: [
                  _buildModalTextField(
                      "Full Name", nameCtrl, Icons.person, isDark),
                  const SizedBox(height: 16),
                  _buildModalTextField(
                      "Phone Number", phoneCtrl, Icons.phone, isDark),
                  const SizedBox(height: 16),
                  _buildModalTextField("Email", emailCtrl, Icons.email, isDark),
                  const SizedBox(height: 16),
                  _buildModalTextField(
                      "Rent Base (\$_)", rentCtrl, Icons.attach_money, isDark),
                ],
              ),
            ),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16))),
                onPressed: () async {
                  final success = await ApiService.saveTenant({
                    'id': docId,
                    'name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'email': emailCtrl.text.trim(),
                    'rentAmount': num.tryParse(rentCtrl.text.trim()) ?? currentData['rentAmount'],
                  }, isUpdate: true);
                  
                  if (context.mounted) {
                     Navigator.pop(ctx);
                     setState(() {}); // ✅ Refresh the FutureBuilder to show new data
                  }
                },
                child: Text("APPLY PROFILE MODIFICATIONS",
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildModalTextField(
      String label, TextEditingController ctrl, IconData icon, bool isDark) {
    return TextField(
      controller: ctrl,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8F9FA),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
      ),
    );
  }
}

// ===========================================================================
// SEAMLESS APPBAR PERSISTENCE SCROLL COMPANION
// ===========================================================================
class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color baseColor;

  _SliverTabBarDelegate(this.tabBar, this.baseColor);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: baseColor, child: tabBar);
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) => false;
}

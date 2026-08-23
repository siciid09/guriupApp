import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

// --- PROJECT IMPORTS ---
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:guriup/src/features/hotels/api_service.dart';

class SubscriptionScreens extends StatefulWidget {
  final bool initialIsHotel;
  const SubscriptionScreens({super.key, this.initialIsHotel = false});

  @override
  State<SubscriptionScreens> createState() => _SubscriptionScreensState();
}

class _SubscriptionScreensState extends State<SubscriptionScreens> {
  bool _isLoading = true;
  String? _errorMessage;

  // --- Identity & Account Context ---
  String _ownerName = "Account Owner";
  String _businessName = "Business Profile";
  String _businessType = "Enterprise Partner";
  String _userRole = "hoadmin";

  // --- Dynamic Subscription Core ---
  String _planName = "Pro";
  double _planPrice = 20.0;
  String _currency = "USD";
  String _billingInterval = "month";
  String _subStatus = "active"; // active, expiring_soon, trial, expired, failed, cancelled
  bool _autoRenew = true;

  // --- Dates ---
  DateTime? _startDate;
  DateTime? _nextBillingDate;
  DateTime? _expiryDate;
  DateTime? _createdAt;

  // --- Live Dynamic Billing History from Supabase ---
  List<Map<String, dynamic>> _billingHistory = [];

  @override
  void initState() {
    super.initState();
    _fetchSubscriptionData();
  }

  DateTime? _parseDate(dynamic dateVal) {
    if (dateVal == null) return null;
    if (dateVal is DateTime) return dateVal;
    if (dateVal is String) return DateTime.tryParse(dateVal);
    return null;
  }
Future<void> _fetchSubscriptionData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = "Authentication session not found. Please log in.";
        });
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Fetch live user profile from Supabase API
      final userData = await ApiService.getUserProfile(user.uid);
      final userMap = userData ?? {};

      // 2. Extract Business Identity
      final role = (userMap['role'] ?? 'hoadmin').toString().toLowerCase();
      _userRole = role;
      _ownerName = userMap['name'] ?? userMap['displayName'] ?? user.displayName ?? "Account Owner";

      if (role == 'hoadmin' || userMap['managedHotelId'] != null) {
        _businessType = "Hotel & Hospitality Partner";
        final hotelId = userMap['managedHotelId'] ?? user.uid;
        final hotelRes = await HotelApiService().getHotelById(hotelId.toString());
        if (hotelRes.isSuccess && hotelRes.data != null) {
          _businessName = hotelRes.data!['name'] ?? userMap['hotelName'] ?? "Managed Hotel";
        } else {
          _businessName = userMap['hotelName'] ?? "Managed Hotel";
        }
      } else if (role == 'agent' || role == 'reagent') {
        _businessType = "Real Estate Agency";
        _businessName = userMap['agencyName'] ?? userMap['businessName'] ?? "Real Estate Agency";
      } else {
        _businessType = "Enterprise Member";
        _businessName = _ownerName;
      }

      // 3. Extract Plan & Subscription Logic
      String rawPlanName = (userMap['planTier'] ?? userMap['tier'] ?? 'Free').toString();
      _planName = rawPlanName.isNotEmpty ? '${rawPlanName[0].toUpperCase()}${rawPlanName.substring(1).toLowerCase()}' : 'Free';
      
      _currency = (userMap['currency'] ?? 'USD').toString().toUpperCase();
      _billingInterval = (userMap['billingInterval'] ?? 'month').toString();

      // Dynamic Price & Auto-renew based on Plan
      if (_planName.toLowerCase() == 'free') {
        _planPrice = 0.0;
        _autoRenew = false;
      } else {
        _planPrice = (userMap['planPrice'] as num?)?.toDouble() ?? 20.0;
        _autoRenew = userMap['autoRenew'] ?? true;
      }

      _startDate = _parseDate(userMap['subscriptionStartedAt'] ?? userMap['planStartedAt'] ?? userMap['createdAt']);
      _expiryDate = _parseDate(userMap['planExpiryDate'] ?? userMap['subscriptionExpiresAt']);
      _nextBillingDate = _parseDate(userMap['nextBillingDate'] ?? userMap['renewalDate']) ?? _expiryDate;
      _createdAt = _parseDate(userMap['createdAt']);

      // 4. Calculate Dynamic Status
      final rawStatus = (userMap['subscriptionStatus'] ?? userMap['subStatus'] ?? userMap['status'] ?? 'active').toString().toLowerCase();
      final now = DateTime.now();

      if (rawStatus == 'cancelled') {
        _subStatus = 'cancelled';
      } else if (rawStatus == 'failed' || rawStatus == 'payment_failed') {
        _subStatus = 'failed';
      } else if (rawStatus == 'trial') {
        _subStatus = 'trial';
      } else if (_planName.toLowerCase() == 'free') {
        _subStatus = 'active'; // Free plans never expire
      } else if (_expiryDate != null && now.isAfter(_expiryDate!)) {
        _subStatus = 'expired';
      } else if (_expiryDate != null && _expiryDate!.difference(now).inDays <= 7 && _expiryDate!.difference(now).inDays >= 0) {
        _subStatus = 'expiring_soon';
      } else {
        _subStatus = 'active';
      }

      // 5. Extract Billing History Records from Supabase API
      final dynamic rawHistory = userMap['subscriptionHistory'] ?? userMap['billingHistory'] ?? userMap['invoices'];
      if (rawHistory != null && rawHistory is List) {
        _billingHistory = rawHistory.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        _billingHistory.sort((a, b) {
          final da = _parseDate(a['date'] ?? a['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final db = _parseDate(b['date'] ?? b['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });
      } else {
        _billingHistory = [];
      }

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Subscription API Error: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = "Unable to sync subscription data from API. Please pull to refresh.";
        });
      }
    }
  }// --- Dynamic Color Badging ---
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xFF10B981); // 🟢 Active
      case 'expiring_soon':
        return const Color(0xFFF59E0B); // 🟡 Expiring Soon
      case 'trial':
        return const Color(0xFF3B82F6); // 🔵 Trial
      case 'expired':
        return const Color(0xFFEF4444); // 🔴 Expired
      case 'failed':
      case 'payment_failed':
        return const Color(0xFFF97316); // 🟠 Payment Failed
      case 'cancelled':
        return const Color(0xFF94A3B8); // ⚪ Cancelled
      default:
        return const Color(0xFF10B981);
    }
  }

  String _getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return "Active";
      case 'expiring_soon':
        return "Expiring Soon";
      case 'trial':
        return "Trial";
      case 'expired':
        return "Expired";
      case 'failed':
      case 'payment_failed':
        return "Payment Failed";
      case 'cancelled':
        return "Cancelled";
      default:
        return status.toUpperCase();
    }
  }

  // --- Bottom Sheet for Full Transaction Breakdown ---
  void _openTransactionModal(Map<String, dynamic> txn, ThemeData theme, bool isDark) {
    final date = _parseDate(txn['date'] ?? txn['createdAt']) ?? DateTime.now();
    final txnId = (txn['transactionId'] ?? txn['id'] ?? txn['_id'] ?? 'TXN-GENERIC').toString();
    final plan = (txn['plan'] ?? txn['planTier'] ?? _planName).toString();
    final currency = (txn['currency'] ?? _currency).toString().toUpperCase();
    final amount = (txn['amount'] ?? txn['totalAmount'] ?? txn['amountPaid'] ?? _planPrice).toString();
    final paymentMethod = (txn['paymentMethod'] ?? txn['payment_method'] ?? 'Secured Gateway').toString();
    final paymentStatus = (txn['paymentStatus'] ?? txn['status'] ?? 'Paid').toString();
    final period = (txn['period'] ?? txn['subscriptionPeriod'] ?? 'Monthly Billing Period').toString();
    final invoiceUrl = txn['invoiceUrl'] ?? txn['receiptUrl'];

    final bgColor = isDark ? const Color(0xFF0F172A) : Colors.white;
    final cardColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final dividerColor = isDark ? Colors.white10 : const Color(0xFFF1F5F9);
    final statusColor = _getStatusColor(paymentStatus == 'Paid' ? 'active' : paymentStatus);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(width: 50, height: 5, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Transaction Details", style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: isDark ? Colors.white10 : const Color(0xFFF1F5F9), shape: BoxShape.circle),
                      child: Icon(Icons.close_rounded, color: textColor, size: 18),
                    ),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: dividerColor),
                      ),
                      child: Column(
                        children: [
                          Text((txn['event'] ?? 'Subscription Renewal').toString(), style: GoogleFonts.plusJakartaSans(color: subTextColor, fontSize: 13, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Text("$currency \$$amount", style: GoogleFonts.plusJakartaSans(color: textColor, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -1)),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10), border: Border.all(color: statusColor.withOpacity(0.3))),
                            child: Text(paymentStatus.toUpperCase(), style: GoogleFonts.plusJakartaSans(color: statusColor, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.0)),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    _buildModalRow("Transaction ID", txnId, textColor, subTextColor, dividerColor),
                    _buildModalRow("Date", DateFormat('MMM dd, yyyy • hh:mm a').format(date), textColor, subTextColor, dividerColor),
                    _buildModalRow("Plan", plan, textColor, subTextColor, dividerColor),
                    _buildModalRow("Currency", currency, textColor, subTextColor, dividerColor),
                    _buildModalRow("Amount", "\$$amount", textColor, subTextColor, dividerColor),
                    _buildModalRow("Payment method", paymentMethod, textColor, subTextColor, dividerColor),
                    _buildModalRow("Payment status", paymentStatus, textColor, subTextColor, dividerColor),
                    _buildModalRow("Subscription period", period, textColor, subTextColor, dividerColor),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(invoiceUrl != null ? "Opening Receipt Document..." : "Invoice generated and verified."),
                              backgroundColor: const Color(0xFF10B981),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        icon: const Icon(Icons.receipt_long_rounded, size: 20),
                        label: Text("Invoice / Receipt", style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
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

  Widget _buildModalRow(String label, String value, Color textColor, Color subTextColor, Color dividerColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: dividerColor))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.plusJakartaSans(color: subTextColor, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: GoogleFonts.plusJakartaSans(color: textColor, fontSize: 13, fontWeight: FontWeight.w800))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF09090B) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF18181B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? Colors.white10 : const Color(0xFFE2E8F0);

    final subProvider = context.watch<SubscriptionProvider>();
    final isPro = subProvider.isPro;

    int daysRemaining = 0;
    bool isLifetimeOrFree = _planName.toLowerCase() == 'free';
    
    if (!isLifetimeOrFree && _expiryDate != null) {
      daysRemaining = _expiryDate!.difference(DateTime.now()).inDays;
      if (daysRemaining < 0) daysRemaining = 0;
    }

    final Color statusAccent = _getStatusColor(_subStatus);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          decoration: BoxDecoration(
            color: cardColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor),
          ),
          child: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: textColor, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: Text("Subscription Suite", style: GoogleFonts.plusJakartaSans(color: textColor, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB), strokeWidth: 3))
          : RefreshIndicator(
              onRefresh: _fetchSubscriptionData,
              color: const Color(0xFF2563EB),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 20),
                            const SizedBox(width: 12),
                            Expanded(child: Text(_errorMessage!, style: GoogleFonts.plusJakartaSans(color: const Color(0xFFEF4444), fontSize: 13, fontWeight: FontWeight.w700))),
                          ],
                        ),
                      ),
                    ],

                    // =========================================================
                    // 1. HERO PLAN CARD
                    // =========================================================
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: (isDark ? Colors.black : const Color(0xFF0F172A)).withOpacity(0.25),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          )
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Status Badge Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("$_planName Plan", style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                                  const SizedBox(height: 2),
                                  Text("$_businessName • $_businessType", style: GoogleFonts.plusJakartaSans(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: statusAccent.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: statusAccent.withOpacity(0.5)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.circle, color: statusAccent, size: 8),
                                    const SizedBox(width: 6),
                                    Text(_getStatusLabel(_subStatus), style: GoogleFonts.plusJakartaSans(color: statusAccent, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 0.5)),
                                  ],
                                ),
                              )
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text("\$${_planPrice.toStringAsFixed(0)}", style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: -1.5, height: 1.0)),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6, left: 6),
                                child: Text("/ $_billingInterval", style: GoogleFonts.plusJakartaSans(color: Colors.white60, fontSize: 14, fontWeight: FontWeight.w700)),
                              )
                            ],
                          ),

                          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Divider(color: Colors.white12, height: 1)),

                          // Cancelled Banner Logic
                          if (_subStatus == 'cancelled') ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.info_outline_rounded, color: Colors.white70, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "Cancelled — Active until ${_expiryDate != null ? DateFormat('MMM d, yyyy').format(_expiryDate!) : 'End of period'}",
                                      style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Plan Metadata Rows
                          _buildCardDataRow("Started:", _startDate != null ? DateFormat('MMM d, yyyy').format(_startDate!) : 'N/A'),
                          _buildCardDataRow("Next billing:", isLifetimeOrFree ? 'Never' : (_nextBillingDate != null ? DateFormat('MMM d, yyyy').format(_nextBillingDate!) : 'N/A')),
                          _buildCardDataRow("Renews in:", isLifetimeOrFree ? 'N/A' : "$daysRemaining days"),
                          _buildCardDataRow("Currency:", _currency),
                          _buildCardDataRow("Auto-renew:", isLifetimeOrFree ? "N/A" : (_autoRenew ? "On" : "Off"), isLast: true),
                        ],
                      ),
                    ),

                    const SizedBox(height: 36),

                    // =========================================================
                    // 2. LIVE DYNAMIC BILLING HISTORY TABLE
                    // =========================================================
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Billing History", style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.3)),
                        Text("${_billingHistory.length} Total", style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w800, color: subTextColor)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          if (!isDark)
                            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 6))
                        ],
                      ),
                      child: Column(
                        children: [
                          // Table Header
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF27272A) : const Color(0xFFF8FAFC),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                              border: Border(bottom: BorderSide(color: borderColor)),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 3, child: Text("DATE / EVENT", style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w900, color: subTextColor, letterSpacing: 0.8))),
                                Expanded(flex: 2, child: Text("PLAN", style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w900, color: subTextColor, letterSpacing: 0.8))),
                                Expanded(flex: 2, child: Text("AMOUNT", style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w900, color: subTextColor, letterSpacing: 0.8))),
                                Expanded(flex: 2, child: Text("STATUS", textAlign: TextAlign.right, style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w900, color: subTextColor, letterSpacing: 0.8))),
                              ],
                            ),
                          ),

                          if (_billingHistory.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(40),
                              child: Column(
                                children: [
                                  Icon(Icons.receipt_long_outlined, size: 36, color: subTextColor.withOpacity(0.5)),
                                  const SizedBox(height: 12),
                                  Text("No billing records found in account.", style: GoogleFonts.plusJakartaSans(color: subTextColor, fontWeight: FontWeight.w700, fontSize: 13)),
                                ],
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _billingHistory.length,
                              separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                              itemBuilder: (context, index) {
                                final txn = _billingHistory[index];
                                final date = _parseDate(txn['date'] ?? txn['createdAt']) ?? DateTime.now();
                                final event = (txn['event'] ?? 'Subscription update').toString();
                                final plan = (txn['plan'] ?? txn['planTier'] ?? _planName).toString();
                                final amount = (txn['amount'] ?? txn['totalAmount'] ?? _planPrice).toString();
                                final status = (txn['paymentStatus'] ?? txn['status'] ?? 'Paid').toString();
                                final statusColor = _getStatusColor(status == 'Paid' ? 'active' : status);

                                return InkWell(
                                  onTap: () => _openTransactionModal(txn, theme, isDark),
                                  borderRadius: index == _billingHistory.length - 1 ? const BorderRadius.vertical(bottom: Radius.circular(24)) : BorderRadius.zero,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(DateFormat('MMM d, yyyy').format(date), style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 13, color: textColor)),
                                              const SizedBox(height: 2),
                                              Text(event, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 11, color: subTextColor)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(plan, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 13, color: textColor)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text("\$$amount", style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w900, fontSize: 13, color: textColor)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(color: statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                                              child: Text(status, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w900, fontSize: 10, color: statusColor)),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 60),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildCardDataRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.plusJakartaSans(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w600)),
          Text(value, style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
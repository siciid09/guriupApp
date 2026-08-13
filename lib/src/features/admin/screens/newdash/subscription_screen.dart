import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/newdash/payment.dart';
//import 'package:guriup/src/features/payment/payment.dart'; // Import the PaymentPage we created

class SubscriptionScreen extends StatefulWidget {
  final bool initialIsHotel;

  const SubscriptionScreen({super.key, this.initialIsHotel = false});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialIsHotel ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- NAVIGATION TO PAYMENT PAGE ---
  void _navigateToPayment(
      BuildContext context, String planType, double amount, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentPage(
          amount: amount,
          planId: planType == 'agent' ? 'agent_premium' : 'hotel_premium',
          planName: title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          "Upgrade Plan",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF0164E5),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF0164E5),
          indicatorWeight: 3,
          labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: "For Agents"),
            Tab(text: "For Hotels"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // --- AGENT PLAN ---
          _buildPlanPage(
            title: "Real Estate Pro",
            price: "\$10",
            period: "/ month",
            type: "agent",
            amountValue: 10.0,
            features: [
              // Original 6
              {"text": "Top of Search Results", "isPro": true},
              {"text": "Blue Verified Badge", "isPro": true},
              {"text": "Ad Removal", "isPro": true},
              {"text": "Direct WhatsApp & Call", "isPro": true},
              {"text": "Unlimited Listings", "isPro": true},
              {"text": "Exact GPS Map", "isPro": true},
              // New 6
              {"text": "Analytics Dashboard", "isPro": true},
              {"text": "Priority Support 24/7", "isPro": true},
              {"text": "3 Featured Properties/mo", "isPro": true},
              {"text": "Auto-Repost to Socials", "isPro": true},
              {"text": "CRM Lead Management", "isPro": true},
              {"text": "SEO Optimization", "isPro": true},
            ],
          ),

          // --- HOTEL PLAN ---
          _buildPlanPage(
            title: "Hotel Business",
            price: "\$20",
            period: "/ month",
            type: "hotel",
            amountValue: 20.0,
            features: [
              // Original 6
              {"text": "Featured on Home Slider", "isPro": true},
              {"text": "Top Search Ranking", "isPro": true},
              {"text": "Verified Hotel Badge", "isPro": true},
              {"text": "Receive Direct Bookings", "isPro": true},
              {"text": "Unlock Inbox", "isPro": true},
              {"text": "Exact Google Maps Pin", "isPro": true},
              // New 6
              {"text": "0% Commission Fees", "isPro": true},
              {"text": "Multi-User Access", "isPro": true},
              {"text": "Event Hall Promotion", "isPro": true},
              {"text": "Seasonal Pricing Tools", "isPro": true},
              {"text": "Guest Reviews Manager", "isPro": true},
              {"text": "Instant SMS Notifications", "isPro": true},
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlanPage({
    required String title,
    required String price,
    required String period,
    required List<Map<String, dynamic>> features,
    required String type,
    required double amountValue,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                    color: Colors.blue.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 10))
              ],
            ),
            child: Column(
              children: [
                Text(title,
                    style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(price,
                        style: GoogleFonts.poppins(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    Text(period,
                        style: GoogleFonts.poppins(
                            fontSize: 16, color: Colors.white70)),
                  ],
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () =>
                      _navigateToPayment(context, type, amountValue, title),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 40, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                    elevation: 5,
                  ),
                  child: Text(
                    "SUBSCRIBE NOW",
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          // List Features
          ...features.map((f) => _buildFeatureRow(f['text'], f['isPro'])),

          const SizedBox(height: 30),
          Text(
            "Secured by Sifalo Pay",
            style: GoogleFonts.poppins(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureRow(String text, bool isPro) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isPro ? Colors.green.withOpacity(0.1) : Colors.grey[200],
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPro ? Icons.check : Icons.close,
              color: isPro ? Colors.green : Colors.grey,
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: GoogleFonts.poppins(fontSize: 15)),
          ),
          if (isPro) const Icon(Icons.star, color: Colors.amber, size: 16),
        ],
      ),
    );
  }
}

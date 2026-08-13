// FILE: lib/dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

// --- IMPORTANT: Change these paths to match YOUR files ---
import 'package:guriup/src/features/admin/screens/newdash/propery.dart'; // Your real PropertiesPage file
import 'package:guriup/src/features/admin/screens/newdash/hotels.dart'; // Your real HotelsPage file
import 'package:guriup/src/features/admin/screens/newdash/users.dart'; // Your real UsersPage file
import 'package:guriup/src/features/admin/screens/newdash/settings.dart'; // Your real SettingsPage file
import 'package:guriup/src/features/admin/screens/assign_hotel_screen.dart'; // Your file for the floating button

// --- END OF IMPORTS ---

// The main widget that correctly manages all pages and clicks.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();

  // This list now uses the REAL classes from your imported files.
  final List<Widget> _pages = [
    const _DashboardPageContent(), // The dashboard content from this file
    const PropertiesScreen(), // Your real PropertiesScreen widget
    const HotelsPage(), // Your real HotelsPage widget
    const UsersPage(), // Your real UsersPage widget
    const SettingsPage(), // Your real SettingsPage widget
  ];

  final List<String> _pageTitles = [
    'Dashboard',
    'Properties',
    'Hotels',
    'Users',
    'Settings'
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        title: Text(_pageTitles[_selectedIndex]),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        children: _pages,
      ),
      bottomNavigationBar: _ModernBottomNav(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
      ),
      // The floating button opens the real file you imported.
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => const AssignHotelScreen(),
                ));
              },
              backgroundColor: const Color(0xFF3B82F6),
              tooltip: 'Assign Hotel Managers',
              child: const Icon(Icons.assignment_ind_outlined,
                  color: Colors.white),
            )
          : null,
    );
  }
}

// (The rest of your code for _DashboardPageContent, helper widgets, etc. remains unchanged below)
// ...

// A data model class to hold all the fetched dashboard data.
class DashboardData {
  final int totalProperties;
  final int totalHotels;
  final int totalUsers;
  final int totalAgents;
  final int propertiesForSale;
  final int propertiesForRent;
  final Map<int, int> monthlyUserGrowth;

  DashboardData({
    required this.totalProperties,
    required this.totalHotels,
    required this.totalUsers,
    required this.totalAgents,
    required this.propertiesForSale,
    required this.propertiesForRent,
    required this.monthlyUserGrowth,
  });
}

class _DashboardPageContent extends StatefulWidget {
  const _DashboardPageContent();

  @override
  State<_DashboardPageContent> createState() => _DashboardPageContentState();
}

class _DashboardPageContentState extends State<_DashboardPageContent> {
  late Future<DashboardData> _dashboardDataFuture;

  @override
  void initState() {
    super.initState();
    _dashboardDataFuture = _fetchDashboardData();
  }

  Future<DashboardData> _fetchDashboardData() async {
    // 1. Fetch counts cheaply
    final saleQuery = await FirebaseFirestore.instance
        .collection('property')
        .where('isForSale', isEqualTo: true)
        .count()
        .get();
    final rentQuery = await FirebaseFirestore.instance
        .collection('property')
        .where('isForSale', isEqualTo: false)
        .count()
        .get();

    int forSale = saleQuery.count ?? 0;
    int forRent = rentQuery.count ?? 0;
    int totalPropertiesCount = forSale + forRent;

    // 2. Fetch the rest
    final results = await Future.wait([
      FirebaseFirestore.instance.collection('hotels').get(),
      FirebaseFirestore.instance.collection('users').get(),
    ]);

    final hotelsSnapshot = results[0];
    final usersSnapshot = results[1];

    int agentCount = 0;
    final Map<int, int> monthlyGrowth = {for (var i = 1; i <= 12; i++) i: 0};

    for (var doc in usersSnapshot.docs) {
      final data = doc.data();
      if (data.containsKey('role') && data['role'] == 'agent') {
        agentCount++;
      }
      if (data.containsKey('createdAt') && data['createdAt'] is Timestamp) {
        final DateTime createdAt = (data['createdAt'] as Timestamp).toDate();
        if (createdAt.year == DateTime.now().year) {
          monthlyGrowth.update(createdAt.month, (value) => value + 1,
              ifAbsent: () => 1);
        }
      }
    }

    return DashboardData(
      totalProperties:
          totalPropertiesCount, // FIXED: Now uses the cheap counter
      totalHotels: hotelsSnapshot.size,
      totalUsers: usersSnapshot.size,
      totalAgents: agentCount,
      propertiesForSale: forSale,
      propertiesForRent: forRent,
      monthlyUserGrowth: monthlyGrowth,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DashboardData>(
      future: _dashboardDataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF3B82F6)));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: Text('No data available.'));
        }

        final data = snapshot.data!;

        return RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _dashboardDataFuture = _fetchDashboardData();
            });
          },
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Text(
                "Welcome Back, Admin!",
                style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 8),
              Text(
                "Here's your business snapshot for ${DateFormat('MMMM d, yyyy').format(DateTime.now())}.",
                style: GoogleFonts.poppins(
                    fontSize: 16, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.8,
                children: [
                  _StatCard(
                      title: 'Total Properties',
                      value: data.totalProperties.toString(),
                      icon: Icons.apartment_rounded,
                      color: const Color(0xFF3B82F6)),
                  _StatCard(
                      title: 'Total Hotels',
                      value: data.totalHotels.toString(),
                      icon: Icons.hotel_rounded,
                      color: const Color(0xFF8B5CF6)),
                  _StatCard(
                      title: 'Total Users',
                      value: data.totalUsers.toString(),
                      icon: Icons.group_rounded,
                      color: const Color(0xFF10B981)),
                  _StatCard(
                      title: 'Total Agents',
                      value: data.totalAgents.toString(),
                      icon: Icons.support_agent_rounded,
                      color: const Color(0xFFF59E0B)),
                ],
              ),
              const SizedBox(height: 24),
              _ChartCard(
                title: 'Property Status',
                child: _PropertyStatusChart(
                    forSale: data.propertiesForSale,
                    forRent: data.propertiesForRent),
              ),
              const SizedBox(height: 16),
              _ChartCard(
                title: 'User Growth This Year',
                child: _UserGrowthChart(monthlyData: data.monthlyUserGrowth),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ModernBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _ModernBottomNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 85,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
          .copyWith(bottom: MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -2)),
          ],
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20), topRight: Radius.circular(20))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _BottomNavItem(
              icon: Icons.dashboard_outlined,
              label: 'Dashboard',
              isSelected: currentIndex == 0,
              onTap: () => onTap(0)),
          _BottomNavItem(
              icon: Icons.apartment_outlined,
              label: 'Properties',
              isSelected: currentIndex == 1,
              onTap: () => onTap(1)),
          _BottomNavItem(
              icon: Icons.hotel_outlined,
              label: 'Hotels',
              isSelected: currentIndex == 2,
              onTap: () => onTap(2)),
          _BottomNavItem(
              icon: Icons.group_outlined,
              label: 'Users',
              isSelected: currentIndex == 3,
              onTap: () => onTap(3)),
          _BottomNavItem(
              icon: Icons.settings_outlined,
              label: 'Settings',
              isSelected: currentIndex == 4,
              onTap: () => onTap(4)),
        ],
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? const Color(0xFF2563EB) : Colors.grey.shade500;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                color: color,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B)),
              ),
            ],
          ),
          Text(
            title,
            style:
                GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B)),
          ),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PropertyStatusChart extends StatelessWidget {
  final int forSale;
  final int forRent;

  const _PropertyStatusChart({required this.forSale, required this.forRent});

  @override
  Widget build(BuildContext context) {
    if (forSale == 0 && forRent == 0) {
      return const Center(child: Text("No property data available."));
    }
    return PieChart(
      PieChartData(
        sectionsSpace: 4,
        centerSpaceRadius: 50,
        startDegreeOffset: -90,
        sections: [
          PieChartSectionData(
            color: const Color(0xFF3B82F6),
            value: forSale.toDouble(),
            title: '${forSale}\nSale',
            radius: 60,
            titleStyle: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          PieChartSectionData(
            color: const Color(0xFF10B981),
            value: forRent.toDouble(),
            title: '${forRent}\nRent',
            radius: 60,
            titleStyle: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _UserGrowthChart extends StatelessWidget {
  final Map<int, int> monthlyData;
  const _UserGrowthChart({required this.monthlyData});

  @override
  Widget build(BuildContext context) {
    final List<FlSpot> spots = [];
    int cumulativeUsers = 0;
    for (int month = 1; month <= 12; month++) {
      cumulativeUsers += monthlyData[month] ?? 0;
      spots.add(FlSpot(month.toDouble(), cumulativeUsers.toDouble()));
    }

    if (spots.every((spot) => spot.y == 0)) {
      return const Center(
          child: Text("No user registration data for this year."));
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: Colors.grey.shade200, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) => Text(value.toInt().toString(),
                  style: const TextStyle(fontSize: 10)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                const months = [
                  'Jan',
                  'Feb',
                  'Mar',
                  'Apr',
                  'May',
                  'Jun',
                  'Jul',
                  'Aug',
                  'Sep',
                  'Oct',
                  'Nov',
                  'Dec'
                ];
                if (value.toInt() >= 1 && value.toInt() <= 12) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(months[value.toInt() - 1],
                        style: const TextStyle(fontSize: 10)),
                  );
                }
                return const Text('');
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: const Color(0xFF3B82F6),
            barWidth: 4,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: const Color(0xFF3B82F6).withOpacity(0.2),
            ),
          )
        ],
      ),
    );
  }
}

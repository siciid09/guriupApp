import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

// A data model class to hold all the fetched dashboard data.
// This makes the code cleaner and easier to manage.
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

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardData> _dashboardDataFuture;

  @override
  void initState() {
    super.initState();
    _dashboardDataFuture = _fetchDashboardData();
  }

  /// Fetches all necessary data from Firestore in a single, efficient call.
  Future<DashboardData> _fetchDashboardData() async {
    // Fetch all collections in parallel for better performance
    final results = await Future.wait([
      FirebaseFirestore.instance.collection('property').get(),
      FirebaseFirestore.instance.collection('hotels').get(),
      FirebaseFirestore.instance.collection('users').get(),
    ]);

    // Process Properties data
    final propertiesSnapshot = results[0] as QuerySnapshot;
    int forSale = 0;
    int forRent = 0;
    for (var doc in propertiesSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && data.containsKey('isForSale')) {
        if (data['isForSale'] == true) {
          forSale++;
        } else {
          forRent++;
        }
      }
    }

    // Process Hotels data
    final hotelsSnapshot = results[1] as QuerySnapshot;

    // Process Users data
    final usersSnapshot = results[2] as QuerySnapshot;
    int agentCount = 0;
    final Map<int, int> monthlyGrowth = {};
    for (var doc in usersSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null) {
        // Count agents
        if (data.containsKey('role') && data['role'] == 'agent') {
          agentCount++;
        }
        // Collate user growth data by month for the current year
        if (data.containsKey('createdAt') && data['createdAt'] is Timestamp) {
          final DateTime createdAt = (data['createdAt'] as Timestamp).toDate();
          if (createdAt.year == DateTime.now().year) {
            monthlyGrowth.update(createdAt.month, (value) => value + 1,
                ifAbsent: () => 1);
          }
        }
      }
    }

    // Return the consolidated data object
    return DashboardData(
      totalProperties: propertiesSnapshot.size,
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
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor, // <-- DARK MODE FIX
      appBar: AppBar(
        automaticallyImplyLeading: false, // <-- REMOVES BACK BUTTON
        title: Text('Dashboard',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textColor)), // <-- DARK MODE FIX
        backgroundColor: theme.scaffoldBackgroundColor, // <-- DARK MODE FIX
        elevation: 0,
      ),
      body: FutureBuilder<DashboardData>(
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
                const Text(
                  "Welcome Back, Admin!",
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Here's your business snapshot for ${DateFormat('MMMM d, yyyy').format(DateTime.now())}.",
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 24),

                // --- Statistics Cards Grid ---
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.3,
                  children: [
                    _StatCard(
                      title: 'Total Properties',
                      value: data.totalProperties.toString(),
                      icon: Icons.apartment_rounded,
                      color: const Color(0xFF3B82F6), // Blue
                    ),
                    _StatCard(
                      title: 'Total Hotels',
                      value: data.totalHotels.toString(),
                      icon: Icons.hotel_rounded,
                      color: const Color(0xFF8B5CF6), // Purple
                    ),
                    _StatCard(
                      title: 'Total Users',
                      value: data.totalUsers.toString(),
                      icon: Icons.group_rounded,
                      color: const Color(0xFF10B981), // Green
                    ),
                    _StatCard(
                      title: 'Total Agents',
                      value: data.totalAgents.toString(),
                      icon: Icons.support_agent_rounded,
                      color: const Color(0xFFF59E0B), // Amber
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // --- Charts Section ---
                _ChartCard(
                  title: 'Property Status',
                  child: _PropertyStatusChart(
                    forSale: data.propertiesForSale,
                    forRent: data.propertiesForRent,
                  ),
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
      ),
    );
  }
}

/// A reusable card for displaying a single statistic.
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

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
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A reusable card container for charts.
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
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// A Pie Chart to visualize property status (For Sale vs. For Rent).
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
            color: const Color(0xFF3B82F6), // Blue
            value: forSale.toDouble(),
            title: '${forSale}\nSale',
            radius: 60,
            titleStyle: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          PieChartSectionData(
            color: const Color(0xFF10B981), // Green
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

/// A Line Chart to visualize user growth over the current year.
class _UserGrowthChart extends StatelessWidget {
  final Map<int, int> monthlyData;

  const _UserGrowthChart({required this.monthlyData});

  @override
  Widget build(BuildContext context) {
    // Create cumulative spots for the line chart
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
          getDrawingHorizontalLine: (value) => FlLine(
            color: Colors.grey.shade200,
            strokeWidth: 1,
          ),
        ),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: const TextStyle(fontSize: 10),
              ),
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

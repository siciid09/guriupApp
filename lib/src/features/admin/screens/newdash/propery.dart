import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/admin/screens/add_pro.dart';
import 'package:guriup/src/features/propert/models/property_model.dart'
    as full_model;
import 'package:guriup/src/features/admin/screens/edit_prop.dart';

// --- MODEL FOR THIS SCREEN ---
class Property {
  final String id;
  final String title;
  final num price;
  final String type;
  final bool isForSale;
  final String status;
  final bool isArchived; // Added for archive functionality
  final List<String> images;
  final Timestamp createdAt;
  final Timestamp? statusChangeDate;

  Property({
    required this.id,
    required this.title,
    required this.price,
    required this.type,
    required this.isForSale,
    required this.status,
    required this.isArchived,
    required this.images,
    required this.createdAt,
    this.statusChangeDate,
  });

  factory Property.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    return Property(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      price: data['price'] ?? 0,
      type: data['type'] ?? 'House',
      isForSale: data['isForSale'] ?? true,
      status: data['status'] ?? 'available',
      isArchived: data['isArchived'] ?? false, // Read archive status
      images: List<String>.from(data['images'] ?? []),
      createdAt: data['createdAt'] ?? Timestamp.now(),
      statusChangeDate: data['statusChangeDate'],
    );
  }

  String get displayPrice {
    final format = NumberFormat.currency(locale: 'en_US', symbol: '\$');
    return format.format(price);
  }

  String get formattedStatusChangeDate {
    if (statusChangeDate == null) return 'N/A';
    return DateFormat('MMM d, yyyy').format(statusChangeDate!.toDate());
  }
}

// --- MAIN SCREEN WIDGET ---
class PropertiesScreen extends StatelessWidget {
  const PropertiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);

    return DefaultTabController(
      length: 7, // FIX: Increased tab count for "AGENTS"
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        appBar: AppBar(
          title: Text(
            'Property Management',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.white,
          elevation: 1,
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: primaryColor,
            labelColor: primaryColor,
            unselectedLabelColor: Colors.grey.shade600,
            labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            tabs: const [
              Tab(text: 'FOR SALE'),
              Tab(text: 'FOR RENT'),
              Tab(text: 'LAND'),
              Tab(text: 'SOLD'),
              Tab(text: 'RENTED'),
              Tab(text: 'AGENTS'), // FIX: Added AGENTS tab
              Tab(text: 'STATS'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PropertySubList(queryType: 'for_sale'),
            _PropertySubList(queryType: 'for_rent'),
            _PropertySubList(queryType: 'land'),
            _PropertySubList(queryType: 'sold'),
            _PropertySubList(queryType: 'rented'),
            _AgentsTab(), // FIX: Added AGENTS tab content
            _PropertyAnalyticsTab(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'properties_fab',
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const AddPropertyScreen(),
              ),
            );
          },
          backgroundColor: primaryColor,
          tooltip: 'Add New Property',
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }
}

// --- TAB CONTENT: LIST OF PROPERTIES ---
class _PropertySubList extends StatefulWidget {
  final String queryType;
  const _PropertySubList({required this.queryType});

  @override
  State<_PropertySubList> createState() => _PropertySubListState();
}

class _PropertySubListState extends State<_PropertySubList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Query _getQuery() {
    Query query = FirebaseFirestore.instance
        .collection('property')
        .orderBy('createdAt', descending: true);
    switch (widget.queryType) {
      case 'for_sale':
        return query
            .where('isForSale', isEqualTo: true)
            .where('status', isEqualTo: 'available');
      case 'for_rent':
        return query
            .where('isForSale', isEqualTo: false)
            .where('status', isEqualTo: 'available');
      case 'land':
        return query
            .where('type', isEqualTo: 'Land')
            .where('status', isEqualTo: 'available');
      case 'sold':
        return query.where('status', isEqualTo: 'sold');
      case 'rented':
        return query.where('status', isEqualTo: 'rented_out');
      default:
        return query;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<QuerySnapshot>(
      stream: _getQuery().snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF2563EB)),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              "Error: ${snapshot.error}",
              style: GoogleFonts.poppins(),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              "No properties in this category.",
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 16,
              ),
            ),
          );
        }

        final properties = snapshot.data!.docs
            .map((doc) => Property.fromFirestore(doc))
            .toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: properties.length,
          itemBuilder: (context, index) {
            return _PropertyAdminCard(property: properties[index]);
          },
        );
      },
    );
  }
}

// --- UI COMPONENT: PROPERTY CARD FOR ADMIN ---
class _PropertyAdminCard extends StatelessWidget {
  final Property property;
  const _PropertyAdminCard({required this.property});

  Future<void> _updatePropertyStatus(
    BuildContext context,
    String newStatus,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('property')
          .doc(property.id)
          .update({
            'status': newStatus,
            'statusChangeDate': Timestamp.now(),
            if (newStatus == 'available' && !property.isForSale)
              'isForSale': false,
            if (newStatus == 'available' && property.isForSale)
              'isForSale': true,
          });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Property status updated successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteProperty(BuildContext context) async {
    if (!context.mounted) return;
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Deletion", style: GoogleFonts.poppins()),
        content: Text(
          "Are you sure you want to delete '${property.title}'? This action cannot be undone.",
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('property')
            .doc(property.id)
            .delete();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Property deleted successfully."),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error deleting property: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _unmarkAsRented(BuildContext context) async {
    if (!context.mounted) return;
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Make Property Available?", style: GoogleFonts.poppins()),
        content: Text(
          "Are you sure you want to unmark '${property.title}' as rented and move it back to 'For Rent'?",
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("UNMARK"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (!context.mounted) return;
      await _updatePropertyStatus(context, 'available');
    }
  }

  Future<void> _toggleArchiveStatus(BuildContext context) async {
    try {
      await FirebaseFirestore.instance
          .collection('property')
          .doc(property.id)
          .update({'isArchived': !property.isArchived});
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            property.isArchived
                ? 'Property un-archived.'
                : 'Property archived.',
          ),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating archive status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAvailable = property.status == 'available';

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: CachedNetworkImage(
                  imageUrl: property.images.isNotEmpty
                      ? property.images.first
                      : 'https://placehold.co/600x400/E2E8F0/475569?text=No+Image',
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) =>
                      Container(color: Colors.grey.shade200),
                  errorWidget: (context, url, error) => Container(
                    height: 180,
                    color: Colors.grey.shade200,
                    child: const Icon(
                      Icons.image_not_supported,
                      color: Colors.grey,
                      size: 50,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: InkWell(
                  onTap: () => _toggleArchiveStatus(context),
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withOpacity(0.5),
                    child: Icon(
                      property.isArchived
                          ? Icons.unarchive_rounded
                          : Icons.archive_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.title,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  property.displayPrice,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(height: 12),
                if (!isAvailable) ...[
                  Text(
                    'Marked on: ${property.formattedStatusChangeDate}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        if (!context.mounted) return;
                        final doc = await FirebaseFirestore.instance
                            .collection('property')
                            .doc(property.id)
                            .get();
                        if (context.mounted && doc.exists) {
                          final fullProperty =
                              full_model.Property.fromFirestore(doc);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  EditPropertyScreen(property: fullProperty),
                            ),
                          );
                        } else {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not load property details.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text("Edit"),
                    ),
                    const SizedBox(width: 8),
                    // Delete Button
                    TextButton.icon(
                      onPressed: () => _deleteProperty(context),
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      label: const Text(
                        "Delete",
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Mark Sold/Rented Button
                    if (isAvailable)
                      TextButton.icon(
                        onPressed: () => _updatePropertyStatus(
                          context,
                          property.isForSale ? 'sold' : 'rented_out',
                        ),
                        icon: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.green,
                        ),
                        label: Text(
                          property.isForSale ? 'Mark Sold' : 'Mark Rented',
                          style: const TextStyle(color: Colors.green),
                        ),
                      ),
                    // Unmark as Rented Button
                    if (property.status == 'rented_out')
                      TextButton.icon(
                        onPressed: () => _unmarkAsRented(context),
                        icon: const Icon(Icons.undo, color: Colors.orange),
                        label: const Text(
                          'Make For Rent',
                          style: TextStyle(color: Colors.orange),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- NEW AGENTS TAB WIDGET ---
class _AgentsTab extends StatelessWidget {
  const _AgentsTab();

  Future<Map<String, dynamic>> _fetchAgentData() async {
    final agentsSnapshot = await FirebaseFirestore.instance
        .collection('agents')
        .get();
    final propertiesSnapshot = await FirebaseFirestore.instance
        .collection('property')
        .get();

    final agents = agentsSnapshot.docs;
    final properties = propertiesSnapshot.docs;

    return {'agents': agents, 'properties': properties};
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchAgentData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF2563EB)),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Text(
              "Could not load agents: ${snapshot.error}",
              style: GoogleFonts.poppins(),
            ),
          );
        }

        final List<DocumentSnapshot> agents = snapshot.data!['agents'];
        final List<DocumentSnapshot> allProperties =
            snapshot.data!['properties'];

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: agents.length,
          itemBuilder: (context, index) {
            final agentDoc = agents[index];
            final agentData = agentDoc.data() as Map<String, dynamic>;
            final agentId = agentDoc.id;

            final agentProperties = allProperties.where((p) {
              final data = p.data() as Map<String, dynamic>?;
              if (data != null && data.containsKey('agentId')) {
                return data['agentId'] == agentId;
              }
              return false;
            }).toList();

            final total = agentProperties.length;
            final available = agentProperties
                .where(
                  (p) =>
                      (p.data() as Map<String, dynamic>)['status'] ==
                      'available',
                )
                .length;
            final sold = agentProperties
                .where(
                  (p) => (p.data() as Map<String, dynamic>)['status'] == 'sold',
                )
                .length;
            final rented = agentProperties
                .where(
                  (p) =>
                      (p.data() as Map<String, dynamic>)['status'] ==
                      'rented_out',
                )
                .length;

            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundImage: agentData['photoURL'] != null
                              ? NetworkImage(agentData['photoURL'])
                              : null,
                          child: agentData['photoURL'] == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                agentData['displayName'] ?? 'No Name',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                // --- FIX: Show phone number if available, otherwise show email ---
                                (agentData['phoneNumber'] != null &&
                                        agentData['phoneNumber'].isNotEmpty)
                                    ? agentData['phoneNumber']
                                    : agentData['email'] ?? 'No Contact Info',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(
                      "Listings Overview",
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _AgentStatChip(
                          label: 'Total',
                          value: total.toString(),
                          color: Colors.blue,
                        ),
                        _AgentStatChip(
                          label: 'Available',
                          value: available.toString(),
                          color: Colors.green,
                        ),
                        _AgentStatChip(
                          label: 'Sold',
                          value: sold.toString(),
                          color: Colors.grey,
                        ),
                        _AgentStatChip(
                          label: 'Rented',
                          value: rented.toString(),
                          color: Colors.purple,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text("Chat with Agent"),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AgentStatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _AgentStatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54),
        ),
      ],
    );
  }
}

// --- ANALYTICS TAB & HELPERS ---
class _PropertyAnalyticsTab extends StatefulWidget {
  const _PropertyAnalyticsTab();
  @override
  State<_PropertyAnalyticsTab> createState() => _PropertyAnalyticsTabState();
}

class _PropertyAnalyticsTabState extends State<_PropertyAnalyticsTab> {
  Future<Map<String, dynamic>> _fetchAnalyticsData() async {
    final propertiesSnapshot = await FirebaseFirestore.instance
        .collection('property')
        .get();
    final allProperties = propertiesSnapshot.docs
        .map((doc) => Property.fromFirestore(doc))
        .toList();

    final int totalProperties = allProperties.length;
    final int forSale = allProperties
        .where((p) => p.isForSale && p.status == 'available')
        .length;
    final int sold = allProperties.where((p) => p.status == 'sold').length;
    final int forRent = allProperties
        .where((p) => !p.isForSale && p.status == 'available')
        .length;
    final int rented = allProperties
        .where((p) => p.status == 'rented_out')
        .length;

    final Map<String, int> propertiesByType = {};
    for (var p in allProperties) {
      propertiesByType.update(p.type, (value) => value + 1, ifAbsent: () => 1);
    }

    return {
      'totalProperties': totalProperties,
      'forSale': forSale,
      'sold': sold,
      'forRent': forRent,
      'rented': rented,
      'propertiesByType': propertiesByType,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchAnalyticsData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF2563EB)),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Text(
              "Could not load analytics: ${snapshot.error}",
              style: GoogleFonts.poppins(),
            ),
          );
        }

        final data = snapshot.data!;
        final Map<String, int> propertiesByType = data['propertiesByType'];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Inventory Overview",
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth > 800
                      ? 4
                      : (constraints.maxWidth > 500 ? 2 : 1);
                  final aspectRatio = constraints.maxWidth < 400
                      ? 1.5
                      : (constraints.maxWidth < 600 ? 1.8 : 2.5);

                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: aspectRatio,
                    children: [
                      _StatCounter(
                        label: 'Total Properties',
                        value: data['totalProperties'],
                        color: const Color(0xFF2563EB),
                      ),
                      _StatCounter(
                        label: 'For Sale',
                        value: data['forSale'],
                        color: Colors.teal,
                      ),
                      _StatCounter(
                        label: 'Sold',
                        value: data['sold'],
                        color: Colors.blueGrey,
                      ),
                      _StatCounter(
                        label: 'For Rent',
                        value: data['forRent'],
                        color: Colors.orange,
                      ),
                      _StatCounter(
                        label: 'Rented',
                        value: data['rented'],
                        color: Colors.purple,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: 300,
                child: _ChartContainer(
                  title: 'Properties by Type',
                  child: _PropertyTypePieChart(propertyTypes: propertiesByType),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCounter extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _StatCounter({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            value.toString(),
            style: GoogleFonts.poppins(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: color.withOpacity(0.9),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ChartContainer extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartContainer({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PropertyTypePieChart extends StatelessWidget {
  final Map<String, int> propertyTypes;

  const _PropertyTypePieChart({required this.propertyTypes});

  @override
  Widget build(BuildContext context) {
    if (propertyTypes.isEmpty) {
      return Center(
        child: Text(
          "No property type data available.",
          style: GoogleFonts.poppins(),
        ),
      );
    }

    final Map<String, Color> typeColors = {
      'House': Colors.blue.shade600,
      'Apartment': Colors.green.shade600,
      'Land': Colors.orange.shade600,
      'Commercial': Colors.purple.shade600,
    };

    final total = propertyTypes.values.fold(0, (sum, count) => sum + count);

    List<PieChartSectionData> sections = propertyTypes.entries.map((entry) {
      final double percentage = (entry.value / total) * 100;
      return PieChartSectionData(
        color: typeColors[entry.key] ?? Colors.grey,
        value: entry.value.toDouble(),
        title: '${percentage.toStringAsFixed(1)}%',
        radius: 60,
        titleStyle: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        badgeWidget: Text(
          entry.key,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: typeColors[entry.key] ?? Colors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
        badgePositionPercentageOffset: 1.4,
      );
    }).toList();

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sections: sections,
              sectionsSpace: 2,
              centerSpaceRadius: 40,
              pieTouchData: PieTouchData(
                touchCallback: (FlTouchEvent event, pieTouchResponse) {},
              ),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: propertyTypes.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      color: typeColors[entry.key] ?? Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${entry.key}: ${entry.value}',
                      style: GoogleFonts.poppins(fontSize: 14),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

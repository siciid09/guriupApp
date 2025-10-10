import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/common/widgets/map_picker_screen.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

//##############################################################################
//--- SECTION 1: MAIN AGENT DASHBOARD SCREEN ---
//##############################################################################

class AgentDashboardScreen extends StatefulWidget {
  const AgentDashboardScreen({super.key});

  @override
  State<AgentDashboardScreen> createState() => _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends State<AgentDashboardScreen> {
  int _selectedIndex = 0;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    final agentId = currentUser?.uid ?? '';
    _pages = [
      _OverviewTab(agentId: agentId),
      _PropertiesTab(agentId: agentId),
      _ChatsTab(agentId: agentId),
      _ProfileTab(agentId: agentId),
    ];
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Fadlan gal akoonkaaga si aad u sii wadato.")),
      );
    }

    // --- FIX: Removed Analytics tab ---
    final pageTitles = ['Guudmar', 'Guryahayga', 'Wadahadal', 'Akoon'];

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        title: Text(
          pageTitles[_selectedIndex],
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        backgroundColor: theme.primaryColor,
        elevation: 2,
        centerTitle: true,
      ),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        backgroundColor: theme.cardColor,
        selectedItemColor: theme.primaryColor,
        unselectedItemColor: Colors.grey.shade500,
        selectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.poppins(),
        // --- FIX: Removed Analytics tab ---
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Guudmar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.holiday_village_outlined),
            activeIcon: Icon(Icons.holiday_village),
            label: 'Guryaha',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            activeIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Wadahadal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Akoon',
          ),
        ],
      ),
    );
  }
}

//##############################################################################
//--- SECTION 2: DASHBOARD TABS ---
//##############################################################################

// --- Dashboard Tab 1: Overview ---
class _OverviewTab extends StatelessWidget {
  final String agentId;
  const _OverviewTab({required this.agentId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('property')
          .where('agentId', isEqualTo: agentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: theme.primaryColor),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: Text("Xogta guryaha lama helin."));
        }

        final properties = snapshot.data!.docs
            .map((doc) => Property.fromFirestore(doc))
            .toList();
        final totalProperties = properties.length;
        final activeListings = properties
            .where((p) => p.status == 'available')
            .length;
        final rentedProperties = properties
            .where((p) => p.status == 'rented_out')
            .length;
        final propertyTypes = properties.map((p) => p.type).toSet().length;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Soo Dhawoow!",
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Waa kan warbixintaada kooban:",
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
                children: [
                  _StatCard(
                    title: 'Wadarta Guryaha',
                    value: totalProperties.toString(),
                    icon: Icons.home_work_rounded,
                    color: Colors.blue.shade700,
                  ),
                  _StatCard(
                    title: 'Guryaha Banaan',
                    value: activeListings.toString(),
                    icon: Icons.store_mall_directory_rounded,
                    color: Colors.green.shade700,
                  ),
                  _StatCard(
                    title: 'Guryo Kiraysan',
                    value: rentedProperties.toString(),
                    icon: Icons.house_siding_rounded,
                    color: Colors.purple.shade700,
                  ),
                  _StatCard(
                    title: 'Noocyada Guryaha',
                    value: propertyTypes.toString(),
                    icon: Icons.category_rounded,
                    color: Colors.orange.shade700,
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Text(
                "Wadahadaladii Ugu Dambeeyay",
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 16),
              _buildRecentChats(theme),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecentChats(ThemeData theme) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: agentId)
          .where('unreadCount_$agentId', isGreaterThan: 0)
          .orderBy('unreadCount_$agentId', descending: true)
          .orderBy('lastMessageTimestamp', descending: true)
          .limit(7)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Card(
            elevation: 0,
            color: theme.cardColor.withOpacity(0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: const ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.transparent,
                child: Icon(
                  Icons.notifications_off_outlined,
                  color: Colors.grey,
                ),
              ),
              title: Text("Wadahadal cusub ma jiro"),
              subtitle: Text(
                "Wadahadalada aan la akhriyin ayaa halkan ka soo muuqan doona.",
              ),
            ),
          );
        }

        final chats = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: chats.length,
          itemBuilder: (context, index) {
            final chatDoc = chats[index];
            final chatData = chatDoc.data() as Map<String, dynamic>;
            final participants = List<String>.from(
              chatData['participants'] ?? [],
            );
            final otherUserId = participants.firstWhere(
              (id) => id != agentId,
              orElse: () => '',
            );

            return _RecentChatListItem(
              chatId: chatDoc.id,
              otherUserId: otherUserId,
              lastMessage: chatData['lastMessageText'] ?? '',
            );
          },
        );
      },
    );
  }
}

// --- Dashboard Tab 2: Properties (with Tabs) ---
class _PropertiesTab extends StatefulWidget {
  final String agentId;
  const _PropertiesTab({required this.agentId});

  @override
  State<_PropertiesTab> createState() => _PropertiesTabState();
}

class _PropertiesTabState extends State<_PropertiesTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {}); // Rebuild to update query
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showActionDialog(
    BuildContext context,
    String title,
    String content,
    VoidCallback onConfirm,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Jooji"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
            ),
            onPressed: () {
              onConfirm();
              Navigator.of(ctx).pop();
            },
            child: const Text(
              "Haa, Xaqiiji",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteProperty(BuildContext context, Property property) async {
    _showActionDialog(
      context,
      "Xaqiiji Masixida",
      "Ma hubtaa inaad si joogto ah u tirtirto '${property.title}'? Tallaabadan dib loogama noqon karo.",
      () async {
        try {
          await FirebaseFirestore.instance
              .collection('property')
              .doc(property.id)
              .delete();
          for (var url in property.images) {
            try {
              await FirebaseStorage.instance.refFromURL(url).delete();
            } catch (e) {
              print("Failed to delete image $url: $e");
            }
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Gurigii waa la masaxay."),
              backgroundColor: Colors.green,
            ),
          );
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Cillad ayaa dhacday: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Raadi guri...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: theme.cardColor,
              ),
            ),
          ),
          TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: theme.primaryColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: theme.primaryColor,
            tabs: const [
              Tab(text: "Iib Ah"),
              Tab(text: "Kirayn"),
              Tab(text: "Dhul"),
              Tab(text: "La Kireeyay"),
              Tab(text: "La Iibiyay"),
            ],
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _buildQuery().snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: theme.primaryColor),
                  );
                }
                if (snapshot.hasError) {
                  return Center(child: Text("Cillad: ${snapshot.error}"));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'Guryo lama helin. Ku dar gurigaaga ugu horreeya!',
                    ),
                  );
                }

                var properties = snapshot.data!.docs
                    .map((doc) => Property.fromFirestore(doc))
                    .toList();

                if (_searchQuery.isNotEmpty) {
                  properties = properties
                      .where(
                        (p) =>
                            p.title.toLowerCase().contains(_searchQuery) ||
                            p.keywords.any((k) => k.contains(_searchQuery)),
                      )
                      .toList();
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: properties.length,
                  itemBuilder: (context, index) {
                    final property = properties[index];
                    return _PropertyAgentCard(
                      property: property,
                      onDelete: () => _deleteProperty(context, property),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AddPropertyScreen())),
        label: const Text("Guri Cusub"),
        icon: const Icon(Icons.add),
        backgroundColor: theme.colorScheme.secondary,
        foregroundColor: theme.colorScheme.onSecondary,
      ),
    );
  }

  Query _buildQuery() {
    Query query = FirebaseFirestore.instance
        .collection('property')
        .where('agentId', isEqualTo: widget.agentId)
        .orderBy('createdAt', descending: true);

    switch (_tabController.index) {
      case 0: // For Sale
        return query
            .where('isForSale', isEqualTo: true)
            .where('status', isEqualTo: 'available');
      case 1: // For Rent
        return query
            .where('isForSale', isEqualTo: false)
            .where('status', isEqualTo: 'available');
      case 2: // Land
        return query.where('type', isEqualTo: 'Land');
      case 3: // Rented
        return query.where('status', isEqualTo: 'rented_out');
      case 4: // Sold
        return query.where('status', isEqualTo: 'sold');
      default:
        return query;
    }
  }
}

// --- Dashboard Tab 3: Chats (Modernized) ---
class _ChatsTab extends StatelessWidget {
  final String agentId;
  const _ChatsTab({required this.agentId});

  Future<void> _markAsRead(String chatId) async {
    await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
      'unreadCount_$agentId': 0,
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: agentId)
            .orderBy('lastMessageTimestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: theme.primaryColor),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Wadahadal cusub ma jiro.'));
          }
          final chats = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final chatDoc = chats[index];
              final chatData = chatDoc.data() as Map<String, dynamic>;
              final participants = List<String>.from(
                chatData['participants'] ?? [],
              );
              final otherUserId = participants.firstWhere(
                (id) => id != agentId,
                orElse: () => '',
              );
              final unreadCount = chatData['unreadCount_$agentId'] ?? 0;
              final bool isUnread = unreadCount > 0;

              return _ChatListItem(
                otherUserId: otherUserId,
                lastMessage: chatData['lastMessageText'] ?? '',
                timestamp: chatData['lastMessageTimestamp'],
                isUnread: isUnread,
                onTap: () {
                  _markAsRead(chatDoc.id);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        chatId: chatDoc.id,
                        recipientId: otherUserId,
                        recipientName: 'Macmiil',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// --- Dashboard Tab 4: Profile (Modernized) ---
class _ProfileTab extends StatelessWidget {
  final String agentId;
  const _ProfileTab({required this.agentId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('agents')
          .doc(agentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(
            child: CircularProgressIndicator(color: theme.primaryColor),
          );
        }
        final agentData = snapshot.data!.data() as Map<String, dynamic>? ?? {};

        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 70,
                  backgroundColor: theme.primaryColor.withOpacity(0.1),
                  backgroundImage: agentData['photoURL'] != null
                      ? NetworkImage(agentData['photoURL'])
                      : null,
                  child: agentData['photoURL'] == null
                      ? Icon(Icons.person, size: 70, color: theme.primaryColor)
                      : null,
                ),
                const SizedBox(height: 24),
                Text(
                  agentData['displayName'] ?? "Magaca Wakiilka",
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  agentData['email'] ?? "wakiil@email.com",
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                _InfoRow(
                  icon: Icons.phone_outlined,
                  text: agentData['phoneNumber'] ?? 'Telefoon lama hayo',
                ),
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  text: agentData['location'] ?? 'Goob lama hayo',
                ),
                _InfoRow(
                  icon: Icons.home_work_outlined,
                  text: agentData['address'] ?? 'Ciwaan lama hayo',
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8.0,
                    horizontal: 16.0,
                  ),
                  child: Text(
                    agentData['description'] ?? 'Sharaxaad lama hayo.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      color: Colors.grey.shade700,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            EditAgentProfileScreen(agentData: agentData),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text("Waxka Bedel Akoonka"),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () async {
                    await FirebaseAuth.instance.signOut();
                  },
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text(
                    "Ka Bax",
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

//##############################################################################
//--- SECTION 3: WIDGETS AND HELPERS for Dashboard Screens ---
//##############################################################################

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
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [color.withOpacity(0.8), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 32, color: Colors.white),
            const Spacer(),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 36,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PropertyAgentCard extends StatelessWidget {
  final Property property;
  final VoidCallback onDelete;

  const _PropertyAgentCard({required this.property, required this.onDelete});

  Future<void> _updatePropertyStatus(String newStatus) async {
    await FirebaseFirestore.instance
        .collection('property')
        .doc(property.id)
        .update({'status': newStatus});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: CachedNetworkImage(
              imageUrl: property.images.isNotEmpty
                  ? property.images.first
                  : 'https://placehold.co/600x400/E2E8F0/475569?text=Sawir+Majiro',
              width: double.infinity,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  Container(color: Colors.grey.shade200),
              errorWidget: (context, url, error) => const Icon(Icons.error),
            ),
          ),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    property.title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    NumberFormat.currency(
                      locale: 'en_US',
                      symbol: '\$',
                    ).format(property.price),
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryColor,
                    ),
                  ),
                  if (!property.isForSale && property.status == 'available')
                    SwitchListTile(
                      title: const Text(
                        'Kiraysan',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: false,
                      onChanged: (val) => _updatePropertyStatus('rented_out'),
                      dense: true,
                    ),
                  if (property.status == 'rented_out')
                    SwitchListTile(
                      title: const Text(
                        'Kiraysan',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: true,
                      onChanged: (val) => _updatePropertyStatus('available'),
                      dense: true,
                    ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                EditPropertyScreen(property: property),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: Colors.red,
                        ),
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentChatListItem extends StatelessWidget {
  final String chatId;
  final String otherUserId;
  final String lastMessage;

  const _RecentChatListItem({
    required this.chatId,
    required this.otherUserId,
    required this.lastMessage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(otherUserId)
          .get(),
      builder: (context, userSnapshot) {
        if (!userSnapshot.hasData) {
          return const ListTile(title: Text("..."));
        }
        final userData =
            userSnapshot.data?.data() as Map<String, dynamic>? ?? {};
        final userName = userData['displayName'] ?? 'Macmiil';
        final photoUrl = userData['photoURL'];

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              radius: 25,
              backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
              child: photoUrl == null ? const Icon(Icons.person) : null,
            ),
            title: Text(
              userName,
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              lastMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: theme.primaryColor,
              ),
            ),
            trailing: CircleAvatar(
              radius: 5,
              backgroundColor: theme.primaryColor,
            ),
            onTap: () {
              FirebaseFirestore.instance.collection('chats').doc(chatId).set({
                'unreadCount_${FirebaseAuth.instance.currentUser?.uid}': 0,
              }, SetOptions(merge: true));

              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    chatId: chatId,
                    recipientId: otherUserId,
                    recipientName: userName,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ChatListItem extends StatelessWidget {
  final String otherUserId;
  final String lastMessage;
  final Timestamp? timestamp;
  final bool isUnread;
  final VoidCallback onTap;

  const _ChatListItem({
    required this.otherUserId,
    required this.lastMessage,
    this.timestamp,
    required this.isUnread,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(otherUserId)
          .get(),
      builder: (context, userSnapshot) {
        if (!userSnapshot.hasData) {
          return const ListTile(title: Text("..."));
        }
        final userData =
            userSnapshot.data?.data() as Map<String, dynamic>? ?? {};
        final userName = userData['displayName'] ?? 'Macmiil';
        final photoUrl = userData['photoURL'];
        final time = timestamp != null
            ? DateFormat.jm().format(timestamp!.toDate())
            : '';

        return ListTile(
          leading: CircleAvatar(
            radius: 28,
            backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
            child: photoUrl == null ? const Icon(Icons.person) : null,
          ),
          title: Text(
            userName,
            style: GoogleFonts.poppins(
              fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
            ),
          ),
          subtitle: Text(
            lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
              color: isUnread ? theme.textTheme.bodyLarge?.color : Colors.grey,
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                time,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              if (isUnread) ...[
                const SizedBox(height: 4),
                CircleAvatar(radius: 5, backgroundColor: theme.primaryColor),
              ],
            ],
          ),
          onTap: onTap,
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.grey.shade600, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

//##############################################################################
//--- SECTION 4: ADD/EDIT PROPERTY SCREENS ---
//##############################################################################

class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({super.key});

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _keywordsController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _gpsController = TextEditingController();
  LatLng? _selectedCoordinates;
  final _sizeController = TextEditingController();
  final _bedroomsController = TextEditingController();
  final _bathroomsController = TextEditingController();
  final _floorLevelController = TextEditingController();
  final _workspaceAreaController = TextEditingController();
  final _roadAccessController = TextEditingController();
  final _seatingCapacityController = TextEditingController();
  final _shopCountController = TextEditingController();
  final _floorCountController = TextEditingController();
  String? _selectedType = 'House';
  bool _isForSale = true;
  bool _isFeatured = false;
  bool _hasDiscount = false;
  bool _hasGate = false;
  bool _isFurnished = false;
  bool _hasBalcony = false;
  bool _hasGarden = false;
  bool _hasPool = false;
  bool _isSingleFloor = false;
  bool _hasPorch = false;
  bool _hasKitchenette = false;
  bool _hasMeetingRoom = false;
  bool _hasInternet = false;
  bool _hasParking = false;
  bool _hasFence = false;
  bool _hasShopfront = false;
  bool _hasStorage = false;
  bool _hasRestroom = false;
  bool _hasStage = false;
  bool _hasAirConditioning = false;
  bool _hasFoodCourt = false;
  bool _hasSecurity = false;
  bool _hasElevators = false;
  bool _waterAvailable = false;
  final List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  bool _isSaving = false;
  bool _isAgentAdmin = false;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _keywordsController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _gpsController.dispose();
    _sizeController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _floorLevelController.dispose();
    _workspaceAreaController.dispose();
    _roadAccessController.dispose();
    _seatingCapacityController.dispose();
    _shopCountController.dispose();
    _floorCountController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingRole = false);
      return;
    }
    try {
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .get();
      if (mounted && agentDoc.exists) {
        final role = agentDoc.data()?['role'] ?? 'agent';
        setState(() {
          _isAgentAdmin = (role == 'admin');
        });
      }
    } catch (e) {
      print("Error fetching user role: $e");
    } finally {
      if (mounted) setState(() => _isLoadingRole = false);
    }
  }

  Future<void> _openMapPicker() async {
    FocusScope.of(context).unfocus();
    final LatLng? result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (context) => const MapPickerScreen()),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedCoordinates = result;
        _gpsController.text =
            '${result.latitude.toStringAsFixed(6)}, ${result.longitude.toStringAsFixed(6)}';
      });
    }
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 85,
      );
      if (pickedFiles.isNotEmpty) {
        setState(() => _selectedImages.addAll(pickedFiles));
      }
    } catch (e) {
      _showSnackBar('Error picking images: $e');
    }
  }

  Future<void> _addProperty() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Please fill all required fields.');
      return;
    }
    if (_selectedImages.isEmpty) {
      _showSnackBar('Please select at least one image.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final List<String> imageUrls = [];
      for (final imageFile in _selectedImages) {
        final Uint8List fileBytes = await imageFile.readAsBytes();
        final String fileName =
            'prop_${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}';
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_images')
            .child(fileName);
        await ref.putData(fileBytes);
        final url = await ref.getDownloadURL();
        imageUrls.add(url);
      }

      final keywords = _keywordsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception("User not logged in");
      }

      // --- FIX: SAVING DATA IN NESTED FORMAT TO MATCH add_pro.dart ---
      final String gpsCoordinatesString = _gpsController.text.trim();

      final Map<String, dynamic> propertyData = {
        'title': _titleController.text.trim(),
        'type': _selectedType,
        'description': _descriptionController.text.trim(),
        'images': imageUrls,
        'searchKeywords': keywords,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'status': 'available',
        'isArchived': false,
        'agentId': currentUser.uid,
        'agentName': currentUser.displayName ?? 'GuriUp Agent',
        'price': num.tryParse(_priceController.text) ?? 0,
        'isForSale': _isForSale,
        'discountPrice': num.tryParse(_discountPriceController.text) ?? 0,
        'hasDiscount': _hasDiscount,
        'featured': _isAgentAdmin ? _isFeatured : false,
        'favoritedBy': [],

        // Nested location map
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'gpsCoordinates': gpsCoordinatesString,
        },

        // Nested features map
        'features': {
          'size': num.tryParse(_sizeController.text) ?? 0,
          'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
          'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
          'isFurnished': _isFurnished,
          'floorLevel': int.tryParse(_floorLevelController.text) ?? 0,
          'hasBalcony': _hasBalcony,
          'hasGarden': _hasGarden,
          'hasPool': _hasPool,
          'isSingleFloor': _isSingleFloor,
          'hasPorch': _hasPorch,
          'hasKitchenette': _hasKitchenette,
          'hasGate': _hasGate,
          'waterAvailable': _waterAvailable,
          'workspaceArea': num.tryParse(_workspaceAreaController.text) ?? 0,
          'hasMeetingRoom': _hasMeetingRoom,
          'hasInternet': _hasInternet,
          'hasParking': _hasParking,
          'roadAccess': _roadAccessController.text.trim(),
          'hasFence': _hasFence,
          'hasShopfront': _hasShopfront,
          'hasStorage': _hasStorage,
          'hasRestroom': _hasRestroom,
          'hasStage': _hasStage,
          'seatingCapacity': int.tryParse(_seatingCapacityController.text) ?? 0,
          'hasAirConditioning': _hasAirConditioning,
          'shopCount': int.tryParse(_shopCountController.text) ?? 0,
          'hasFoodCourt': _hasFoodCourt,
          'hasSecurity': _hasSecurity,
          'floorCount': int.tryParse(_floorCountController.text) ?? 0,
          'hasElevators': _hasElevators,
        },
      };

      await FirebaseFirestore.instance.collection('property').add(propertyData);
      _showSnackBar('Property added successfully!', isError: false);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _showSnackBar('An error occurred: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add New Property")),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Property Details",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            _buildTextFormField(
              controller: _titleController,
              label: "Property Title",
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _descriptionController,
              label: "Description",
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedType,
              decoration: const InputDecoration(
                labelText: "Property Type",
                border: OutlineInputBorder(),
              ),
              items:
                  [
                        'House',
                        'Apartment',
                        'Villa',
                        'Bungalow',
                        'Office',
                        'Land',
                        'Studio',
                        'Business',
                        'Hall',
                        'Mall',
                        'Building',
                      ]
                      .map(
                        (label) =>
                            DropdownMenuItem(child: Text(label), value: label),
                      )
                      .toList(),
              onChanged: (value) => setState(() => _selectedType = value),
              validator: (value) =>
                  value == null ? 'Please select a type' : null,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _priceController,
              label: "Price (\$)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 24),
            Text("Location", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _cityController,
                    label: "City",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _areaController,
                    label: "Area",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _gpsController,
              decoration: InputDecoration(
                labelText: "GPS Coordinates (Optional)",
                hintText: "lat, lng or tap button",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openMapPicker,
              icon: const Icon(Icons.map_outlined),
              label: const Text("Select on Map"),
            ),
            const SizedBox(height: 24),
            Text("Features", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _buildDynamicFeatureFields(),
            ),
            const SizedBox(height: 24),
            Text("Images", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            _buildImagePreviews(),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text("Add Images"),
            ),
            const SizedBox(height: 24),
            Text(
              "Visibility & Status",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _keywordsController,
              label: "Keywords (comma separated)",
              isRequired: false,
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Enable Discount'),
              value: _hasDiscount,
              onChanged: (val) => setState(() => _hasDiscount = val),
            ),
            if (_hasDiscount) ...[
              const SizedBox(height: 16),
              _buildTextFormField(
                controller: _discountPriceController,
                label: "Discount Price (\$)",
                keyboardType: TextInputType.number,
              ),
            ],
            if (_isLoadingRole)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_isAgentAdmin)
              SwitchListTile(
                title: const Text('Mark as Featured'),
                subtitle: const Text('Only admins can see this option.'),
                value: _isFeatured,
                onChanged: (val) => setState(() => _isFeatured = val),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text(_isForSale ? 'Status: For Sale' : 'Status: For Rent'),
              value: _isForSale,
              onChanged: (val) => setState(() => _isForSale = val),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _isSaving
                    ? const SizedBox.shrink()
                    : const Icon(Icons.add_circle_outline),
                onPressed: _isSaving ? null : _addProperty,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                label: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        "Add Property",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicFeatureFields() {
    switch (_selectedType) {
      case 'House':
      case 'Villa':
      case 'Bungalow':
        return Column(
          key: ValueKey(_selectedType),
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Is Furnished?",
              value: _isFurnished,
              onChanged: (val) => setState(() => _isFurnished = val!),
            ),
            _buildCheckbox(
              title: "Has Gate?",
              value: _hasGate,
              onChanged: (val) => setState(() => _hasGate = val!),
            ),
            if (_selectedType == 'Villa') ...[
              _buildCheckbox(
                title: "Has Pool?",
                value: _hasPool,
                onChanged: (val) => setState(() => _hasPool = val!),
              ),
              _buildCheckbox(
                title: "Has Garden?",
                value: _hasGarden,
                onChanged: (val) => setState(() => _hasGarden = val!),
              ),
            ],
            if (_selectedType == 'Bungalow')
              _buildCheckbox(
                title: "Has Porch?",
                value: _hasPorch,
                onChanged: (val) => setState(() => _hasPorch = val!),
              ),
          ],
        );
      case 'Apartment':
      case 'Studio':
        return Column(
          key: ValueKey(_selectedType),
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _floorLevelController,
              label: "Floor Level",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Has Balcony?",
              value: _hasBalcony,
              onChanged: (val) => setState(() => _hasBalcony = val!),
            ),
            if (_selectedType == 'Studio')
              _buildCheckbox(
                title: "Has Kitchenette?",
                value: _hasKitchenette,
                onChanged: (val) => setState(() => _hasKitchenette = val!),
              ),
          ],
        );
      case 'Office':
      case 'Business':
        return Column(
          key: ValueKey(_selectedType),
          children: [
            _buildTextFormField(
              controller: _workspaceAreaController,
              label: "Workspace Area (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Meeting Room?",
              value: _hasMeetingRoom,
              onChanged: (val) => setState(() => _hasMeetingRoom = val!),
            ),
            _buildCheckbox(
              title: "Has Internet?",
              value: _hasInternet,
              onChanged: (val) => setState(() => _hasInternet = val!),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val!),
            ),
            if (_selectedType == 'Business') ...[
              _buildCheckbox(
                title: "Has Shopfront?",
                value: _hasShopfront,
                onChanged: (val) => setState(() => _hasShopfront = val!),
              ),
              _buildCheckbox(
                title: "Has Storage?",
                value: _hasStorage,
                onChanged: (val) => setState(() => _hasStorage = val!),
              ),
              _buildCheckbox(
                title: "Has Restroom?",
                value: _hasRestroom,
                onChanged: (val) => setState(() => _hasRestroom = val!),
              ),
            ],
          ],
        );
      case 'Land':
        return Column(
          key: const ValueKey('Land'),
          children: [
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _roadAccessController,
              label: "Road Access",
            ),
            _buildCheckbox(
              title: "Is Fenced?",
              value: _hasFence,
              onChanged: (val) => setState(() => _hasFence = val!),
            ),
          ],
        );
      case 'Hall':
        return Column(
          key: const ValueKey('Hall'),
          children: [
            _buildTextFormField(
              controller: _seatingCapacityController,
              label: "Seating Capacity",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Stage/Podium?",
              value: _hasStage,
              onChanged: (val) => setState(() => _hasStage = val!),
            ),
            _buildCheckbox(
              title: "Has Air Conditioning?",
              value: _hasAirConditioning,
              onChanged: (val) => setState(() => _hasAirConditioning = val!),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val!),
            ),
          ],
        );
      case 'Mall':
      case 'Building':
        return Column(
          key: ValueKey(_selectedType),
          children: [
            _buildTextFormField(
              controller: _floorCountController,
              label: "Number of Floors",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            if (_selectedType == 'Mall') ...[
              _buildTextFormField(
                controller: _shopCountController,
                label: "Number of Shops",
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
            ],
            _buildCheckbox(
              title: "Has Elevators?",
              value: _hasElevators,
              onChanged: (val) => setState(() => _hasElevators = val!),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val!),
            ),
            _buildCheckbox(
              title: "Has Security?",
              value: _hasSecurity,
              onChanged: (val) => setState(() => _hasSecurity = val!),
            ),
            if (_selectedType == 'Mall')
              _buildCheckbox(
                title: "Has Food Court?",
                value: _hasFoodCourt,
                onChanged: (val) => setState(() => _hasFoodCourt = val!),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    bool isRequired = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) {
        if (isRequired && (value == null || value.isEmpty)) {
          return 'Please enter a $label';
        }
        return null;
      },
    );
  }

  Widget _buildCheckbox({
    required String title,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildImagePreviews() {
    if (_selectedImages.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _selectedImages.length,
      itemBuilder: (context, index) {
        final imageFile = _selectedImages[index];
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(imageFile.path), fit: BoxFit.cover),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () => setState(() => _selectedImages.removeAt(index)),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class EditPropertyScreen extends StatefulWidget {
  final Property property;
  const EditPropertyScreen({super.key, required this.property});

  @override
  State<EditPropertyScreen> createState() => _EditPropertyScreenState();
}

class _EditPropertyScreenState extends State<EditPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountPriceController = TextEditingController();
  final _keywordsController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _gpsController = TextEditingController();
  LatLng? _selectedCoordinates;
  final _sizeController = TextEditingController();
  final _bedroomsController = TextEditingController();
  final _bathroomsController = TextEditingController();
  final _workspaceAreaController = TextEditingController();
  final _roadAccessController = TextEditingController();
  final _seatingCapacityController = TextEditingController();
  final _shopCountController = TextEditingController();
  final _floorCountController = TextEditingController();
  final _floorLevelController = TextEditingController();
  String? _selectedType;
  bool _isForSale = true;
  bool _isFeatured = false;
  bool _hasDiscount = false;
  bool _hasGate = false;
  bool _isFurnished = false;
  bool _hasBalcony = false;
  bool _hasGarden = false;
  bool _hasPool = false;
  bool _isSingleFloor = false;
  bool _hasPorch = false;
  bool _hasKitchenette = false;
  bool _hasMeetingRoom = false;
  bool _hasInternet = false;
  bool _hasParking = false;
  bool _hasFence = false;
  bool _hasShopfront = false;
  bool _hasStorage = false;
  bool _hasRestroom = false;
  bool _hasStage = false;
  bool _hasAirConditioning = false;
  bool _hasFoodCourt = false;
  bool _hasSecurity = false;
  bool _hasElevators = false;
  final List<String> _existingImageUrls = [];
  final List<XFile> _newlySelectedImages = [];
  final List<String> _imagesToRemove = [];
  final ImagePicker _picker = ImagePicker();
  bool _isSaving = false;
  bool _isAgentAdmin = false;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
    _populateFormFields();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _discountPriceController.dispose();
    _keywordsController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _gpsController.dispose();
    _sizeController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _workspaceAreaController.dispose();
    _roadAccessController.dispose();
    _seatingCapacityController.dispose();
    _shopCountController.dispose();
    _floorCountController.dispose();
    _floorLevelController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingRole = false);
      return;
    }
    try {
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .get();
      if (mounted && agentDoc.exists) {
        final role = agentDoc.data()?['role'] ?? 'agent';
        setState(() {
          _isAgentAdmin = (role == 'admin');
        });
      }
    } catch (e) {
      print("Error fetching user role: $e");
    } finally {
      if (mounted) setState(() => _isLoadingRole = false);
    }
  }

  void _populateFormFields() {
    final p = widget.property;

    _titleController.text = p.title;
    _descriptionController.text = p.description;
    _priceController.text = p.price.toString();
    _discountPriceController.text = p.discountPrice.toString();
    _keywordsController.text = p.keywords.join(', ');
    _cityController.text = p.city;
    _areaController.text = p.area;

    // The property model from agent_dashboard has coordinates as LatLng
    _selectedCoordinates = p.coordinates;
    if (_selectedCoordinates != null) {
      _gpsController.text =
          '${_selectedCoordinates!.latitude.toStringAsFixed(6)}, ${_selectedCoordinates!.longitude.toStringAsFixed(6)}';
    }

    _sizeController.text = p.size.toString();
    _bedroomsController.text = p.bedrooms.toString();
    _bathroomsController.text = p.bathrooms.toString();
    _workspaceAreaController.text = p.workspaceArea.toString();
    _roadAccessController.text = p.roadAccess;
    _seatingCapacityController.text = p.seatingCapacity.toString();
    _shopCountController.text = p.shopCount.toString();
    _floorCountController.text = p.floorCount.toString();
    _floorLevelController.text = p.floorLevel.toString();

    _selectedType = p.type;
    _isForSale = p.isForSale;

    _hasDiscount = p.hasDiscount;
    _isFeatured = p.isFeatured;

    _hasGate = p.hasGate;
    _isFurnished = p.isFurnished;
    _hasBalcony = p.hasBalcony;
    _hasGarden = p.hasGarden;
    _hasPool = p.hasPool;
    _isSingleFloor = p.isSingleFloor;
    _hasPorch = p.hasPorch;
    _hasKitchenette = p.hasKitchenette;
    _hasMeetingRoom = p.hasMeetingRoom;
    _hasInternet = p.hasInternet;
    _hasParking = p.hasParking;
    _hasFence = p.hasFence;
    _hasShopfront = p.hasShopfront;
    _hasStorage = p.hasStorage;
    _hasRestroom = p.hasRestroom;
    _hasStage = p.hasStage;
    _hasAirConditioning = p.hasAirConditioning;
    _hasFoodCourt = p.hasFoodCourt;
    _hasSecurity = p.hasSecurity;
    _hasElevators = p.hasElevators;

    _existingImageUrls.addAll(p.images);
  }

  Future<void> _openMapPicker() async {
    FocusScope.of(context).unfocus();
    final LatLng? result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (context) =>
            MapPickerScreen(initialLocation: _selectedCoordinates),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedCoordinates = result;
        _gpsController.text =
            '${result.latitude.toStringAsFixed(6)}, ${result.longitude.toStringAsFixed(6)}';
      });
    }
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 85,
      );
      if (pickedFiles.isNotEmpty) {
        setState(() => _newlySelectedImages.addAll(pickedFiles));
      }
    } catch (e) {
      _showSnackBar('Error picking images: $e');
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Please fill all required fields.');
      return;
    }
    setState(() => _isSaving = true);

    try {
      for (final imageUrl in _imagesToRemove) {
        try {
          await FirebaseStorage.instance.refFromURL(imageUrl).delete();
        } catch (e) {
          print("Could not delete image $imageUrl: $e");
        }
      }

      final List<String> newlyUploadedUrls = [];
      for (final imageFile in _newlySelectedImages) {
        final Uint8List fileBytes = await imageFile.readAsBytes();
        final String fileName =
            'prop_${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}';
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_images')
            .child(fileName);
        await ref.putData(fileBytes);
        final url = await ref.getDownloadURL();
        newlyUploadedUrls.add(url);
      }

      final List<String> finalImageUrls = [
        ..._existingImageUrls.where((url) => !_imagesToRemove.contains(url)),
        ...newlyUploadedUrls,
      ];

      final keywords = _keywordsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      final String gpsCoordinatesString = _gpsController.text.trim();

      // --- FIX: SAVING DATA IN NESTED FORMAT TO MATCH add_pro.dart ---
      final propertyData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': num.tryParse(_priceController.text) ?? 0,
        'type': _selectedType,
        'isForSale': _isForSale,
        'featured': _isAgentAdmin ? _isFeatured : false,
        'images': finalImageUrls,
        'searchKeywords': keywords,
        'updatedAt': FieldValue.serverTimestamp(),
        'hasDiscount': _hasDiscount,
        'discountPrice': num.tryParse(_discountPriceController.text) ?? 0,

        // Nested location map
        'location': {
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'gpsCoordinates': gpsCoordinatesString,
        },

        // Nested features map
        'features': {
          'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
          'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
          'size': num.tryParse(_sizeController.text) ?? 0,
          'hasGate': _hasGate,
          'isFurnished': _isFurnished,
          'floorLevel': int.tryParse(_floorLevelController.text) ?? 0,
          'hasBalcony': _hasBalcony,
          'hasGarden': _hasGarden,
          'hasPool': _hasPool,
          'isSingleFloor': _isSingleFloor,
          'hasPorch': _hasPorch,
          'hasKitchenette': _hasKitchenette,
          'workspaceArea': num.tryParse(_workspaceAreaController.text) ?? 0,
          'hasMeetingRoom': _hasMeetingRoom,
          'hasInternet': _hasInternet,
          'hasParking': _hasParking,
          'hasFence': _hasFence,
          'roadAccess': _roadAccessController.text.trim(),
          'hasShopfront': _hasShopfront,
          'hasStorage': _hasStorage,
          'hasRestroom': _hasRestroom,
          'hasStage': _hasStage,
          'seatingCapacity': int.tryParse(_seatingCapacityController.text) ?? 0,
          'hasAirConditioning': _hasAirConditioning,
          'shopCount': int.tryParse(_shopCountController.text) ?? 0,
          'hasFoodCourt': _hasFoodCourt,
          'hasSecurity': _hasSecurity,
          'floorCount': int.tryParse(_floorCountController.text) ?? 0,
          'hasElevators': _hasElevators,
        },
      };

      await FirebaseFirestore.instance
          .collection('property')
          .doc(widget.property.id)
          .update(propertyData);

      _showSnackBar('Property updated successfully!', isError: false);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _showSnackBar('An error occurred during save: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Property"),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: _isSaving
                ? const CircularProgressIndicator(color: Colors.white)
                : IconButton(
                    icon: const Icon(Icons.save_outlined),
                    onPressed: _saveChanges,
                    tooltip: "Save Changes",
                  ),
          ),
        ],
      ),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Property Details",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            _buildTextFormField(
              controller: _titleController,
              label: "Property Title",
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _descriptionController,
              label: "Description",
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedType,
              decoration: const InputDecoration(
                labelText: "Property Type",
                border: OutlineInputBorder(),
              ),
              items:
                  [
                        'House',
                        'Apartment',
                        'Villa',
                        'Bungalow',
                        'Office',
                        'Land',
                        'Studio',
                        'Business',
                        'Hall',
                        'Mall',
                        'Building',
                      ]
                      .map(
                        (label) =>
                            DropdownMenuItem(child: Text(label), value: label),
                      )
                      .toList(),
              onChanged: (value) => setState(() => _selectedType = value!),
              validator: (value) =>
                  value == null ? 'Please select a type' : null,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _priceController,
              label: "Price (\$)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 24),
            Text("Location", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _cityController,
                    label: "City",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _areaController,
                    label: "Area",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _gpsController,
              decoration: InputDecoration(
                labelText: "GPS Coordinates (lat, lng)",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openMapPicker,
              icon: const Icon(Icons.map_outlined),
              label: const Text("Select on Map"),
            ),
            const SizedBox(height: 24),
            Text("Features", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            _buildDynamicFeatureFields(),
            const SizedBox(height: 24),
            Text("Images", style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            _buildImagePreviews(),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text("Add More Images"),
            ),
            const SizedBox(height: 24),
            Text(
              "Searchability & Status",
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _keywordsController,
              label: "Keywords (comma separated)",
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Enable Discount'),
              subtitle: const Text('Shows a reduced price for this property.'),
              value: _hasDiscount,
              onChanged: (val) => setState(() => _hasDiscount = val),
              activeColor: Theme.of(context).primaryColor,
            ),
            if (_hasDiscount) ...[
              const SizedBox(height: 16),
              _buildTextFormField(
                controller: _discountPriceController,
                label: "Discount Price (\$)",
                keyboardType: TextInputType.number,
              ),
            ],
            if (_isLoadingRole)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_isAgentAdmin)
              SwitchListTile(
                title: const Text('Mark as Featured'),
                subtitle: const Text('Only admins can see this option.'),
                value: _isFeatured,
                onChanged: (val) => setState(() => _isFeatured = val),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text(_isForSale ? 'Status: For Sale' : 'Status: For Rent'),
              value: _isForSale,
              onChanged: (val) => setState(() => _isForSale = val),
              activeColor: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicFeatureFields() {
    switch (_selectedType) {
      case 'House':
      case 'Villa':
      case 'Bungalow':
      case 'Studio':
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Is Furnished?",
              value: _isFurnished,
              onChanged: (val) => setState(() => _isFurnished = val ?? false),
            ),
            if (_selectedType == 'House' || _selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Gate?",
                value: _hasGate,
                onChanged: (val) => setState(() => _hasGate = val ?? false),
              ),
            if (_selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Pool?",
                value: _hasPool,
                onChanged: (val) => setState(() => _hasPool = val ?? false),
              ),
            if (_selectedType == 'Villa')
              _buildCheckbox(
                title: "Has Garden?",
                value: _hasGarden,
                onChanged: (val) => setState(() => _hasGarden = val ?? false),
              ),
            if (_selectedType == 'Bungalow')
              _buildCheckbox(
                title: "Has Porch?",
                value: _hasPorch,
                onChanged: (val) => setState(() => _hasPorch = val ?? false),
              ),
            if (_selectedType == 'Studio')
              _buildCheckbox(
                title: "Has Kitchenette?",
                value: _hasKitchenette,
                onChanged: (val) =>
                    setState(() => _hasKitchenette = val ?? false),
              ),
            if (_selectedType == 'Studio')
              _buildCheckbox(
                title: "Has Balcony?",
                value: _hasBalcony,
                onChanged: (val) => setState(() => _hasBalcony = val ?? false),
              ),
          ],
        );
      case 'Apartment':
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildTextFormField(
                    controller: _bedroomsController,
                    label: "Bedrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTextFormField(
                    controller: _bathroomsController,
                    label: "Bathrooms",
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _floorLevelController,
              label: "Floor Level",
              keyboardType: TextInputType.number,
            ),
            _buildCheckbox(
              title: "Has Balcony?",
              value: _hasBalcony,
              onChanged: (val) => setState(() => _hasBalcony = val ?? false),
            ),
          ],
        );
      case 'Office':
      case 'Business':
        return Column(
          children: [
            _buildTextFormField(
              controller: _workspaceAreaController,
              label: "Workspace Area (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Meeting Room?",
              value: _hasMeetingRoom,
              onChanged: (val) =>
                  setState(() => _hasMeetingRoom = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Internet?",
              value: _hasInternet,
              onChanged: (val) => setState(() => _hasInternet = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Shopfront?",
                value: _hasShopfront,
                onChanged: (val) =>
                    setState(() => _hasShopfront = val ?? false),
              ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Storage?",
                value: _hasStorage,
                onChanged: (val) => setState(() => _hasStorage = val ?? false),
              ),
            if (_selectedType == 'Business')
              _buildCheckbox(
                title: "Has Restroom?",
                value: _hasRestroom,
                onChanged: (val) => setState(() => _hasRestroom = val ?? false),
              ),
          ],
        );
      case 'Land':
        return Column(
          children: [
            _buildTextFormField(
              controller: _sizeController,
              label: "Size (m²)",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildTextFormField(
              controller: _roadAccessController,
              label: "Road Access",
            ),
            _buildCheckbox(
              title: "Is Fenced?",
              value: _hasFence,
              onChanged: (val) => setState(() => _hasFence = val ?? false),
            ),
          ],
        );
      case 'Hall':
        return Column(
          children: [
            _buildTextFormField(
              controller: _seatingCapacityController,
              label: "Seating Capacity",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Stage/Podium?",
              value: _hasStage,
              onChanged: (val) => setState(() => _hasStage = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Air Conditioning?",
              value: _hasAirConditioning,
              onChanged: (val) =>
                  setState(() => _hasAirConditioning = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
          ],
        );
      case 'Mall':
      case 'Building':
        return Column(
          children: [
            _buildTextFormField(
              controller: _floorCountController,
              label: "Number of Floors",
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            if (_selectedType == 'Mall')
              _buildTextFormField(
                controller: _shopCountController,
                label: "Number of Shops",
                keyboardType: TextInputType.number,
              ),
            if (_selectedType == 'Mall') const SizedBox(height: 16),
            _buildCheckbox(
              title: "Has Elevators?",
              value: _hasElevators,
              onChanged: (val) => setState(() => _hasElevators = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Parking?",
              value: _hasParking,
              onChanged: (val) => setState(() => _hasParking = val ?? false),
            ),
            _buildCheckbox(
              title: "Has Security?",
              value: _hasSecurity,
              onChanged: (val) => setState(() => _hasSecurity = val ?? false),
            ),
            if (_selectedType == 'Mall')
              _buildCheckbox(
                title: "Has Food Court?",
                value: _hasFoodCourt,
                onChanged: (val) =>
                    setState(() => _hasFoodCourt = val ?? false),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) =>
          (value == null || value.isEmpty) ? 'Please enter a $label' : null,
    );
  }

  Widget _buildCheckbox({
    required String title,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      activeColor: Theme.of(context).primaryColor,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildImagePreviews() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _existingImageUrls.length + _newlySelectedImages.length,
      itemBuilder: (context, index) {
        Widget imageWidget;
        VoidCallback onRemove;
        if (index < _existingImageUrls.length) {
          final imageUrl = _existingImageUrls[index];
          imageWidget = CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            placeholder: (context, url) =>
                const Center(child: CircularProgressIndicator()),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          );
          onRemove = () {
            setState(() {
              _imagesToRemove.add(imageUrl);
              _existingImageUrls.removeAt(index);
            });
          };
        } else {
          final imageIndex = index - _existingImageUrls.length;
          final imageFile = _newlySelectedImages[imageIndex];
          imageWidget = Image.file(File(imageFile.path), fit: BoxFit.cover);
          onRemove = () {
            setState(() {
              _newlySelectedImages.removeAt(imageIndex);
            });
          };
        }
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: imageWidget,
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

//##############################################################################
//--- SECTION 5: EDIT PROFILE SCREEN ---
//##############################################################################

class EditAgentProfileScreen extends StatefulWidget {
  final Map<String, dynamic> agentData;
  const EditAgentProfileScreen({super.key, required this.agentData});

  @override
  State<EditAgentProfileScreen> createState() => _EditAgentProfileScreenState();
}

class _EditAgentProfileScreenState extends State<EditAgentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _addressController = TextEditingController();
  final _descriptionController = TextEditingController();

  XFile? _pickedImageFile;
  String? _existingPhotoUrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.agentData['displayName'] ?? '';
    _emailController.text = widget.agentData['email'] ?? '';
    _phoneController.text = widget.agentData['phoneNumber'] ?? '';
    _locationController.text = widget.agentData['location'] ?? '';
    _addressController.text = widget.agentData['address'] ?? '';
    _descriptionController.text = widget.agentData['description'] ?? '';
    _existingPhotoUrl = widget.agentData['photoURL'];
  }

  Future<void> _pickImage() async {
    final XFile? image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (image != null) {
      setState(() => _pickedImageFile = image);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      String? newPhotoUrl = _existingPhotoUrl;

      if (_pickedImageFile != null) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('agent_profile_pictures')
            .child('${user.uid}.jpg');
        await ref.putFile(File(_pickedImageFile!.path));
        newPhotoUrl = await ref.getDownloadURL();
      }

      final updatedData = {
        'displayName': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phoneNumber': _phoneController.text.trim(),
        'location': _locationController.text.trim(),
        'address': _addressController.text.trim(),
        'description': _descriptionController.text.trim(),
        'photoURL': newPhotoUrl,
      };

      await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .set(updatedData, SetOptions(merge: true));

      if (user.displayName != _nameController.text.trim()) {
        await user.updateDisplayName(_nameController.text.trim());
      }
      if (user.photoURL != newPhotoUrl && newPhotoUrl != null) {
        await user.updatePhotoURL(newPhotoUrl);
      }

      _showSnackBar('Akoonkaaga waa la cusbooneysiiyay!', isError: false);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _showSnackBar('Cillad ayaa dhacday: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        title: Text(
          "Waxka Bedel Akoonka",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: theme.primaryColor,
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.save_outlined),
              onPressed: _saveProfile,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 70,
                    backgroundColor: Colors.grey.shade300,
                    backgroundImage: _pickedImageFile != null
                        ? FileImage(File(_pickedImageFile!.path))
                              as ImageProvider
                        : (_existingPhotoUrl != null
                              ? NetworkImage(_existingPhotoUrl!)
                              : null),
                    child: _pickedImageFile == null && _existingPhotoUrl == null
                        ? const Icon(Icons.person, size: 70, color: Colors.grey)
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      backgroundColor: theme.primaryColor,
                      child: IconButton(
                        icon: const Icon(Icons.camera_alt, color: Colors.white),
                        onPressed: _pickImage,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              _buildTextFormField(
                controller: _nameController,
                label: "Magaca Oo Dhamaystiran",
                icon: Icons.person_outline,
                validator: (v) => v!.isEmpty ? 'Fadlan gali magacaaga' : null,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _emailController,
                label: "Email",
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v!.isEmpty ? 'Fadlan gali emailkaaga' : null,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _phoneController,
                label: "Telefoon",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _locationController,
                label: "Goobta (Tusaale: Hargeisa, Somaliland)",
                icon: Icons.location_on_outlined,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _addressController,
                label: "Ciwaanka",
                icon: Icons.home_work_outlined,
              ),
              const SizedBox(height: 20),
              _buildTextFormField(
                controller: _descriptionController,
                label: "Sharaxaad Kooban (ugu badnaan 400 xaraf)",
                icon: Icons.description_outlined,
                maxLines: 4,
                maxLength: 400,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
    int? maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon, color: theme.primaryColor) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.primaryColor, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
      ),
      validator: validator,
    );
  }
}

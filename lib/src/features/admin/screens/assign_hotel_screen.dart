import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Data models to make the code cleaner
class HotelInfo {
  final String id;
  final String name;
  final String? adminId;
  HotelInfo({required this.id, required this.name, this.adminId});
}

class AdminInfo {
  final String uid;
  final String name;
  AdminInfo({required this.uid, required this.name});
}

class AssignHotelScreen extends StatefulWidget {
  const AssignHotelScreen({super.key});

  @override
  State<AssignHotelScreen> createState() => _AssignHotelScreenState();
}

class _AssignHotelScreenState extends State<AssignHotelScreen> {
  // Use a map for quick lookups of admin names by their UID
  Map<String, String> _adminNames = {};

  Future<List<HotelInfo>> _fetchHotels() async {
    final snapshot = await FirebaseFirestore.instance.collection('hotels').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return HotelInfo(
        id: doc.id,
        name: data['name'] ?? 'Unnamed Hotel',
        adminId: data['hotelAdminId'], // This field needs to exist on your hotel documents
      );
    }).toList();
  }

  Future<List<AdminInfo>> _fetchAdmins() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'hoadmin')
        .get();

    final admins = snapshot.docs.map((doc) {
      final data = doc.data();
      return AdminInfo(
        uid: doc.id,
        name: data['name'] ?? 'Unnamed Admin',
      );
    }).toList();

    // Populate the lookup map
    _adminNames = {for (var admin in admins) admin.uid: admin.name};
    return admins;
  }

  void _showAssignmentDialog(BuildContext context, HotelInfo hotel, List<AdminInfo> admins) {
    String? selectedAdminId = hotel.adminId;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text("Assign Manager for ${hotel.name}"),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: DropdownButtonFormField<String>(
                value: selectedAdminId,
                hint: const Text('Select a Hotel Admin'),
                isExpanded: true,
                items: admins.map((admin) {
                  return DropdownMenuItem(
                    value: admin.uid,
                    child: Text(admin.name),
                  );
                }).toList(),
                onChanged: (value) {
                  setDialogState(() {
                    selectedAdminId = value;
                  });
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: selectedAdminId == null
                      ? null
                      : () async {
                          await FirebaseFirestore.instance
                              .collection('hotels')
                              .doc(hotel.id)
                              .update({'hotelAdminId': selectedAdminId});
                          Navigator.of(ctx).pop();
                          // Refresh the screen to show the new assignment
                          setState(() {});
                        },
                  child: const Text('Save Assignment'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assign Hotel Managers'),
      ),
      body: FutureBuilder<List<dynamic>>(
        // Fetch both hotels and admins at the same time
        future: Future.wait([_fetchHotels(), _fetchAdmins()]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("No data found."));
          }

          final List<HotelInfo> hotels = snapshot.data![0];
          final List<AdminInfo> admins = snapshot.data![1];

          if (hotels.isEmpty) {
            return const Center(child: Text("No hotels found to assign."));
          }
          if (admins.isEmpty) {
             return const Center(child: Text("No users with the 'hoadmin' role were found."));
          }


          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: hotels.length,
            itemBuilder: (context, index) {
              final hotel = hotels[index];
              final assignedAdminName = hotel.adminId != null ? _adminNames[hotel.adminId] : 'Not Assigned';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                  title: Text(hotel.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Managed by: ${assignedAdminName ?? 'Unknown'}', style: TextStyle(color: Colors.grey.shade600)),
                  trailing: ElevatedButton(
                    onPressed: () => _showAssignmentDialog(context, hotel, admins),
                    child: const Text('Assign'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

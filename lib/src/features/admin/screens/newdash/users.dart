import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  // Helper function to get initials from a name
  String _getInitials(String name) {
    if (name.isEmpty) {
      return '?';
    }
    List<String> names = name.split(' ');
    String initials = '';
    int numWords = names.length > 2 ? 2 : names.length;
    for (int i = 0; i < numWords; i++) {
      if (names[i].isNotEmpty) {
        initials += names[i][0];
      }
    }
    return initials.toUpperCase();
  }

  void _updateUserRole(String docId, String newRole) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(docId)
        .update({'role': newRole});
  }

  void _confirmDeleteUser(BuildContext context, String docId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Confirm Deletion",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text(
            "Are you sure you want to delete the user '$name'? This action cannot be undone.",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text("CANCEL",
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(docId)
                  .delete();
              Navigator.of(ctx).pop();
            },
            child: Text("DELETE",
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Define modern colors
    const Color bgColor = Color(0xFFF1F5F9); // Light slate gray
    const Color cardColor = Colors.white;
    const Color primaryTextColor = Color(0xFF1E293B); // Dark slate
    const Color secondaryTextColor = Color(0xFF64748B); // Lighter slate
    const Color primaryColor = Color(0xFF3B82F6); // Blue
    const Color dangerColor = Color(0xFFEF4444); // Red

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text("Users Management",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold, color: primaryTextColor)),
        backgroundColor: cardColor,
        elevation: 1,
        surfaceTintColor: cardColor,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy('name') // Good to order the list, e.g., by name
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
                child: CircularProgressIndicator(color: primaryColor));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
                child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 80, color: secondaryTextColor),
                const SizedBox(height: 16),
                Text("No users found.",
                    style: GoogleFonts.poppins(
                        fontSize: 18, color: secondaryTextColor)),
              ],
            ));
          }

          final users = snapshot.data!.docs;

          return ListView.builder(
            padding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 16.0),
            itemCount: users.length,
            itemBuilder: (context, index) {
              final user = users[index];
              final data = user.data() as Map<String, dynamic>;

              // Use new fields 'name' and 'email' as requested
              final String name = data['name'] ?? 'No Name';
              final String email = data['email'] ?? 'No Email';
              final String currentRole = data['role'] ?? 'user';

              return Card(
                elevation: 2,
                color: cardColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      vertical: 12.0, horizontal: 8.0),
                  child: ListTile(
                    // --- 1. Leading Avatar ---
                    leading: CircleAvatar(
                      radius: 28,
                      backgroundColor: primaryColor.withOpacity(0.1),
                      child: Text(
                        _getInitials(name),
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: primaryColor),
                      ),
                    ),

                    // --- 2. Title (Name) ---
                    title: Text(
                      name,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 17,
                          color: primaryTextColor),
                    ),

                    // --- 3. Subtitle (Email & Role Selector) ---
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.email_outlined,
                                size: 16, color: secondaryTextColor),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                email,
                                style: GoogleFonts.poppins(
                                    color: secondaryTextColor, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // --- Role Selector ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Role:",
                                style: GoogleFonts.poppins(
                                    color: secondaryTextColor,
                                    fontWeight: FontWeight.w500)),
                            PopupMenuButton<String>(
                              onSelected: (String newRole) {
                                _updateUserRole(user.id, newRole);
                              },
                              // Updated role list as requested
                              itemBuilder: (BuildContext context) =>
                                  <PopupMenuEntry<String>>[
                                const PopupMenuItem<String>(
                                    value: 'user', child: Text('User')),
                                const PopupMenuItem<String>(
                                    value: 'reagent', child: Text('Reagent')),
                                const PopupMenuItem<String>(
                                    value: 'hoadmin', child: Text('HO Admin')),
                                const PopupMenuItem<String>(
                                    value: 'admin', child: Text('Admin')),
                              ],
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      currentRole.toUpperCase(),
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: primaryColor),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_drop_down,
                                        color: primaryColor, size: 20),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // --- 4. Trailing (Delete Button) ---
                    trailing: IconButton(
                      icon: Icon(Icons.delete_outline, color: dangerColor),
                      onPressed: () =>
                          _confirmDeleteUser(context, user.id, name),
                      tooltip: 'Delete User',
                    ),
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

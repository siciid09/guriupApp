import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

// TODO: Make sure this import points to your main entry/wrapper widget
// For example: import 'package:guriup/src/features/auth/screens/wrapper.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _logout(BuildContext context) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Confirm Logout", style: GoogleFonts.poppins()),
        content: Text("Are you sure you want to log out?",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("Logout"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear(); // Clear all saved preferences

      if (context.mounted) {
        // TODO: Replace 'Wrapper()' with your actual login/wrapper screen widget
        // Navigator.of(context).pushAndRemoveUntil(
        //   MaterialPageRoute(builder: (context) => const Wrapper()),
        //   (Route<dynamic> route) => false,
        // );
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Logged out! Replace placeholder navigation.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text("Settings",
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(title: "Account"),
          FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUser?.uid)
                  .get(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Card(
                      child: ListTile(title: Text("Loading profile...")));
                }

                final userData = snapshot.data?.data() as Map<String, dynamic>?;
                final name = userData?['name'] ??
                    currentUser?.displayName ??
                    "Admin User";
                final email =
                    userData?['email'] ?? currentUser?.email ?? "No Email";
                final role = userData?['role'] ?? "User";

                return Card(
                  color: Theme.of(context).cardColor, // Dark mode fix
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading:
                        const CircleAvatar(child: Icon(Icons.person_outline)),
                    title: Text(name,
                        style:
                            GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                    subtitle: Text("$email • Role: $role",
                        style: GoogleFonts.poppins()),
                  ),
                );
              }),
          const SizedBox(height: 24),
          _SectionHeader(title: "Application"),
          Card(
            color: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                ListTile(
                  title: Text("App Name", style: GoogleFonts.poppins()),
                  trailing: Text("Guriup Admin",
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ),
                ListTile(
                  title: Text("Version", style: GoogleFonts.poppins()),
                  trailing: Text("1.0.0",
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
            label: Text("Logout",
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade50,
              foregroundColor: Colors.red.shade700,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          )
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(title,
          style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black54)),
    );
  }
}

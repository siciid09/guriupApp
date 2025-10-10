import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';
import 'package:guriup/src/core/theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // This file defines the UI for the modern About/Account screen.

  // This is a helper widget to create a styled list item.
  Widget _buildListTile(
      {required String title,
      required IconData icon,
      required VoidCallback onTap}) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.secondaryTextColor),
      title: Text(title, style: AppTheme.textTheme.bodyLarge),
      trailing: const Icon(Icons.arrow_forward_ios,
          size: 16, color: AppTheme.secondaryTextColor),
      onTap: onTap,
    );
  }

  // This function shows the custom "About Developer" dialog.
  void _showDeveloperDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 40,
                // TODO: Add a real image of the developer to assets
                backgroundImage: AssetImage('assets/images/placeholder.jpg'),
              ),
              const SizedBox(height: 16),
              Text(
                "Mubarik Osman",
                style: AppTheme.textTheme.headlineLarge?.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                "Multi IT Specialist",
                style: AppTheme.textTheme.bodyMedium
                    ?.copyWith(color: AppTheme.primaryColor),
              ),
              const SizedBox(height: 12),
              Text(
                "A passionate developer with expertise in creating beautiful and functional mobile applications using Flutter.",
                textAlign: TextAlign.center,
                style: AppTheme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text("OK"),
                onPressed: () {
                  // This closes the dialog.
                  Navigator.of(context).pop();
                },
              )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Account", style: AppTheme.textTheme.headlineLarge),
      ),
      body: ListView(
        children: [
          const SizedBox(height: 20),
          _buildListTile(
            title: "Edit Profile",
            icon: Icons.person_outline,
            onTap: () {
              // TODO: Navigate to Edit Profile page
            },
          ),
          _buildListTile(
            title: "Notifications",
            icon: Icons.notifications_outlined,
            onTap: () {
              // TODO: Navigate to Notifications page
            },
          ),
          _buildListTile(
            title: "Language",
            icon: Icons.language_outlined,
            onTap: () {
              // TODO: Show language selection dialog
            },
          ),
          _buildListTile(
            title: "Help Center",
            icon: Icons.help_outline,
            onTap: () {
              // TODO: Navigate to Help Center page
            },
          ),
          const Divider(height: 40, indent: 16, endIndent: 16),
          // --- ABOUT DEVELOPER TILE ---
          _buildListTile(
            title: "About Developer",
            icon: Icons.code_outlined,
            onTap: () {
              // This calls the function to show our custom dialog.
              _showDeveloperDialog(context);
            },
          ),
          _buildListTile(
            title: "Log Out",
            icon: Icons.logout,
            onTap: () {
              // TODO: Implement logout functionality
            },
          ),
        ],
      ),
    );
  }
}

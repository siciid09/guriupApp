// lib/src/features/hotels/screens/view_all_hotels_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/hotels/models/hotel_card.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/model/latest_hotel_card.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // ✅ ADDED FOR INDEX FIXING
import 'package:guriup/src/features/hotels/model/latest_hotel_card.dart';

class ViewAllHotelsPage extends StatelessWidget {
  final Stream<QuerySnapshot> hotelsStream;
  final String title;

  const ViewAllHotelsPage({
    super.key,
    required this.hotelsStream,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textTheme.bodyLarge?.color),
        title: Text(title,
            style: TextStyle(
              color: theme.textTheme.bodyLarge?.color,
              fontWeight: FontWeight.bold,
            )),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: theme.dividerColor.withOpacity(0.1),
            height: 1.0,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: hotelsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final String err = snapshot.error.toString();
            // Regex to capture the auto-generated Firebase Index link
            final match =
                RegExp(r'(https://console\.firebase\.google\.com[^\s]+)')
                    .firstMatch(err);
            final String? indexUrl = match?.group(0);

            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 60, color: Colors.red[700]),
                    const SizedBox(height: 16),
                    Text(
                      indexUrl != null
                          ? "Query Index Required"
                          : "Something went wrong",
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      indexUrl != null
                          ? "This list requires a new Firebase index. Click below to generate it instantly."
                          : err,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    if (indexUrl != null) ...[
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () => launchUrl(Uri.parse(indexUrl),
                            mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.open_in_browser),
                        label: const Text("CREATE INDEX NOW"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[900],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: theme.primaryColor),
                  const SizedBox(height: 20),
                  Text(
                    "Fadlan waxyar sug...", // Modern Somali Wait Message
                    style: TextStyle(
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                'No hotels found in this category.',
                style: TextStyle(
                    color: isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
            );
          }

          final List<Hotel> hotels = [];
          for (final doc in snapshot.data!.docs) {
            // --- FIX: SAFELY FILTER OUT HIDDEN HOTELS ---
            final data = doc.data() as Map<String, dynamic>;
            if (data['isVisible'] == false)
              continue; // Skip this hotel if an admin hid it

            try {
              hotels.add(Hotel.fromFirestore(doc));
            } catch (e) {
              print(
                  'Error parsing hotel document ${doc.id} on ViewAll page: $e');
            }
          }

          // FIX: Client-side sorting removed.
          // Firestore handles this via .orderBy() in the parent widget now.

          return ListView.builder(
            padding: const EdgeInsets.all(24.0),
            itemCount: hotels.length,
            itemBuilder: (context, index) {
              final hotel = hotels[index];
              return LatestHotelCard(hotel: hotel);
            },
          );
        },
      ),
    );
  }
}

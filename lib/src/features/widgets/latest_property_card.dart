import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/hotels/listing_card.dart'; // Corrected import

class LatestPropertiesScreen extends StatelessWidget {
  const LatestPropertiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Latest Properties'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // --- UPGRADED QUERY: Hides sold properties ---
        stream: FirebaseFirestore.instance
            .collection('property')
            .where('status',
                isNotEqualTo: 'sold') // This is the new, important filter
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No latest properties found.'));
          }

          final properties = snapshot.data!.docs
              .map((doc) => Property.fromFirestore(doc))
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: properties.length,
            itemBuilder: (context, index) {
              // Now uses the upgraded ListingCard
              return ListingCard.fromProperty(property: properties[index]);
            },
          );
        },
      ),
    );
  }
}

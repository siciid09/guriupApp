import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';

class FeaturedPropertiesScreen extends StatelessWidget {
  const FeaturedPropertiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Featured Properties'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // --- ERROR FIX: Corrected Firestore query syntax ---
        stream: FirebaseFirestore.instance
            .collection('property')
            .where('featured', isEqualTo: true)
            .where('status', isNotEqualTo: 'sold') // <-- CORRECTED SYNTAX
            .orderBy('createdAt', descending: true)
            .snapshots(),
        // --- END ERROR FIX ---
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No featured properties found.'));
          }

          final properties = snapshot.data!.docs
              .map((doc) => Property.fromFirestore(doc))
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: properties.length,
            itemBuilder: (context, index) {
              return ListingCard.fromProperty(property: properties[index]);
            },
          );
        },
      ),
    );
  }
}

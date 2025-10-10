// lib/src/features/hotels/screens/view_all_hotels_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withOpacity(0.2),
            height: 1.0,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: hotelsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                'No hotels found in this category.',
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          final List<Hotel> hotels = [];
          for (final doc in snapshot.data!.docs) {
            try {
              hotels.add(Hotel.fromFirestore(doc));
            } catch (e) {
              print(
                  'Error parsing hotel document ${doc.id} on ViewAll page: $e');
            }
          }

          return ListView.builder(
            padding: const EdgeInsets.all(24.0),
            itemCount: hotels.length,
            itemBuilder: (context, index) {
              final hotel = hotels[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: ListingCard.fromHotel(hotel: hotel),
              );
            },
          );
        },
      ),
    );
  }
}

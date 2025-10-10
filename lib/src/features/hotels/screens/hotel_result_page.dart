// lib/src/features/hotels/screens/hotel_result_page.dart

import 'package:flutter/material.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/model/latest_hotel_card.dart';

class HotelResultPage extends StatelessWidget {
  final List<Hotel> hotels;
  final String title;

  const HotelResultPage({
    super.key,
    required this.hotels,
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
      body: hotels.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.search_off, size: 80, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'No Hotels Found',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Try adjusting your search or filters.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(24.0),
              itemCount: hotels.length,
              itemBuilder: (context, index) {
                final hotel = hotels[index];
                // Using your LatestHotelCard to display each result
                return Padding(
                  padding: const EdgeInsets.only(bottom: 20.0),
                  child: ListingCard.fromHotel(hotel: hotel),
                );
              },
            ),
    );
  }
}
// TODO Implement this library.

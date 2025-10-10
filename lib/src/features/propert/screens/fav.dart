import 'package:flutter/material.dart';
import 'package:guriup/src/features/hotels/listing_card.dart'; // Using the versatile ListingCard
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Favo extends StatefulWidget {
  const Favo({super.key});

  @override
  State<Favo> createState() => _FavoState();
}

class _FavoState extends State<Favo> with AutomaticKeepAliveClientMixin<Favo> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final favoriteProvider = Provider.of<FavoriteProvider>(context);
    final favoritePropertyIds = favoriteProvider.favoritePropertyIds;

    return Scaffold(
      appBar: AppBar(
        title: const Text("My Favorites"),
        centerTitle: false,
      ),
      body: favoritePropertyIds.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.favorite_border,
                      size: 80, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'No Favorites Yet',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tap the heart on any property to save it here.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              // --- FIX: This query now correctly fetches all favorite documents ---
              stream: FirebaseFirestore.instance
                  .collection('property')
                  .where(FieldPath.documentId, whereIn: favoritePropertyIds)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                      child: Text("Something went wrong: ${snapshot.error}"));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  // This can happen if a favorited property was deleted
                  return const Center(
                      child:
                          Text("Your favorite properties will appear here."));
                }

                // --- FIX: Filter out 'sold' properties on the client-side ---
                final properties = snapshot.data!.docs
                    .map((doc) => Property.fromFirestore(doc))
                    .where((property) =>
                        property.status !=
                        'sold') // This is the safe way to filter
                    .toList();

                if (properties.isEmpty) {
                  return const Center(
                    child:
                        Text("Your favorited items have been sold or removed."),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                      vertical: 20.0, horizontal: 16.0),
                  itemCount: properties.length,
                  itemBuilder: (context, index) {
                    // Using the versatile ListingCard which works for all "list" views
                    return ListingCard.fromProperty(
                        property: properties[index]);
                  },
                );
              },
            ),
    );
  }
}

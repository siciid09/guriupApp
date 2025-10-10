// lib/features/propert/screens/search_results_screen.dart

import 'package:flutter/material.dart';
import 'package:guriup/src/features/hotels/listing_card.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/widgets/latest_property_card.dart';

class SearchResultsScreen extends StatelessWidget {
  final List<Property> searchResults;
  final String searchQuery;

  const SearchResultsScreen({
    super.key,
    required this.searchResults,
    required this.searchQuery,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool hasQuery = searchQuery.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasQuery ? "Results for '$searchQuery'" : "Filter Results",
          style: const TextStyle(fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: searchResults.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_off,
                      size: 60,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Properties Found',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We couldn\'t find any properties matching your search or filters. Try different keywords or adjust your filters.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],  
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: searchResults.length,
              itemBuilder: (context, index) {
                return ListingCard.fromProperty(property: searchResults[index]);
              },
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AgentAnalytics extends StatelessWidget {
  final bool isHotel; // false = agent, true = hotel admin
  const AgentAnalytics({super.key, this.isHotel = false});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const Center(child: Text("You are not logged in."));
    }

    // Choose collection based on role
    final collection = isHotel ? 'hotels' : 'property';
    final filterField = isHotel ? 'hotelAdminId' : 'agentId';

    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection(collection)
            .where(filterField, isEqualTo: currentUser.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Text(isHotel
                  ? "No hotel analytics available."
                  : "No property analytics available."),
            );
          }

          // Very simple analytics: count + total discounts
          int total = docs.length;
          int discounted = docs.where((d) => d['hasDiscount'] == true).length;

          return Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Analytics",
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        )),
                const SizedBox(height: 20),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.list),
                    title: Text("Total Listings"),
                    trailing: Text(total.toString()),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer),
                    title: Text("Discounted Listings"),
                    trailing: Text(discounted.toString()),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

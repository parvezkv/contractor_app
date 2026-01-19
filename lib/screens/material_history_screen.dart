import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/material_rate.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';

class MaterialHistoryScreen extends StatelessWidget {
  final String materialName;
  const MaterialHistoryScreen({super.key, required this.materialName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("$materialName History")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('material_rates')
            .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
            .where('name', isEqualTo: materialName)
            .orderBy('date', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          final rates = snapshot.data!.docs.map((doc) => MaterialRate.fromSnapshot(doc)).toList();

          if (rates.isEmpty) return const Center(child: Text("No history found"));

          return ListView.builder(
            itemCount: rates.length,
            itemBuilder: (context, index) {
              final rate = rates[index];
              final isLatest = index == 0;
              
              return Card(
                color: isLatest ? Colors.green[50] : Colors.white,
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: Text("Rate: ₹${rate.rate.toStringAsFixed(2)}", 
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: isLatest ? Colors.green : Colors.black)),
                  subtitle: Text("Date: ${DateFormat('dd MMM yyyy').format(rate.date)}"),
                  trailing: isLatest ? const Chip(label: Text("Current"), backgroundColor: Colors.greenAccent) : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

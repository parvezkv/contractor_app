import 'package:cloud_firestore/cloud_firestore.dart';

class MaterialRate {
  final String? id;
  final String userId;
  final String name;
  final double rate;
  final DateTime date;

  MaterialRate({
    this.id,
    required this.userId,
    required this.name,
    required this.rate,
    required this.date,
  });

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'rate': rate,
      'date': Timestamp.fromDate(date),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  // Create from Firestore Document
  factory MaterialRate.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MaterialRate(
      id: doc.id,
      userId: data['userId'] ?? '',
      name: data['name'] ?? '',
      rate: (data['rate'] ?? 0).toDouble(),
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

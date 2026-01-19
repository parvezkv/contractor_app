import 'package:cloud_firestore/cloud_firestore.dart';

class Worker {
  final String? id;
  final String userId;
  final String name;
  final String phone;
  final String role;
  final double dailyRate;
  final DateTime joinedDate;

  Worker({
    this.id,
    required this.userId,
    required this.name,
    required this.phone,
    required this.role,
    required this.dailyRate,
    required this.joinedDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'phone': phone,
      'role': role,
      'dailyRate': dailyRate,
      'joinedDate': Timestamp.fromDate(joinedDate),
    };
  }

  factory Worker.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Worker(
      id: doc.id,
      userId: data['userId'] ?? '',
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      role: data['role'] ?? 'Helper',
      dailyRate: (data['dailyRate'] ?? 0).toDouble(),
      joinedDate: (data['joinedDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

class Payment {
  final String? id;
  final String userId;
  final String? workerId; // Optional if type is material
  final String? materialName; // Optional if type is worker
  final String type; // 'worker' or 'material'
  final double amount;
  final double unallocatedAmount; 
  final DateTime date;

  Payment({
    this.id,
    required this.userId,
    this.workerId,
    this.materialName,
    this.type = 'worker',
    required this.amount,
    double? unallocatedAmount,
    required this.date,
  }) : unallocatedAmount = unallocatedAmount ?? amount;

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'workerId': workerId,
      'materialName': materialName,
      'type': type,
      'amount': amount,
      'unallocatedAmount': unallocatedAmount,
      'date': Timestamp.fromDate(date),
    };
  }

  factory Payment.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Payment(
      id: doc.id,
      userId: data['userId'] ?? '',
      workerId: data['workerId'],
      materialName: data['materialName'],
      type: data['type'] ?? 'worker',
      amount: (data['amount'] ?? 0).toDouble(),
      unallocatedAmount: (data['unallocatedAmount'] ?? data['amount'] ?? 0).toDouble(),
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

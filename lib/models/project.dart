import 'package:cloud_firestore/cloud_firestore.dart';

class Project {
  final String? id;
  final String userId;
  final String name;
  final String clientName;
  final String location;
  final double contractAmount; // "Money to Get"
  final double totalPaidByClient; // Money already received
  final double totalWorkerCost; // Accumulated worker wages
  final double totalMaterialCost; // Accumulated material costs
  final bool isCompleted;
  final bool isDeleted;
  final DateTime startDate;

  Project({
    this.id,
    required this.userId,
    required this.name,
    required this.clientName,
    required this.location,
    required this.contractAmount,
    this.totalPaidByClient = 0.0,
    this.totalWorkerCost = 0.0,
    this.totalMaterialCost = 0.0,
    this.isCompleted = false,
    this.isDeleted = false,
    required this.startDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'clientName': clientName,
      'location': location,
      'contractAmount': contractAmount,
      'totalPaidByClient': totalPaidByClient,
      'totalWorkerCost': totalWorkerCost,
      'totalMaterialCost': totalMaterialCost,
      'isCompleted': isCompleted,
      'isDeleted': isDeleted,
      'startDate': Timestamp.fromDate(startDate),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  factory Project.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Project(
      id: doc.id,
      userId: data['userId'] ?? '',
      name: data['name'] ?? '',
      clientName: data['clientName'] ?? '',
      location: data['location'] ?? '',
      contractAmount: (data['contractAmount'] ?? 0).toDouble(),
      totalPaidByClient: (data['totalPaidByClient'] ?? data['receivedAmount'] ?? 0).toDouble(), // Handle migration
      totalWorkerCost: (data['totalWorkerCost'] ?? 0).toDouble(),
      totalMaterialCost: (data['totalMaterialCost'] ?? 0).toDouble(),
      isCompleted: data['isCompleted'] ?? false,
      isDeleted: data['isDeleted'] ?? false,
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

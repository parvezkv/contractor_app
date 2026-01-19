import 'package:cloud_firestore/cloud_firestore.dart';

class WorkEntry {
  final String? id;
  final String userId;
  final String projectId;
  final DateTime date;
  
  // Historical Data: Store name & rate at the moment of entry
  final List<WorkEntryMaterial> materials; 
  final List<WorkEntryWorker> workers; 
  
  final String description;
  final double otherExpenses; // Extra charges for the day
  final bool isHoliday;

  WorkEntry({
    this.id,
    required this.userId,
    required this.projectId,
    required this.date,
    required this.materials,
    required this.workers,
    this.description = '',
    this.otherExpenses = 0.0,
    this.isHoliday = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'projectId': projectId,
      'date': Timestamp.fromDate(date),
      'materials': materials.map((m) => m.toMap()).toList(),
      'workers': workers.map((w) => w.toMap()).toList(),
      'description': description,
      'otherExpenses': otherExpenses,
      'isHoliday': isHoliday,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  factory WorkEntry.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return WorkEntry(
      id: doc.id,
      userId: data['userId'] ?? '',
      projectId: data['projectId'] ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      materials: (data['materials'] as List<dynamic>? ?? [])
          .map((m) => WorkEntryMaterial.fromMap(m))
          .toList(),
      workers: (data['workers'] as List<dynamic>? ?? [])
          .map((w) => WorkEntryWorker.fromMap(w))
          .toList(),
      description: data['description'] ?? '',
      otherExpenses: (data['otherExpenses'] ?? 0).toDouble(),
      isHoliday: data['isHoliday'] ?? false,
    );
  }

  // Calculate total cost for this day
  double get totalCost {
    double matCost = materials.fold(0, (sum, m) => sum + (m.rate * m.quantity));
    double workerCost = workers.fold(0, (sum, w) => sum + w.dailyRate);
    return matCost + workerCost + otherExpenses;
  }
}

class WorkEntryMaterial {
  final String materialId; // Optional link to master
  final String name;
  final double quantity;
  final double rate; // Locked Rate
  final double amountPaid; // Changed from bool to double

  WorkEntryMaterial({
    required this.materialId,
    required this.name,
    required this.quantity,
    required this.rate,
    this.amountPaid = 0.0,
  });

  Map<String, dynamic> toMap() => {
    'materialId': materialId,
    'name': name,
    'quantity': quantity,
    'rate': rate,
    'amountPaid': amountPaid,
  };

  factory WorkEntryMaterial.fromMap(Map<String, dynamic> map) => WorkEntryMaterial(
    materialId: map['materialId'] ?? '',
    name: map['name'] ?? '',
    quantity: (map['quantity'] ?? 0).toDouble(),
    rate: (map['rate'] ?? 0).toDouble(),
    amountPaid: (map['amountPaid'] ?? (map['isPaid'] == true ? (map['rate'] ?? 0) * (map['quantity'] ?? 0) : 0)).toDouble(), // Migration support
  );
}

class WorkEntryWorker {
  final String workerId;
  final String name;
  final double dailyRate; // Locked Rate
  final double amountPaid; // Changed from bool to double

  WorkEntryWorker({
    required this.workerId,
    required this.name,
    required this.dailyRate,
    this.amountPaid = 0.0,
  });

  Map<String, dynamic> toMap() => {
    'workerId': workerId,
    'name': name,
    'dailyRate': dailyRate,
    'amountPaid': amountPaid,
  };

  factory WorkEntryWorker.fromMap(Map<String, dynamic> map) => WorkEntryWorker(
    workerId: map['workerId'] ?? '',
    name: map['name'] ?? '',
    dailyRate: (map['dailyRate'] ?? 0).toDouble(),
    amountPaid: (map['amountPaid'] ?? (map['isPaid'] == true ? (map['dailyRate'] ?? 0) : 0)).toDouble(), // Migration support
  );
}

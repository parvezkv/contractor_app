import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/models/worker.dart';
import 'package:contractor_app/models/work_entry.dart';
import 'package:contractor_app/models/payment.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  List<Worker> workers = [];
  List<WorkEntry> entries = [];
  List<Payment> payments = [];
  
  Map<String, double> workerBalances = {};
  Map<String, double> materialBalances = {};
  
  bool loading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchData();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    try {
      setState(() {
        loading = true;
        errorMessage = null; 
      });

      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        if(mounted) setState(() => loading = false);
        return;
      }

      final wSnap = await FirebaseFirestore.instance.collection('workers').where('userId', isEqualTo: uid).get();
      final eSnap = await FirebaseFirestore.instance.collection('work_entries').where('userId', isEqualTo: uid).get();
      // Removed orderBy to avoid missing index error. Sorting is done client-side below.
      final pSnap = await FirebaseFirestore.instance.collection('payments').where('userId', isEqualTo: uid).get();
      final proSnap = await FirebaseFirestore.instance.collection('projects').where('userId', isEqualTo: uid).get(); // Fetch projects

      if (!mounted) return;

      setState(() {
        workers = wSnap.docs.map((d) => Worker.fromSnapshot(d)).toList();
        
        // Filter out entries from deleted projects
        final activeProjectIds = proSnap.docs
            .map((d) => Project.fromSnapshot(d))
            .where((p) => !p.isDeleted)
            .map((p) => p.id)
            .toSet();

        entries = eSnap.docs
            .map((d) => WorkEntry.fromSnapshot(d))
            .where((e) => activeProjectIds.contains(e.projectId))
            .toList();

        payments = pSnap.docs.map((d) => Payment.fromSnapshot(d)).toList();
        
        // Client-side sort
        payments.sort((a, b) => b.date.compareTo(a.date));

        _calculateBalances();
        loading = false;
      });
    } catch (e) {
      debugPrint("Error fetching data: $e");
      String msg = "Error loading data.";
      if (e.toString().contains("failed-precondition")) {
        msg = "Missing Index! Check your terminal for the blue link to create it.";
      } else {
        msg = "Error: $e";
      }
      if (mounted) setState(() {
         loading = false;
         errorMessage = msg;
      });
    }
  }

  void _calculateBalances() {
    workerBalances.clear();
    materialBalances.clear();

    for (var w in workers) {
      workerBalances[w.id!] = 0.0;
    }

    // Add costs and subtract daily payments
    for (var entry in entries) {
      for (var w in entry.workers) {
        workerBalances[w.workerId] = (workerBalances[w.workerId] ?? 0) + w.dailyRate - w.amountPaid;
      }
      for (var m in entry.materials) {
        materialBalances[m.name] = (materialBalances[m.name] ?? 0) + (m.rate * m.quantity) - m.amountPaid;
      }
    }

    // Subtract Only UNALLOCATED Lump Sum Payments
    for (var p in payments) {
      if (p.type == 'worker' && p.workerId != null) {
        workerBalances[p.workerId!] = (workerBalances[p.workerId!] ?? 0) - p.unallocatedAmount;
      } else if (p.type == 'material' && p.materialName != null) {
        materialBalances[p.materialName!] = (materialBalances[p.materialName!] ?? 0) - p.unallocatedAmount;
      }
    }
  }

  Future<void> _processPaymentAllocation(Worker worker, double amount) async {
    setState(() => loading = true);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    double remainingAmount = amount;
    WriteBatch batch = FirebaseFirestore.instance.batch();

    List<WorkEntry> workerEntries = entries.where((e) {
      final w = e.workers.firstWhere((w) => w.workerId == worker.id, orElse: () => WorkEntryWorker(workerId: '', name: '', dailyRate: 0, amountPaid: 0));
      return w.workerId == worker.id && w.amountPaid < w.dailyRate;
    }).toList();
    
    workerEntries.sort((a, b) => a.date.compareTo(b.date)); 

    for (var entry in workerEntries) {
      if (remainingAmount <= 0) break;

      int wIndex = entry.workers.indexWhere((w) => w.workerId == worker.id);
      if (wIndex == -1) continue;

      var wData = entry.workers[wIndex];
      double pending = wData.dailyRate - wData.amountPaid;
      
      if (pending > 0) {
        double payNow = (remainingAmount >= pending) ? pending : remainingAmount;
        
        entry.workers[wIndex] = WorkEntryWorker(
            workerId: wData.workerId,
            name: wData.name,
            dailyRate: wData.dailyRate,
            amountPaid: wData.amountPaid + payNow
        );
        
        remainingAmount -= payNow;

        batch.update(FirebaseFirestore.instance.collection('work_entries').doc(entry.id), {
          'workers': entry.workers.map((x) => x.toMap()).toList()
        });
      }
    }

    final newPaymentRef = FirebaseFirestore.instance.collection('payments').doc();
    batch.set(newPaymentRef, Payment(
      id: newPaymentRef.id,
      userId: uid,
      workerId: worker.id!,
      type: 'worker',
      amount: amount,
      unallocatedAmount: remainingAmount, 
      date: DateTime.now()
    ).toMap());

    try {
      await batch.commit();
      if(mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(
           content: Text("Paid ₹$amount. Allocated: ₹${amount - remainingAmount}, Advance: ₹$remainingAmount"),
           backgroundColor: Colors.green
         ));
         _fetchData(); 
      }
    } catch(e) {
      debugPrint("Batch Error: $e");
      if(mounted) setState(() => loading = false);
    }
  }

  Future<void> _processMaterialPayment(String materialName, double amount) async {
    setState(() => loading = true);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    double remainingAmount = amount;
    WriteBatch batch = FirebaseFirestore.instance.batch();

    // 1. Find all unpaid work entries for this material
    List<WorkEntry> materialEntries = entries.where((e) {
      // Check if this entry contains the material AND it's unpaid
      return e.materials.any((m) => m.name == materialName && m.amountPaid < (m.rate * m.quantity));
    }).toList();
    
    materialEntries.sort((a, b) => a.date.compareTo(b.date)); // Oldest first

    // 2. Distribute funds
    for (var entry in materialEntries) {
      if (remainingAmount <= 0) break;

      // Find the specific material object
      int mIndex = entry.materials.indexWhere((m) => m.name == materialName);
      if (mIndex == -1) continue;

      var mData = entry.materials[mIndex];
      double cost = mData.rate * mData.quantity;
      double pending = cost - mData.amountPaid;
      
      if (pending > 0) {
        double payNow = (remainingAmount >= pending) ? pending : remainingAmount;
        
        // Update local object
        entry.materials[mIndex] = WorkEntryMaterial(
            materialId: mData.materialId,
            name: mData.name,
            rate: mData.rate,
            quantity: mData.quantity,
            amountPaid: mData.amountPaid + payNow
        );
        
        remainingAmount -= payNow;

        // Add to Batch
        batch.update(FirebaseFirestore.instance.collection('work_entries').doc(entry.id), {
          'materials': entry.materials.map((x) => x.toMap()).toList()
        });
      }
    }

    // 3. Create Payment Record
    final newPaymentRef = FirebaseFirestore.instance.collection('payments').doc();
    batch.set(newPaymentRef, Payment(
      id: newPaymentRef.id,
      userId: uid,
      type: 'material',
      materialName: materialName,
      amount: amount,
      unallocatedAmount: remainingAmount,
      date: DateTime.now()
    ).toMap());

    // 4. Commit
    try {
      await batch.commit();
      if(mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(
           content: Text("Paid ₹$amount. Allocated: ₹${amount - remainingAmount}, Advance: ₹$remainingAmount"),
           backgroundColor: Colors.green
         ));
         _fetchData(); // Refresh
      }
    } catch(e) {
      debugPrint("Batch Error: $e");
      if(mounted) setState(() => loading = false);
    }
  }

  // Method to launch payment dialog for workers
  void _addPayment(Worker worker) {
    final amountController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Pay ${worker.name}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("This will automatically settle oldest unpaid work days first.", style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: AppTheme.inputDecoration("Amount", prefixText: "₹"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
               final amount = double.tryParse(amountController.text);
               if (amount != null && amount > 0) {
                 Navigator.pop(context);
                 _processPaymentAllocation(worker, amount);
               }
            },
            child: const Text("Pay & Settle"),
          ),
        ],
      ),
    );
  }

  void _addMaterialPayment(String materialName) {
    final amountController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Pay for $materialName"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Auto-settles oldest bills first.", style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: AppTheme.inputDecoration("Amount", prefixText: "₹"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
               final amount = double.tryParse(amountController.text);
               if (amount != null && amount > 0) {
                 Navigator.pop(context);
                 _processMaterialPayment(materialName, amount);
               }
            },
            child: const Text("Pay & Settle"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    
    if (errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Payments")),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 16),
                Text(errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontSize: 16)),
                const SizedBox(height: 20),
                ElevatedButton(onPressed: _fetchData, child: const Text("Retry"))
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Payments & Funds"),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
             Tab(text: "Worker Payments"),
             Tab(text: "Material Payments"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
           _buildWorkerList(),
           _buildMaterialList(),
        ],
      ),
    );
  }

  Widget _buildWorkerList() {
    if (workers.isEmpty) return const Center(child: Text("No workers found. Add workers first."));
    
    // Sort by pending balance descending (highest debt first)
    final sortedWorkers = List<Worker>.from(workers);
    sortedWorkers.sort((a, b) => (workerBalances[b.id] ?? 0).compareTo(workerBalances[a.id] ?? 0));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedWorkers.length,
      itemBuilder: (context, index) {
        final worker = sortedWorkers[index];
        final balance = workerBalances[worker.id] ?? 0;
        
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: AppTheme.primaryColor.withOpacity(0.2),
              child: Text(worker.name.isNotEmpty ? worker.name[0] : '?', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
            ),
            title: Text(worker.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("Role: ${worker.role}", style: const TextStyle(fontSize: 12)),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text("₹${balance.toStringAsFixed(0)}", 
                  style: TextStyle(
                    color: balance > 0 ? Colors.red : Colors.green, 
                    fontWeight: FontWeight.bold,
                    fontSize: 16
                  )
                ),
                if (balance > 0)
                  InkWell(
                    onTap: () => _addPayment(worker),
                    child: Text("PAY NOW", style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
                  )
              ],
            ),
            onTap: () => _addPayment(worker),
          ),
        );
      },
    );
  }

  Widget _buildMaterialList() {
    if (materialBalances.isEmpty) return const Center(child: Text("No material transactions found."));
    
    final sortedMaterials = materialBalances.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value)); 

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedMaterials.length,
      itemBuilder: (context, index) {
        final entry = sortedMaterials[index];
        final balance = entry.value;

        return Card(
          child: ListTile(
            leading: const CircleAvatar(
               backgroundColor: Colors.blueGrey,
               child: Icon(Icons.inventory_2, color: Colors.white, size: 20),
            ),
            title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text("₹${balance.toStringAsFixed(0)}", 
                  style: TextStyle(
                    color: balance > 0 ? Colors.red : Colors.green, 
                    fontWeight: FontWeight.bold,
                    fontSize: 14
                  )
                ),
                if (balance > 0)
                  InkWell(
                    onTap: () => _addMaterialPayment(entry.key),
                    child: Text("PAY NOW", style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
                  )
              ],
            ),
            onTap: () => _addMaterialPayment(entry.key),
          ),
        );
      },
    );
  }
}

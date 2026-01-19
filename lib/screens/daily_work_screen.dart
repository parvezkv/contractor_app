import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/work_entry.dart';
import 'package:contractor_app/models/worker.dart';
import 'package:contractor_app/models/material_rate.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';

class DailyWorkScreen extends StatefulWidget {
  final String? projectId;
  final String? projectName;
  final DateTime? selectedDate;
  
  const DailyWorkScreen({super.key, this.projectId, this.projectName, this.selectedDate});

  @override
  State<DailyWorkScreen> createState() => _DailyWorkScreenState();
}

class _DailyWorkScreenState extends State<DailyWorkScreen> {
  late DateTime selectedDate;
  final TextEditingController descController = TextEditingController();
  final TextEditingController extraChargesController = TextEditingController();

  List<Worker> availableWorkers = [];
  List<MaterialRate> availableMaterials = [];
  bool loadingData = true;

  List<WorkEntryWorker> selectedWorkers = [];
  List<WorkEntryMaterial> selectedMaterials = [];
  bool isHoliday = false;

  @override
  void initState() {
    super.initState();
    selectedDate = widget.selectedDate ?? DateTime.now();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      final wSnap = await FirebaseFirestore.instance.collection('workers').where('userId', isEqualTo: uid).get();
      final mSnap = await FirebaseFirestore.instance.collection('material_rates').where('userId', isEqualTo: uid).orderBy('date', descending: true).get();
      
      if (widget.projectId != null) {
        final start = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
        final end = start.add(const Duration(days: 1));
        
        final existingSnap = await FirebaseFirestore.instance
            .collection('work_entries')
            .where('userId', isEqualTo: uid)
            .where('projectId', isEqualTo: widget.projectId)
            .where('date', isGreaterThanOrEqualTo: start, isLessThan: end)
            .limit(1)
            .get();

        if (existingSnap.docs.isNotEmpty) {
           final entry = WorkEntry.fromSnapshot(existingSnap.docs.first);
           descController.text = entry.description;
           extraChargesController.text = entry.otherExpenses.toString();
           // Avoid duplicates if re-fetching
           selectedWorkers = List.from(entry.workers);
           selectedMaterials = List.from(entry.materials);
           isHoliday = entry.isHoliday;
        }
      }

      if (mounted) {
        setState(() {
          availableWorkers = wSnap.docs.map((d) => Worker.fromSnapshot(d)).toList();
          availableMaterials = mSnap.docs.map((d) => MaterialRate.fromSnapshot(d)).toList();
          loadingData = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching data: $e");
    }
  }

  void _saveEntry() async {
     final uid = FirebaseAuth.instance.currentUser?.uid;
     if (widget.projectId == null || uid == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Error: No Project or User")));
        return;
     }

     setState(() => loadingData = true);

    try {
      debugPrint("Attempting to save entry for Project: ${widget.projectId}, Date: $selectedDate");
      final entry = WorkEntry(
        userId: uid,
        projectId: widget.projectId!,
        date: selectedDate,
        materials: isHoliday ? [] : selectedMaterials,
        workers: isHoliday ? [] : selectedWorkers,
        description: descController.text.trim(),
        otherExpenses: isHoliday ? 0.0 : (double.tryParse(extraChargesController.text) ?? 0.0),
        isHoliday: isHoliday,
      );
      
      // Overwrite existing entry for this day
      final start = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      final end = start.add(const Duration(days: 1));
      
      final old = await FirebaseFirestore.instance
          .collection('work_entries')
          .where('userId', isEqualTo: uid)
          .where('projectId', isEqualTo: widget.projectId)
          .where('date', isGreaterThanOrEqualTo: start, isLessThan: end)
          .get();

      debugPrint("Found ${old.docs.length} existing entries to overwrite.");

      for(var doc in old.docs) {
        await doc.reference.delete();
      }

      await FirebaseFirestore.instance.collection('work_entries').add(entry.toMap());
      debugPrint("Entry saved successfully to Firestore.");
      
      if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Work Entry Saved Successfully!")));
         Navigator.pop(context);
      }
    } catch(e) {
       debugPrint("ERROR SAVING ENTRY: $e");
       if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error saving: $e")));
         setState(() => loadingData = false);
       }
    }
  }

  // ... (Worker Selection Dialog - Kept similar logic but updated UI)
  void _selectWorkers() async {
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Select Workers"),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availableWorkers.length,
                  itemBuilder: (context, index) {
                     final worker = availableWorkers[index];
                     final existingIndex = selectedWorkers.indexWhere((w) => w.workerId == worker.id);
                     final isSelected = existingIndex != -1;
                    
                    return CheckboxListTile(
                      title: Text(worker.name),
                      subtitle: Text("Rate: ₹${worker.dailyRate}"),
                      value: isSelected,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            selectedWorkers.add(WorkEntryWorker(
                              workerId: worker.id!,
                              name: worker.name,
                              dailyRate: worker.dailyRate,
                            ));
                          } else {
                            if (existingIndex != -1) selectedWorkers.removeAt(existingIndex);
                          }
                        });
                        this.setState(() {}); 
                      },
                    );
                  }
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Done"))],
            );
          },
        );
      },
    );
     setState(() {}); 
  }

  void _editWorkerDetails(WorkEntryWorker worker) async {
    final rateController = TextEditingController(text: worker.dailyRate.toStringAsFixed(0));
    final paidController = TextEditingController(text: worker.amountPaid.toStringAsFixed(0));
    final originalWorker = availableWorkers.where((w) => w.id == worker.workerId).firstOrNull;
    final baseRate = originalWorker?.dailyRate ?? 0.0;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Edit ${worker.name}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Base Rate: ₹$baseRate", style: TextStyle(color: Colors.grey[600], fontStyle: FontStyle.italic)),
            const SizedBox(height: 10),
            TextField(controller: rateController, keyboardType: TextInputType.number, decoration: AppTheme.inputDecoration("Daily Pay")),
            const SizedBox(height: 10),
            TextField(controller: paidController, keyboardType: TextInputType.number, decoration: AppTheme.inputDecoration("Paid Today")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              final newRate = double.tryParse(rateController.text) ?? worker.dailyRate;
              final newPaid = double.tryParse(paidController.text) ?? 0.0;
              setState(() {
                final index = selectedWorkers.indexWhere((w) => w.workerId == worker.workerId);
                if (index != -1) {
                  selectedWorkers[index] = WorkEntryWorker(
                    workerId: worker.workerId,
                    name: worker.name,
                    dailyRate: newRate,
                    amountPaid: newPaid,
                  );
                }
              });
              Navigator.pop(context);
            },
            child: const Text("Update"),
          )
        ],
      ),
    );
  }

  void _addMaterialUsage() async {
    final uniqueList = <MaterialRate>[];
    final seen = <String>{};
    for(var m in availableMaterials) {
      if(seen.add(m.name)) uniqueList.add(m);
    }

    MaterialRate? selectedMat;
    final qtyController = TextEditingController();
    final rateController = TextEditingController();
    final paidController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text("Add Material"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<MaterialRate>(
                    items: uniqueList.map((m) => DropdownMenuItem(value: m, child: Text(m.name))).toList(),
                    onChanged: (val) {
                       setState(() {
                         selectedMat = val;
                         rateController.text = val?.rate.toStringAsFixed(0) ?? '';
                       });
                    },
                    decoration: AppTheme.inputDecoration("Select Material"),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: qtyController, keyboardType: TextInputType.number, decoration: AppTheme.inputDecoration("Quantity")),
                  const SizedBox(height: 10),
                  TextField(controller: rateController, keyboardType: TextInputType.number, decoration: AppTheme.inputDecoration("Rate")),
                  const SizedBox(height: 10),
                  TextField(controller: paidController, keyboardType: TextInputType.number, decoration: AppTheme.inputDecoration("Paid Today")),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
              ElevatedButton(
                onPressed: () {
                  if (selectedMat != null && qtyController.text.isNotEmpty) {
                    final paid = double.tryParse(paidController.text) ?? 0.0;
                    final finalRate = double.tryParse(rateController.text) ?? selectedMat!.rate;
                    final qty = double.tryParse(qtyController.text) ?? 0;
                    
                    this.setState(() {
                      selectedMaterials.add(WorkEntryMaterial(
                        materialId: selectedMat!.id ?? '',
                        name: selectedMat!.name,
                        quantity: qty,
                        rate: finalRate,
                        amountPaid: paid,
                      ));
                    });
                  }
                  Navigator.pop(context);
                },
                child: const Text("Add"),
              )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loadingData) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final totalWages = selectedWorkers.fold(0.0, (s, w) => s + w.dailyRate);
    final totalMaterial = selectedMaterials.fold(0.0, (s, m) => s + (m.rate * m.quantity));
    final extraOps = double.tryParse(extraChargesController.text) ?? 0.0;
    
    final grandTotal = totalWages + totalMaterial + extraOps;
    final totalPaid = selectedWorkers.fold(0.0, (s, w) => s + w.amountPaid) + selectedMaterials.fold(0.0, (s, m) => s + m.amountPaid);
    final pendingTotal = grandTotal - totalPaid;

    return Scaffold(
      appBar: AppBar(title: Text(DateFormat('yyyy-MM-dd').format(selectedDate))),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            if (widget.projectName != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(12)),
                child: Text("Project: ${widget.projectName}", style: AppTheme.headingMedium.copyWith(color: AppTheme.primaryColor), textAlign: TextAlign.center),
              ),
             const SizedBox(height: 16),

             // Workers Section
             Card(
               color: isHoliday ? Colors.orange[50] : Colors.white,
               child: SwitchListTile(
                 title: const Text("Holiday / No Work", style: TextStyle(fontWeight: FontWeight.bold)),
                 subtitle: const Text("Mark this day as off. No costs will be recorded."),
                 value: isHoliday,
                 activeColor: Colors.orange,
                 onChanged: (val) => setState(() => isHoliday = val),
               ),
             ),
             const SizedBox(height: 16),

             if (!isHoliday) ...[
              _sectionHeader("Workers", totalWages, AppTheme.primaryColor, _selectWorkers),
            ...selectedWorkers.map((w) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(w.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("Cost: ₹${w.dailyRate} | Paid: ₹${w.amountPaid}", style: TextStyle(color: w.amountPaid >= w.dailyRate ? Colors.green : Colors.red)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                     IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _editWorkerDetails(w)),
                     IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => setState(() => selectedWorkers.remove(w))),
                  ],
                ),
              ),
            )),

            const SizedBox(height: 24),

            // Materials Section
            _sectionHeader("Materials", totalMaterial, AppTheme.accentColor, _addMaterialUsage),
             ...selectedMaterials.map((m) => Card(
               margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("Qty: ${m.quantity} @ ₹${m.rate} | Paid: ₹${m.amountPaid}", style: TextStyle(color: m.amountPaid >= (m.quantity*m.rate) ? Colors.green : Colors.red)),
                trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => setState(() => selectedMaterials.remove(m))),
              ),
            )),

            const SizedBox(height: 24),

            TextField(
              controller: extraChargesController,
              keyboardType: TextInputType.number,
              decoration: AppTheme.inputDecoration("Extra Charges (Op. Expenses)", prefixText: "₹"),
              onChanged: (_) => setState((){}),
            ),
            const SizedBox(height: 12),
             ], // End of !isHoliday check

             TextField(
              controller: descController,
              decoration: AppTheme.inputDecoration("Today's Note / Description"),
              maxLines: 2,
            ),

            const SizedBox(height: 30),
            
            if (!isHoliday)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
              child: Column(
                children: [
                  _summaryRow("Total Cost", grandTotal, AppTheme.primaryColor),
                  const Divider(),
                  _summaryRow("Paid", totalPaid, Colors.green),
                  _summaryRow("Unpaid (Pending)", pendingTotal, Colors.red),
                ],
              ),
            ),
            
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveEntry,
                child: const Text("SAVE ENTRY"),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, double total, Color color, VoidCallback onAdd) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTheme.headingMedium),
            Text("Day Total: ₹${total.toStringAsFixed(0)}", style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
        IconButton(
          onPressed: onAdd,
          icon: Icon(Icons.add_circle, color: color, size: 36),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, double val, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
           Text(label, style: const TextStyle(fontSize: 16)),
           Text("₹${val.toStringAsFixed(0)}", style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

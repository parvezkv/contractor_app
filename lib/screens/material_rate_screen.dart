import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/material_rate.dart';
import 'package:contractor_app/screens/material_history_screen.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';

class MaterialRateScreen extends StatefulWidget {
  const MaterialRateScreen({super.key});

  @override
  State<MaterialRateScreen> createState() => _MaterialRateScreenState();
}

class _MaterialRateScreenState extends State<MaterialRateScreen> {
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text("Please login")));

    return Scaffold(
      appBar: AppBar(title: const Text("Material Rates")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('material_rates')
            .where('userId', isEqualTo: uid)
            .orderBy('date', descending: true) 
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          final allRates = snapshot.data!.docs.map((doc) => MaterialRate.fromSnapshot(doc)).toList();
          
          if (allRates.isEmpty) return const Center(child: Text("No material rates added yet."));

          // Group by name and keep only the latest
          final Map<String, MaterialRate> uniqueMaterials = {};
          // Since it's ordered by date desc, the first one encountered is the latest
          for (var r in allRates) {
            if (!uniqueMaterials.containsKey(r.name)) {
              uniqueMaterials[r.name] = r;
            }
          }
          
          final latestRates = uniqueMaterials.values.toList();
          
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: latestRates.length,
            itemBuilder: (context, index) {
              final rate = latestRates[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blueGrey,
                    child: Text(rate.name[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                  ),
                  title: Text(rate.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("Latest: ₹${rate.rate.toStringAsFixed(2)}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                       IconButton(
                         icon: const Icon(Icons.edit, color: Colors.blue),
                         tooltip: "Update Rate",
                         onPressed: () {
                           Navigator.push(context, MaterialPageRoute(builder: (_) => AddMaterialRateScreen(initialName: rate.name)));
                         },
                       ),
                       IconButton(
                         icon: const Icon(Icons.history, color: Colors.grey),
                         tooltip: "View History",
                         onPressed: () {
                           Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialHistoryScreen(materialName: rate.name)));
                         },
                       ),
                       IconButton(
                         icon: const Icon(Icons.delete, color: Colors.red),
                         onPressed: () => _confirmDelete(context, rate),
                       ),
                    ],
                  ),
                  onTap: () {
                    // Default tap also opens history or update? Let's make it Update for convenience
                     Navigator.push(context, MaterialPageRoute(builder: (_) => AddMaterialRateScreen(initialName: rate.name)));
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddMaterialRateScreen())),
      ),
    );
  }

  void _confirmDelete(BuildContext context, MaterialRate rate) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Delete all history for ${rate.name}?"),
        content: const Text("This will delete the MATERIAL NAME from your list. It will NOT affect past work entries that used this material."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // Delete all rates with this name for this user? Or just this specific rate doc?
              // The view groups by name. If I delete this doc, the previous rate might show up as 'latest'.
              // User likely wants to delete the "Material" concept. 
              // I should query all docs with this name and delete them to remove it from "Available Materials".
              
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid != null) {
                 final batch = FirebaseFirestore.instance.batch();
                 final snaps = await FirebaseFirestore.instance.collection('material_rates')
                     .where('userId', isEqualTo: uid)
                     .where('name', isEqualTo: rate.name)
                     .get();
                 
                 for(var d in snaps.docs) {
                   batch.delete(d.reference);
                 }
                 await batch.commit();
              }

              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Delete All", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}

class AddMaterialRateScreen extends StatefulWidget {
  final String? initialName;
  const AddMaterialRateScreen({super.key, this.initialName});

  @override
  State<AddMaterialRateScreen> createState() => _AddMaterialRateScreenState();
}

class _AddMaterialRateScreenState extends State<AddMaterialRateScreen> {
  late TextEditingController nameController;
  final TextEditingController rateController = TextEditingController();
  DateTime selectedDate = DateTime.now();
  bool loading = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.initialName ?? '');
  }

  void _save() async {
    if (nameController.text.isEmpty || rateController.text.isEmpty) return;

    setState(() => loading = true);

    try {
      final rate = double.parse(rateController.text.trim());
      final uid = FirebaseAuth.instance.currentUser?.uid;
      
      if (uid != null) {
        final material = MaterialRate(
          userId: uid,
          name: nameController.text.trim(),
          rate: rate,
          date: selectedDate,
        );

        await FirebaseFirestore.instance.collection('material_rates').add(material.toMap());
        
        // Auto-update work entries for the effective date
        await _updateExistingEntries(uid, material.name, rate, selectedDate);

        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Rate Updated!")));
      }
    } catch (e, stack) {
      debugPrint("Error saving rate: $e\n$stack");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _updateExistingEntries(String uid, String matName, double newRate, DateTime date) async {
    try {
      final start = DateTime(date.year, date.month, date.day);
      final end = start.add(const Duration(days: 1));

      final snapshot = await FirebaseFirestore.instance
          .collection('work_entries')
          .where('userId', isEqualTo: uid)
          .where('date', isGreaterThanOrEqualTo: start, isLessThan: end)
          .get();

      int updatedCount = 0;
      final batch = FirebaseFirestore.instance.batch();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        List<dynamic> materials = List.from(data['materials'] ?? []);
        bool changed = false;

        final updatedMaterials = materials.map((m) {
          final map = m as Map<String, dynamic>;
          if (map['name'] == matName) {
            // Found the material, update rate
            // Note: We leave amountPaid as is. The user can update it manually if needed.
            changed = true;
            return {
              ...map,
              'rate': newRate,
            };
          }
          return map;
        }).toList();

        if (changed) {
          batch.update(doc.reference, {'materials': updatedMaterials});
          updatedCount++;
        }
      }

      if (updatedCount > 0) {
        await batch.commit();
        if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(SnackBar(
             content: Text("Updated $updatedCount work entries for ${DateFormat('dd MMM').format(date)}"),
             backgroundColor: Colors.green,
           ));
        }
      }
    } catch (e) {
      debugPrint("Error updating existing entries: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Update / Add Rate")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: nameController,
              decoration: AppTheme.inputDecoration("Material Name (e.g. Cement)"),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: rateController,
              keyboardType: TextInputType.number,
              decoration: AppTheme.inputDecoration("Current Rate", prefixText: "₹"),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text("Effective Date: ${DateFormat('yyyy-MM-dd').format(selectedDate)}"),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => selectedDate = picked);
                  },
                  child: const Text("Change Date"),
                ),
              ],
            ),
            const SizedBox(height: 30),
            loading
                ? const CircularProgressIndicator()
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _save,
                      child: const Text("Save New Rate"),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

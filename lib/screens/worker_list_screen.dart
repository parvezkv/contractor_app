import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/models/worker.dart';
import 'package:contractor_app/theme/app_theme.dart';

class WorkerListScreen extends StatelessWidget {
  const WorkerListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text("Please login")));

    return Scaffold(
      appBar: AppBar(title: const Text("Worker Management")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('workers')
            .where('userId', isEqualTo: uid)
            .orderBy('name')
            .snapshots(),
        builder: (context, wSnapshot) {
          if (wSnapshot.hasError) return const Center(child: Text("Error loading workers"));
          if (wSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          final workers = wSnapshot.data!.docs.map((doc) => Worker.fromSnapshot(doc)).toList();
          
          if (workers.isEmpty) return const Center(child: Text("No workers found"));

          return ListView.builder(
             padding: const EdgeInsets.all(16),
             itemCount: workers.length,
             itemBuilder: (context, index) {
               final worker = workers[index];
               return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.primaryColor.withOpacity(0.2),
                      child: Text(worker.name.isNotEmpty ? worker.name[0].toUpperCase() : '?', 
                        style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(worker.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Role: ${worker.role} | Rate: ₹${worker.dailyRate}"),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddWorkerScreen(workerToEdit: worker))),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.grey),
                          onPressed: () => _confirmDelete(context, worker),
                        ),
                      ],
                    ),
                  ),
               );
             },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddWorkerScreen())),
      ),
    );
  }

  void _confirmDelete(BuildContext context, Worker worker) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Delete ${worker.name}?"),
        content: const Text("This will remove the worker from your list. Historical work entries will NOT be affected."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await FirebaseFirestore.instance.collection('workers').doc(worker.id).delete();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}

class AddWorkerScreen extends StatefulWidget {
  final Worker? workerToEdit;
  const AddWorkerScreen({super.key, this.workerToEdit});

  @override
  State<AddWorkerScreen> createState() => _AddWorkerScreenState();
}

class _AddWorkerScreenState extends State<AddWorkerScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController nameController;
  late TextEditingController phoneController;
  late TextEditingController rateController;
  String selectedRole = 'Helper';
  final List<String> roles = ['Mason', 'Helper', 'Carpenter', 'Plumber', 'Electrician', 'Other'];
  bool loading = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.workerToEdit?.name ?? '');
    phoneController = TextEditingController(text: widget.workerToEdit?.phone ?? '');
    rateController = TextEditingController(text: widget.workerToEdit?.dailyRate.toString() ?? '');
    if (widget.workerToEdit != null && roles.contains(widget.workerToEdit!.role)) {
      selectedRole = widget.workerToEdit!.role;
    }
  }

  void _saveWorker() async {
    if (!_formKey.currentState!.validate()) return;
    
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => loading = true);

    try {
      final workerData = {
        'userId': uid,
        'name': nameController.text.trim(),
        'phone': phoneController.text.trim(),
        'role': selectedRole,
        'dailyRate': double.tryParse(rateController.text.trim()) ?? 0.0,
        'joinedDate': widget.workerToEdit?.joinedDate != null 
            ? Timestamp.fromDate(widget.workerToEdit!.joinedDate) 
            : FieldValue.serverTimestamp(),
      };

      if (widget.workerToEdit != null) {
        // Update existing
        await FirebaseFirestore.instance.collection('workers').doc(widget.workerToEdit!.id).update(workerData);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Worker Updated!")));
      } else {
        // Add new
        await FirebaseFirestore.instance.collection('workers').add(workerData);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Worker Added!")));
      }
      
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.workerToEdit != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? "Edit Worker" : "Add Worker")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: nameController,
                decoration: AppTheme.inputDecoration("Worker Name"),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: phoneController,
                decoration: AppTheme.inputDecoration("Phone Number (Optional)"),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: rateController,
                decoration: AppTheme.inputDecoration("Daily Rate", prefixText: "₹"),
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedRole,
                items: roles.map((role) => DropdownMenuItem(value: role, child: Text(role))).toList(),
                onChanged: (val) => setState(() => selectedRole = val!),
                decoration: AppTheme.inputDecoration("Role"),
              ),
              const SizedBox(height: 30),
              loading
                  ? const Center(child: CircularProgressIndicator())
                  : SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _saveWorker,
                        child: Text(isEdit ? "Update Worker" : "Save Worker"),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

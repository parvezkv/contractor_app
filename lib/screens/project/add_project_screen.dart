import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/project.dart';

import 'package:firebase_auth/firebase_auth.dart';

class AddProjectScreen extends StatefulWidget {
  const AddProjectScreen({super.key});

  @override
  State<AddProjectScreen> createState() => _AddProjectScreenState();
}

class _AddProjectScreenState extends State<AddProjectScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController clientController = TextEditingController();
  final TextEditingController locationController = TextEditingController();
  final TextEditingController amountController = TextEditingController(); 
  DateTime selectedDate = DateTime.now();
  
  bool loading = false;

  void _saveProject() async {
    if (!_formKey.currentState!.validate()) return;
    
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("User not logged in!")));
      return;
    }

    setState(() => loading = true);

    try {
      final project = Project(
        userId: uid,
        name: nameController.text.trim(),
        clientName: clientController.text.trim(),
        location: locationController.text.trim(),
        contractAmount: double.tryParse(amountController.text.trim()) ?? 0.0,
        startDate: selectedDate,
      );

      await FirebaseFirestore.instance.collection('projects').add(project.toMap());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Project Created Successfully!")));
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
    return Scaffold(
      appBar: AppBar(title: const Text("Add New Project")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Project Name"),
                validator: (val) => val == null || val.isEmpty ? "Enter Name" : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                 controller: clientController,
                decoration: const InputDecoration(labelText: "Client Name"),
                validator: (val) => val == null || val.isEmpty ? "Enter Client Name" : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: locationController,
                decoration: const InputDecoration(labelText: "Location"),
                validator: (val) => val == null || val.isEmpty ? "Enter Location" : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: amountController,
                decoration: const InputDecoration(labelText: "Contract Amount (₹)"),
                keyboardType: TextInputType.number,
                validator: (val) => val == null || val.isEmpty ? "Enter Amount" : null,
              ),
              const SizedBox(height: 20),
              ListTile(
                title: const Text("Start Date"),
                subtitle: Text("${selectedDate.toLocal()}".split(' ')[0]),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => selectedDate = picked);
                },
              ),
              const SizedBox(height: 30),
              loading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _saveProject,
                      child: const Text("Create Project"),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/screens/project/project_details_screen.dart';
import 'package:contractor_app/screens/project/add_project_screen.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';

class ProjectListScreen extends StatelessWidget {
  const ProjectListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text("Please login to view projects")));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Projects")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('projects')
            .where('userId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          var projects = snapshot.data!.docs
              .map((doc) => Project.fromSnapshot(doc))
              .where((p) => !p.isDeleted) // Client-side filter for Bin feature
              .toList();
          
          // Sort newest first
          projects.sort((a, b) => b.startDate.compareTo(a.startDate)); 

          if (projects.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   const Icon(Icons.apartment, size: 64, color: Colors.grey),
                   const SizedBox(height: 16),
                   const Text("No projects yet.", style: TextStyle(fontSize: 18, color: Colors.grey)),
                   const SizedBox(height: 16),
                   ElevatedButton(
                     onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProjectScreen())),
                     child: const Text("Create First Project"),
                   )
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: projects.length,
            itemBuilder: (context, index) {
              final project = projects[index];
              final received = project.totalPaidByClient;
              final remainingToGet = project.contractAmount - received;

              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(project.name, style: AppTheme.headingMedium.copyWith(fontSize: 18)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text("${project.clientName} • ${project.location}", style: AppTheme.subtitleStyle),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _projectStat("Contract", "₹${project.contractAmount.toStringAsFixed(0)}", Colors.blue),
                          _projectStat("Pending", "₹${remainingToGet.toStringAsFixed(0)}", 
                              remainingToGet > 0 ? Colors.orange : Colors.green),
                        ],
                      ),
                    ],
                  ),
                  onTap: () {
                     Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ProjectDetailsScreen(project: project)),
                    );
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.grey),
                    onPressed: () => _confirmDelete(context, project),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddProjectScreen()),
          );
        },
      ),
    );
  }

  Widget _projectStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }

  void _confirmDelete(BuildContext context, Project project) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Move '${project.name}' to Bin?"),
        content: const Text("This project will be moved to the Recycle Bin. You can restore it later or delete it permanently from there."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // Soft Delete
              await FirebaseFirestore.instance.collection('projects').doc(project.id).update({
                'isDeleted': true,
              });
              
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text("Project moved to Bin"),
                ));
              }
            },
            child: const Text("Move to Bin", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}

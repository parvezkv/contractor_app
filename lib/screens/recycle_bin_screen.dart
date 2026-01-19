import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/theme/app_theme.dart';

class RecycleBinScreen extends StatelessWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text("Please login")));

    return Scaffold(
      appBar: AppBar(title: const Text("Recycle Bin")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('projects')
            .where('userId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          // Filter for deleted projects
          final projects = snapshot.data!.docs
              .map((doc) => Project.fromSnapshot(doc))
              .where((p) => p.isDeleted)
              .toList();
          
          if (projects.isEmpty) {
             return const Center(
               child: Column(
                 mainAxisAlignment: MainAxisAlignment.center,
                 children: [
                   Icon(Icons.delete_outline, size: 64, color: Colors.grey),
                   SizedBox(height: 16),
                   Text("Bin is empty", style: TextStyle(fontSize: 18, color: Colors.grey)),
                 ],
               ),
             );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: projects.length,
            itemBuilder: (context, index) {
              final project = projects[index];
              return Card(
                color: Colors.grey[100],
                child: ListTile(
                  title: Text(project.name, style: const TextStyle(fontWeight: FontWeight.bold, decoration: TextDecoration.lineThrough, color: Colors.grey)),
                  subtitle: const Text("Deleted (Tap to Restore or Delete)"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.restore, color: Colors.green),
                        tooltip: "Restore Project",
                        onPressed: () => _restoreProject(context, project),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_forever, color: Colors.red),
                        tooltip: "Delete Permanently",
                        onPressed: () => _confirmPermanentDelete(context, project),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _restoreProject(BuildContext context, Project project) async {
    await FirebaseFirestore.instance.collection('projects').doc(project.id).update({
      'isDeleted': false,
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Project Restored!")));
    }
  }

  void _confirmPermanentDelete(BuildContext context, Project project) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Permanently Delete '${project.name}'?"),
        content: const Text("This action cannot be undone. The project and its history will be lost forever."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
               await FirebaseFirestore.instance.collection('projects').doc(project.id).delete();
               if(context.mounted) Navigator.pop(context);
            },
            child: const Text("Delete Forever", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}

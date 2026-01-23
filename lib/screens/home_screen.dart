import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/screens/daily_work_screen.dart';
import 'material_rate_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _handleDailyWorkEntry(BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('projects')
          .where('userId', isEqualTo: uid)
          .where('isDeleted', isEqualTo: false)
          .get();

      final projects = snap.docs.map((d) => Project.fromSnapshot(d)).toList();

      if (projects.isEmpty) {
        if (context.mounted) {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please create a Project first!")));
        }
        return;
      }

      if (projects.length == 1) {
        if (context.mounted) {
          _navigateToDailyWork(context, projects.first);
        }
        return;
      }

      // Multiple projects - Show Dialog
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text("Select Project"),
            children: projects.map((p) => SimpleDialogOption(
              onPressed: () {
                Navigator.pop(ctx); // Close dialog
                _navigateToDailyWork(context, p);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(p.name, style: const TextStyle(fontSize: 16)),
              ),
            )).toList(),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error loading projects: $e")));
      }
    }
  }

  void _navigateToDailyWork(BuildContext context, Project project) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DailyWorkScreen(
          projectId: project.id,
          projectName: project.name,
          selectedDate: DateTime.now(), // Default to today
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Contractor Dashboard"),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pop(context); // logout → back to login
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              child: const Text("Add Material Rate"),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MaterialRateScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: null,
              child: const Text("Manage Workers (Coming Soon)"),
            ),
            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: () => _handleDailyWorkEntry(context),
              child: const Text("Daily Work Entry"),
            ),
            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: null,
              child: const Text("Payments & FCFS (Coming Soon)"),
            ),
          ],
        ),
      ),
    );
  }
}

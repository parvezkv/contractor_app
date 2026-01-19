import 'package:flutter/material.dart';
import 'material_rate_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
              onPressed: null,
              child: const Text("Daily Work Entry (Coming Soon)"),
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

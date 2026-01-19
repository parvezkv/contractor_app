
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DebugConnectionScreen extends StatefulWidget {
  const DebugConnectionScreen({super.key});

  @override
  State<DebugConnectionScreen> createState() => _DebugConnectionScreenState();
}

class _DebugConnectionScreenState extends State<DebugConnectionScreen> {
  String status = "Ready to test.";
  List<String> logs = [];

  void _log(String m) {
    setState(() {
      logs.add("${DateTime.now().toIso8601String().split('T')[1].substring(0, 8)}: $m");
    });
    debugPrint("DEBUG_TEST: $m");
  }

  Future<void> _runTest() async {
    setState(() {
      status = "Testing...";
      logs.clear();
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _log("ERROR: No User Logged In!");
        setState(() => status = "Failed: Auth");
        return;
      }
      _log("User ID: ${user.uid}");

      // 1. Test Write
      _log("Step 1: Attempting Write to 'debug_tests'...");
      final docRef = FirebaseFirestore.instance.collection('debug_tests').doc('test_${user.uid}');
      await docRef.set({
        'timestamp': FieldValue.serverTimestamp(),
        'userId': user.uid,
        'message': 'Hello from Device',
      });
      _log("✅ Write Successful!");

      // 2. Test Read
      _log("Step 2: Attempting Read...");
      final snap = await docRef.get();
      if (snap.exists) {
        _log("✅ Read Successful! Data: ${snap.data()}");
      } else {
        _log("❌ Read Failed: Document not found after write.");
      }

      // 3. Test Query (Common failure point with rules)
      _log("Step 3: Attempting Query (my entries)...");
      final querySnap = await FirebaseFirestore.instance
          .collection('work_entries')
          .where('userId', isEqualTo: user.uid)
          .limit(1)
          .get();
      _log("✅ Query Successful! Found ${querySnap.docs.length} docs.");

      setState(() => status = "Test Complete: Success");

    } catch (e) {
      _log("❌ EXCEPTION: $e");
      setState(() => status = "Test Failed: Exception");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Connection Debugger")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text("Status: $status", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _runTest, child: const Text("RUN DIAGNOSTIC TEST")),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: logs.length,
                itemBuilder: (context, index) => Text(logs[index], style: const TextStyle(fontFamily: 'monospace')),
              ),
            )
          ],
        ),
      ),
    );
  }
}

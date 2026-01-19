import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Explicitly disable persistence to force immediate network usage
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  runApp(const DbCheckApp());
}

class DbCheckApp extends StatelessWidget {
  const DbCheckApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: DbDebugScreen());
  }
}

class DbDebugScreen extends StatefulWidget {
  @override
  State<DbDebugScreen> createState() => _DbDebugScreenState();
}

class _DbDebugScreenState extends State<DbDebugScreen> {
  String status = "Ready to test";
  String userId = "Not Logged In";

  @override
  void initState() {
    super.initState();
    userId = FirebaseAuth.instance.currentUser?.uid ?? "No User";
  }

  Future<void> _testWrite() async {
    setState(() => status = "Attempting write (Timeout 10s)...");
    try {
      final docRef = FirebaseFirestore.instance.collection('test_connectivity').doc('ping');
      
      // Add timeout to force error if hanging
      await docRef.set({
        'timestamp': FieldValue.serverTimestamp(),
        'message': 'Hello from Device',
        'userId': FirebaseAuth.instance.currentUser?.uid,
      }).timeout(const Duration(seconds: 10));
      
      setState(() => status = "SUCCESS! wrote to 'test_connectivity/ping'.\nCheck Firestore Console now.");
    } catch (e) {
      debugPrint("Write Failed: $e");
      setState(() => status = "FAILED:\n$e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("DB Diagnostic")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text("User ID: $userId", style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _testWrite, child: const Text("Test Write to Firestore")),
            const SizedBox(height: 20),
            Text(status, style: TextStyle(color: status.startsWith("SUCCESS") ? Colors.green : Colors.red)),
          ],
        ),
      ),
    );
  }
}

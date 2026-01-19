import 'package:flutter/material.dart';
import 'package:contractor_app/services/auth_service.dart';
import 'login_screen.dart';
import 'material_rate_screen.dart';
import 'worker_list_screen.dart';
import 'daily_work_screen.dart';
import 'payment_screen.dart';
import 'project/project_list_screen.dart';
import 'recycle_bin_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/models/work_entry.dart';
import 'package:contractor_app/models/payment.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_SummaryData> _summaryFuture;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  void _fetchData() {
    setState(() {
      _summaryFuture = _loadSummary();
    });
  }

  Future<void> _logout(BuildContext context) async {
    await AuthService().signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Dashboard"),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.indigo),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                   Icon(Icons.construction, color: Colors.white, size: 48),
                   SizedBox(height: 12),
                   Text("Contractor App", style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard),
              title: const Text('Dashboard'),
              onTap: () => Navigator.pop(context), // Already here
            ),
            ListTile(
              leading: const Icon(Icons.apartment),
              title: const Text('Projects'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const ProjectListScreen())).then((_) => _fetchData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.payment),
              title: const Text('Payments'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentScreen())).then((_) => _fetchData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: const Text('Materials'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const MaterialRateScreen())).then((_) => _fetchData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.people),
              title: const Text('Workers'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkerListScreen())).then((_) => _fetchData());
              },
            ),
            const Divider(),
             ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Recycle Bin'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RecycleBinScreen())).then((_) => _fetchData());
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout', style: TextStyle(color: Colors.red)),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FutureBuilder<_SummaryData>(
                future: _summaryFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox(height: 150, child: Center(child: CircularProgressIndicator()));
                  }
                  
                  if (snapshot.hasError) {
                    debugPrint("Dashboard Error: ${snapshot.error}");
                    return Card(
                      color: Colors.red[50], 
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text("Error loading data: ${snapshot.error}", style: const TextStyle(color: Colors.red)),
                      )
                    );
                  }
                  
                  final data = snapshot.data ?? _SummaryData(0, 0, 0, 0);
                                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _StatCard(
                            title: "To Get", 
                            amount: data.totalToGet, 
                            color: Colors.green, 
                            icon: Icons.download
                          )),
                          const SizedBox(width: 16),
                          Expanded(child: _StatCard(
                            title: "Pending", 
                            amount: data.totalPending, 
                            color: Colors.red, 
                            icon: Icons.upload,
                            subtitle: "Workers: ₹${data.pendingWorkers.toStringAsFixed(0)}\nMaterials: ₹${data.pendingMaterials.toStringAsFixed(0)}",
                          )),
                        ],
                      ),
                    ],
                  );
                }
              ),

              const SizedBox(height: 24),
              const Text("Quick Actions", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                   _ActionCard(
                     title: "Projects",
                     icon: Icons.apartment,
                     color: Colors.indigo,
                     onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProjectListScreen())).then((_) => _fetchData()),
                   ),
                   _ActionCard(
                     title: "Payments",
                     icon: Icons.payment,
                     color: Colors.teal,
                     onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentScreen())).then((_) => _fetchData()),
                   ),
                   _ActionCard(
                     title: "Materials",
                     icon: Icons.inventory_2,
                     color: Colors.blueGrey,
                     onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MaterialRateScreen())).then((_) => _fetchData()),
                   ),
                   _ActionCard(
                     title: "Workers",
                     icon: Icons.people,
                     color: Colors.orange,
                     onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkerListScreen())).then((_) => _fetchData()),
                   ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<_SummaryData> _loadSummary() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        debugPrint("Dashboard: No User ID found");
        return _SummaryData(0, 0, 0, 0);
      }

      debugPrint("Fetching summary for user: $uid");

      // 1. Projects (Money To Get)
      final projectsSnap = await FirebaseFirestore.instance.collection('projects').where('userId', isEqualTo: uid).get();
      double toGet = 0;
      Set<String> activeProjectIds = {};
      int deletedProjectsCount = 0;

      for (var doc in projectsSnap.docs) {
        final data = doc.data();
        // Skip deleted projects
        if ((data['isDeleted'] ?? false) == true) {
           deletedProjectsCount++;
           debugPrint("Skipping Deleted Project: ${data['name']} (${doc.id})");
           continue;
        }
        
        activeProjectIds.add(doc.id);
        debugPrint("Active Project: ${data['name']} (${doc.id})");

        double contract = (data['contractAmount'] ?? 0).toDouble(); 
        double paid = (data['totalPaidByClient'] ?? data['receivedAmount'] ?? 0).toDouble();
        toGet += (contract - paid);
      }
      debugPrint("Found ${activeProjectIds.length} active projects, skipped $deletedProjectsCount deleted.");

      // 2. Pending Payments (Breakdown)
      final entriesSnap = await FirebaseFirestore.instance.collection('work_entries').where('userId', isEqualTo: uid).get();
      final paymentsSnap = await FirebaseFirestore.instance.collection('payments').where('userId', isEqualTo: uid).get();

      double totalWorkerCost = 0;
      double totalWorkerPaidDaily = 0;
      double totalMaterialCost = 0;
      double totalMaterialPaidDaily = 0;
      double totalOtherExpenses = 0;
      
      int skippedEntries = 0;

      for (var doc in entriesSnap.docs) {
        final data = doc.data();
        
        // Skip entries for deleted projects
        if (!activeProjectIds.contains(data['projectId'])) {
           skippedEntries++;
           continue;
        }

        totalOtherExpenses += (data['otherExpenses'] ?? 0).toDouble();
        
        List workers = data['workers'] ?? [];
        for(var w in workers) {
            totalWorkerCost += (w['dailyRate'] ?? 0).toDouble();
            totalWorkerPaidDaily += (w['amountPaid'] ?? 0).toDouble();
        }

        List materials = data['materials'] ?? [];
        for(var m in materials) {
            double rate = (m['rate'] ?? 0).toDouble();
            double qty = (m['quantity'] ?? 0).toDouble();
            totalMaterialCost += (rate * qty);
            totalMaterialPaidDaily += (m['amountPaid'] ?? 0).toDouble();
        }
      }
      debugPrint("Processed Entries: ${entriesSnap.docs.length - skippedEntries}, Skipped: $skippedEntries");

      double workerLumpSum = 0;
      double materialLumpSum = 0;
      for(var doc in paymentsSnap.docs) {
        final d = doc.data();
        double val = (d['unallocatedAmount'] ?? d['amount'] ?? 0).toDouble();
        String type = d['type'] ?? 'worker';
        if (type == 'worker') {
          workerLumpSum += val;
        } else if (type == 'material') {
          materialLumpSum += val;
        }
      }

      // Calculate separate pendings
      double workerPending = totalWorkerCost - (totalWorkerPaidDaily + workerLumpSum);
      double materialPending = totalMaterialCost - (totalMaterialPaidDaily + materialLumpSum);
      
      // Total includes unassigned expenses if any, but let's stick to W+M for breakdown
      double totalPending = workerPending + materialPending + totalOtherExpenses;
      
      debugPrint("Summary Loaded: ToGet=$toGet, Pending=$totalPending (W=$workerPending, M=$materialPending)");
      return _SummaryData(toGet, totalPending, workerPending, materialPending); 

    } catch (e, stack) {
      debugPrint("Error loading summary: $e\n$stack");
      rethrow;
    }
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final double amount;
  final Color color;
  final IconData icon;
  final String? subtitle;

  const _StatCard({required this.title, required this.amount, required this.color, required this.icon, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold))),
            ],
          ),
          const SizedBox(height: 12),
          Text("₹${amount.toStringAsFixed(0)}", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
          
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, style: TextStyle(color: color.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.w500)),
          ]
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({required this.title, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _SummaryData {
  final double totalToGet;
  final double totalPending;
  final double pendingWorkers;
  final double pendingMaterials;
  _SummaryData(this.totalToGet, this.totalPending, this.pendingWorkers, this.pendingMaterials);
}

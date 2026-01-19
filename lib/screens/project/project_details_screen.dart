import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contractor_app/models/project.dart';
import 'package:contractor_app/models/work_entry.dart';
import 'package:contractor_app/screens/daily_work_screen.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:contractor_app/theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';
import 'package:contractor_app/screens/debug_connection_screen.dart';

class ProjectDetailsScreen extends StatefulWidget {
  final Project project;
  const ProjectDetailsScreen({super.key, required this.project});

  @override
  State<ProjectDetailsScreen> createState() => _ProjectDetailsScreenState();
}

class _ProjectDetailsScreenState extends State<ProjectDetailsScreen> {
  // Share Options State
  bool shareDesc = true;
  bool shareMaterial = true;
  bool shareWorker = true;
  bool shareFinancials = false; // Default off for privacy

  // ... inside _ProjectDetailsScreenState

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report, color: Colors.red),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DebugConnectionScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => _showShareDialog(),
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('work_entries')
            .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
            .where('projectId', isEqualTo: widget.project.id)
            .orderBy('date', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          final entries = snapshot.data!.docs.map((doc) => WorkEntry.fromSnapshot(doc)).toList();
          
          // Calculate Totals
          double totalProjectCost = 0;
          double totalSettledByContractor = 0; // Amount paid by contractor to workers/materials

          for(var e in entries) {
            totalProjectCost += e.totalCost;
            // Sum up amountPaid from workers and materials inside the entry
            double paidOnDay = 0;
            for(var w in e.workers) paidOnDay += w.amountPaid;
            for(var m in e.materials) paidOnDay += m.amountPaid;
            totalSettledByContractor += paidOnDay;
          }

          final clientPaid = widget.project.totalPaidByClient;
          final clientPending = widget.project.contractAmount - clientPaid;
          final contractorPending = totalProjectCost - totalSettledByContractor; // Due to workers

          return Column(
            children: [
              // Financial Summary Card
              Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      _summaryRow("Contract Value", "₹${widget.project.contractAmount.toStringAsFixed(0)}", 
                          isBold: true, color: Colors.indigo, onEdit: () => _editContractAmount(context)),
                      const Divider(),
                      _summaryRow("Client Paid", "₹${clientPaid.toStringAsFixed(0)}", color: Colors.green),
                      _summaryRow("Client Pending (To Get)", "₹${clientPending.toStringAsFixed(0)}", 
                          color: clientPending > 0 ? Colors.orange : Colors.green, isBold: true),
                      const Divider(),
                      _summaryRow("Total Work Cost", "₹${totalProjectCost.toStringAsFixed(0)}", isBold: true),
                      _summaryRow("Settled", "₹${totalSettledByContractor.toStringAsFixed(0)}", color: Colors.blue),
                    ],
                  ),
                ),
              ),

              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Daily Timeline", style: AppTheme.headingMedium),
                ),
              ),

              // Generated Date List
              Expanded(
                child: Builder(
                  builder: (context) {
                     // 1. Create a Map of entries for quick lookup
                     final Map<String, WorkEntry> entryMap = {};
                     for (var e in entries) {
                       final key = DateFormat('yyyy-MM-dd').format(e.date);
                       entryMap[key] = e;
                     }

                     // 2. Generate List of Dates from Today down to StartDate
                     final List<DateTime> dateList = [];
                     final now = DateTime.now();
                     final start = widget.project.startDate;
                     // Ensure we include at least today, and don't go into infinite loop if dates are weird
                     DateTime current = DateTime(now.year, now.month, now.day);
                     final end = DateTime(start.year, start.month, start.day);

                     while (!current.isBefore(end)) {
                       dateList.add(current);
                       current = current.subtract(const Duration(days: 1));
                     }
                     // Always ensure we show something
                     if (dateList.isEmpty) dateList.add(now);

                     return ListView.builder(
                       itemCount: dateList.length,
                       itemBuilder: (context, index) {
                         final date = dateList[index];
                         final key = DateFormat('yyyy-MM-dd').format(date);
                         final entry = entryMap[key];

                         if (entry != null) {
                           return _buildTimelineItem(entry);
                         } else {
                           return _buildEmptyDayItem(date);
                         }
                       },
                     );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showReceiveMoneyDialog,
        label: const Text("Receive Payment"),
        icon: const Icon(Icons.attach_money),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildTimelineItem(WorkEntry entry) {
    if (entry.isHoliday) {
      return Card(
        color: Colors.orange[50], // Visual cue for holiday
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: InkWell(
          onTap: () {
            Navigator.push(
               context, 
               MaterialPageRoute(builder: (_) => DailyWorkScreen(
                 projectId: widget.project.id,
                 projectName: widget.project.name,
                 selectedDate: entry.date,
               ))
             );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                _buildDateLeading(entry.date, color: Colors.orange),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Holiday / No Work", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
                      if (entry.description.isNotEmpty) 
                        Text(entry.description, style: const TextStyle(fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
                const Icon(Icons.edit, color: Colors.grey),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ExpansionTile(
        leading: _buildDateLeading(entry.date),
        title: Text("Cost: ₹${entry.totalCost.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text("${entry.workers.length} Workers | ${entry.materials.length} Materials"),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Add Edit Button inside the expanded view for clarity
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text("Edit Entry"),
                    onPressed: () {
                       Navigator.push(
                         context, 
                         MaterialPageRoute(builder: (_) => DailyWorkScreen(
                           projectId: widget.project.id,
                           projectName: widget.project.name,
                           selectedDate: entry.date,
                         ))
                       );
                    },
                  ),
                ),

                if (entry.description.isNotEmpty) ...[
                   Text("Note: ${entry.description}", style: const TextStyle(fontStyle: FontStyle.italic)),
                   const SizedBox(height: 8),
                ],
                if (entry.workers.isNotEmpty) ...[
                  const Text("Workers", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Table(
                    border: TableBorder.all(color: Colors.grey.shade300),
                    columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
                    children: [
                       const TableRow(children: [Text(" Name", style: TextStyle(color: Colors.grey)), Text(" Rate", style: TextStyle(color: Colors.grey)), Text(" Paid", style: TextStyle(color: Colors.grey))]),
                       ...entry.workers.map((w) => TableRow(
                        children: [
                          Padding(padding: const EdgeInsets.all(4), child: Text(w.name)),
                          Padding(padding: const EdgeInsets.all(4), child: Text("₹${w.dailyRate}")),
                          Padding(padding: const EdgeInsets.all(4), child: Text("₹${w.amountPaid}", style: TextStyle(color: w.amountPaid < w.dailyRate ? Colors.red : Colors.green))),
                        ]
                      ))
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.materials.isNotEmpty) ...[
                  const Text("Materials", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Table(
                     border: TableBorder.all(color: Colors.grey.shade300),
                     columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
                     children: [
                       const TableRow(children: [Text(" Item", style: TextStyle(color: Colors.grey)), Text(" Cost", style: TextStyle(color: Colors.grey)), Text(" Paid", style: TextStyle(color: Colors.grey))]),
                        ...entry.materials.map((m) => TableRow(
                        children: [
                          Padding(padding: const EdgeInsets.all(4), child: Text("${m.name} (${m.quantity})")),
                          Padding(padding: const EdgeInsets.all(4), child: Text("₹${(m.rate * m.quantity).toStringAsFixed(0)}")),
                          Padding(padding: const EdgeInsets.all(4), child: Text("₹${m.amountPaid}", style: TextStyle(color: m.amountPaid < (m.rate*m.quantity) ? Colors.red : Colors.green))),
                        ]
                      ))
                     ],
                  ),
                ],
                const SizedBox(height: 10),
                Center(
                  child: TextButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text("Edit This Entry"),
                    onPressed: () {
                         Navigator.push(
                           context, 
                           MaterialPageRoute(builder: (_) => DailyWorkScreen(
                             projectId: widget.project.id,
                             projectName: widget.project.name,
                             selectedDate: entry.date,
                           ))
                         );
                    },
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  void _showShareDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Share Project Report"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Select details to share with client:"),
                  CheckboxListTile(
                    title: const Text("Work Description"),
                    value: shareDesc,
                    onChanged: (v) => setState(() => shareDesc = v!),
                  ),
                  CheckboxListTile(
                    title: const Text("Material Used (Qty)"),
                    value: shareMaterial,
                    onChanged: (v) => setState(() => shareMaterial = v!),
                  ),
                  CheckboxListTile(
                    title: const Text("Workers (Attendance)"),
                    value: shareWorker,
                    onChanged: (v) => setState(() => shareWorker = v!),
                  ),
                  CheckboxListTile(
                     secondary: const Icon(Icons.privacy_tip, color: Colors.orange),
                    title: const Text("Show Costs/Financials"),
                    value: shareFinancials,
                    onChanged: (v) => setState(() => shareFinancials = v!),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    await _generateAndShareReport();
                  },
                  icon: const Icon(Icons.share),
                  label: const Text("Share"),
                )
              ],
            );
          }
        );
      }
    );
  }

  Future<void> _generateAndShareReport() async {
    final sb = StringBuffer();
    sb.writeln("🚧 Project Update: ${widget.project.name}");
    sb.writeln("Date: ${DateFormat('dd MMM yyyy').format(DateTime.now())}");
    sb.writeln("--------------------------------");

    // We need to fetch entries if not already available, but here we are inside the widget tree so it's tricky.
    // For simplicity, we will query again or pass entries. Querying again is safer.
    final snapshot = await FirebaseFirestore.instance
        .collection('work_entries')
        .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
        .where('projectId', isEqualTo: widget.project.id)
        .orderBy('date', descending: true)
        .limit(7) // Share last 7 days summary? Or all? Let's do last 5 entries for brevity.
        .get();

    final entries = snapshot.docs.map((d) => WorkEntry.fromSnapshot(d)).toList();

    if (entries.isEmpty) {
      sb.writeln("No work entries recorded yet.");
    } else {
      for (var entry in entries) {
        sb.writeln("\n📅 ${DateFormat('dd MMM').format(entry.date)}");
        
        if (shareDesc && entry.description.isNotEmpty) {
          sb.writeln("Note: ${entry.description}");
        }

        if (shareWorker && entry.workers.isNotEmpty) {
           sb.writeln("Workers: ${entry.workers.length} present");
           // Optionally list names if detailed
           // for(var w in entry.workers) sb.writeln(" - ${w.name}");
        }

        if (shareMaterial && entry.materials.isNotEmpty) {
          sb.writeln("Materials:");
          for(var m in entry.materials) {
            sb.writeln(" - ${m.name}: ${m.quantity}");
          }
        }

        if (shareFinancials) {
          sb.writeln("Day Cost: ₹${entry.totalCost.toStringAsFixed(0)}");
        }
        sb.writeln("----------------");
      }
    }

    if (shareFinancials) {
      sb.writeln("\nTotal Received: ₹${widget.project.totalPaidByClient}");
      // sb.writeln("Total Pending: ...");
    }

    await Share.share(sb.toString());
  }

  Widget _summaryRow(String label, String value, {bool isBold = false, Color? color, VoidCallback? onEdit}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16)),
          Row(
            children: [
              Text(value, style: TextStyle(
                fontSize: 16, 
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: color
              )),
              if (onEdit != null)
                 Padding(
                   padding: const EdgeInsets.only(left: 8.0),
                   child: InkWell(onTap: onEdit, child: const Icon(Icons.edit, size: 16, color: Colors.grey)),
                 ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDayItem(DateTime date) {
    return Card(
      color: Colors.grey[50],
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      elevation: 0,
       shape: RoundedRectangleBorder(
        side: BorderSide(color: Colors.grey.shade300, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: () {
           Navigator.push(
             context, 
             MaterialPageRoute(builder: (_) => DailyWorkScreen(
               projectId: widget.project.id,
               projectName: widget.project.name,
               selectedDate: date,
             ))
           );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _buildDateLeading(date, color: Colors.grey),
              const SizedBox(width: 16),
              const Expanded(
                child: Text("No Entry (Tap to Add)", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w500)),
              ),
              const Icon(Icons.add_circle_outline, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateLeading(DateTime date, {Color color = Colors.blue}) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              DateFormat('dd').format(date), 
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)
            ),
            Text(
              DateFormat('MMM').format(date).toUpperCase(), 
              style: TextStyle(fontSize: 10, color: color)
            ),
          ],
        ),
      ),
    );
  }

  void _editContractAmount(BuildContext context) {
    final controller = TextEditingController(text: widget.project.contractAmount.toStringAsFixed(0));
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Edit Contract Value"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: AppTheme.inputDecoration("New Amount"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              final newAmount = double.tryParse(controller.text);
              if (newAmount != null) {
                await FirebaseFirestore.instance.collection('projects').doc(widget.project.id).update({
                  'contractAmount': newAmount,
                });
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  void _showReceiveMoneyDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Record Client Payment"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: AppTheme.inputDecoration("Amount Received", prefixText: "₹"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              final amount = double.tryParse(controller.text) ?? 0;
              if (amount > 0) {
                 final newReceived = widget.project.totalPaidByClient + amount;
                 await FirebaseFirestore.instance.collection('projects').doc(widget.project.id).update({
                   'totalPaidByClient': newReceived,
                   'receivedAmount': newReceived,
                 });
                 if(mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Payment of ₹$amount recorded!")));
                    Navigator.pop(context);
                 }
              }
            },
            child: const Text("Confirm"),
          )
        ],
      ),
    );
  }
}

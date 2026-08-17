import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services/firestore_service.dart';

class VatScreen extends StatefulWidget {
  const VatScreen({super.key});

  @override
  State<VatScreen> createState() => _VatScreenState();
}

class _VatScreenState extends State<VatScreen> with SingleTickerProviderStateMixin {
  final FirestoreService _fs = FirestoreService();
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  // --- LÓGICA PARA AGREGAR PAGO ADELANTADO ---
  void _manageVatPrepayment({DocumentSnapshot? existingPayment}) {
    final amountCtrl = TextEditingController(
        text: existingPayment != null ? existingPayment['monto'].toString() : "");
    final notesCtrl = TextEditingController(
        text: existingPayment != null ? existingPayment['notas'] : "");
    DateTime selectedDate = existingPayment != null 
        ? (existingPayment['fecha'] as Timestamp).toDate() 
        : DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existingPayment == null ? "Nuevo Pago Adelantado" : "Editar Pago"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Monto Pagado (£)", prefixText: "£ "),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: "Notas (Ej: Enero 2026)"),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month),
                title: Text("Fecha: ${DateFormat('dd/MM/yyyy').format(selectedDate)}"),
                onTap: () async {
                  final p = await showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime(2025), lastDate: DateTime(2030));
                  if (p != null) setDialogState(() => selectedDate = p);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
            ElevatedButton(
              onPressed: () async {
                final data = {
                  'monto': double.tryParse(amountCtrl.text.replaceAll(',', '.')) ?? 0.0,
                  'notas': notesCtrl.text.trim(),
                  'fecha': Timestamp.fromDate(selectedDate),
                };
                if (existingPayment == null) {
                  await FirebaseFirestore.instance.collection('vat_pagos').add(data);
                } else {
                  await existingPayment.reference.update(data);
                }
                if (mounted) Navigator.pop(context);
              },
              child: const Text("GUARDAR"),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestión de VAT"),
        backgroundColor: Colors.blueGrey[900],
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white, // Texto seleccionado en blanco
          unselectedLabelColor: Colors.white70, // Texto no seleccionado
          indicatorColor: Colors.white, // Línea indicadora en blanca
          tabs: const [
            Tab(
              icon: Icon(Icons.receipt_long, color: Colors.white), // Icono forzado a blanco
              text: "VAT de Trabajos"
            ),
            Tab(
              icon: Icon(Icons.payments, color: Colors.white), // Icono forzado a blanco
              text: "Pagos Adelantados"
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildVatJobsTab(),
          _buildVatPaymentsTab(),
        ],
      ),
    );
  }

  // --- PESTAÑA 1: VAT CALCULADO DE LOS TRABAJOS ---
  Widget _buildVatJobsTab() {
    return StreamBuilder<List<Job>>(
      stream: _fs.getRecentJobs(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final jobs = snapshot.data!.where((j) => j.status == 'finalizado').toList();
        double totalVatAcumulado = 0;

        for (var j in jobs) {
          totalVatAcumulado += (j.totalAmount - (j.totalAmount / 1.20));
        }

        return Column(
          children: [
            _buildTotalCard("VAT TOTAL POR PAGAR", totalVatAcumulado, Colors.red[700]!),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: jobs.length,
                itemBuilder: (context, index) {
                  final job = jobs[index];
                  double vatIndividual = job.totalAmount - (job.totalAmount / 1.20);
                  return Card(
                    child: ListTile(
                      title: Text(job.clientName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(DateFormat('dd/MM/yyyy').format(job.date)),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text("VAT: £${vatIndividual.toStringAsFixed(2)}", 
                               style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          Text("Total: £${job.totalAmount.toStringAsFixed(2)}", 
                               style: const TextStyle(fontSize: 10)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // --- PESTAÑA 2: PAGOS ADELANTADOS AL GOBIERNO ---
  Widget _buildVatPaymentsTab() {
    return Column(
      children: [
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('vat_pagos').orderBy('fecha', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const LinearProgressIndicator();
            
            double totalPagado = 0;
            for (var doc in snapshot.data!.docs) {
              totalPagado += (doc['monto'] ?? 0.0);
            }

            return Column(
              children: [
                _buildTotalCard("TOTAL VAT ADELANTADO", totalPagado, Colors.green[700]!),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _manageVatPrepayment(),
                      icon: const Icon(Icons.add),
                      label: const Text("REGISTRAR PAGO MENSUAL"),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green[800], foregroundColor: Colors.white),
                    ),
                  ),
                ),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.check)),
                      title: Text("£${doc['monto'].toStringAsFixed(2)}"),
                      subtitle: Text("${doc['notas']} - ${DateFormat('dd/MM/yyyy').format((doc['fecha'] as Timestamp).toDate())}"),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: () => _manageVatPrepayment(existingPayment: doc),
                      ),
                      onLongPress: () => doc.reference.delete(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildTotalCard(String title, double amount, Color color) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(15), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)]),
      child: Column(
        children: [
          Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text("£ ${amount.toStringAsFixed(2)}", style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
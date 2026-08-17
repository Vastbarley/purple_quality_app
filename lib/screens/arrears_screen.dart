import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart'; 
import '../models.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';

class ArrearsScreen extends StatefulWidget {
  const ArrearsScreen({super.key});

  @override
  State<ArrearsScreen> createState() => _ArrearsScreenState();
}

class _ArrearsScreenState extends State<ArrearsScreen> {
  final FirestoreService _fs = FirestoreService();
  final StorageService _storage = StorageService();
  bool _isUploading = false;

  // --- GESTIÓN DE DEUDAS: SOLO TRABAJA CON FACTURAS ---
  void _manageArrears({Factura? existingInvoice}) {
    final clientCtrl = TextEditingController(text: existingInvoice?.clienteId);
    final amountCtrl = TextEditingController(
        text: existingInvoice != null ? existingInvoice.montoTotal.toStringAsFixed(2) : "");
    DateTime selectedDate = existingInvoice?.fechaEmision ?? DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existingInvoice == null ? "Nueva Deuda" : "Editar Deuda"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: clientCtrl,
                  decoration: const InputDecoration(labelText: "Cliente", prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*'))],
                  decoration: const InputDecoration(labelText: "Monto Adeudado (£)", prefixIcon: Icon(Icons.payments)),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today, color: Colors.orange),
                  title: Text("Fecha: ${DateFormat('dd/MM/yyyy').format(selectedDate)}"),
                  onTap: () async {
                    final p = await showDatePicker(
                      context: context, 
                      initialDate: selectedDate, 
                      firstDate: DateTime(2020), 
                      lastDate: DateTime(2030)
                    );
                    if (p != null) setDialogState(() => selectedDate = p);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange[800]),
              onPressed: () async {
                if (clientCtrl.text.isEmpty || amountCtrl.text.isEmpty) return;

                double finalAmount = double.tryParse(amountCtrl.text.replaceAll(',', '.')) ?? 0.0;

                final data = {
                  'cliente_id': clientCtrl.text.trim(),
                  'monto_total': finalAmount,
                  'fecha_emision': Timestamp.fromDate(selectedDate),
                  'fecha_vencimiento': Timestamp.fromDate(selectedDate.add(const Duration(days: 7))),
                  'estado_pago': 'pendiente',
                  'factura_nro': existingInvoice?.facturaNro ?? "DEBT-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}",
                  'is_paid': false,
                };

                try {
                  if (existingInvoice == null) {
                    await _fs.addFactura(data); 
                  } else {
                    await _fs.updateFactura(existingInvoice.id, data);
                  }
                  if (mounted) Navigator.pop(context);
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                }
              },
              child: const Text("GUARDAR", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("¿Borrar registro?"),
        content: const Text("Se eliminará la deuda de finanzas."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          TextButton(
            onPressed: () async {
              await _fs.deleteFactura(id);
              if (mounted) Navigator.pop(context);
            },
            child: const Text("ELIMINAR", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _subirFacturasDeRespaldo(String facturaId) async {
    setState(() => _isUploading = true);
    final urls = await _storage.uploadMultipleMedia(jobId: facturaId, isVideo: false);
    if (urls.isNotEmpty && mounted) {
      await _fs.updateFactura(facturaId, {'fotos_respaldo': FieldValue.arrayUnion(urls)});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Evidencia guardada"), backgroundColor: Colors.green));
    }
    if (mounted) setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Arrears / Deudas"),
        backgroundColor: Colors.orange[800],
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _manageArrears(),
        backgroundColor: Colors.orange[800],
        child: const Icon(Icons.add_card, color: Colors.white),
      ),
      body: Stack(
        children: [
          StreamBuilder<List<Factura>>(
            stream: _fs.getInvoices(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              
              // Filtramos solo facturas pendientes de pago
              final deudas = snapshot.data?.where((f) => !f.isPaid).toList() ?? [];

              if (deudas.isEmpty) return const Center(child: Text("No hay deudas registradas."));

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: deudas.length,
                itemBuilder: (context, index) => _buildArrearsCard(deudas[index]),
              );
            },
          ),
          if (_isUploading) Container(color: Colors.black45, child: const Center(child: CircularProgressIndicator(color: Colors.orange))),
        ],
      ),
    );
  }

  Widget _buildArrearsCard(Factura factura) {
    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: Colors.orange[200]!)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(factura.clienteId, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _manageArrears(existingInvoice: factura)),
                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _confirmDelete(factura.id)),
                  ],
                ),
              ],
            ),
            const Divider(),
            _dateRow("FECHA REGISTRO", factura.fechaEmision),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("DEUDA:", style: TextStyle(fontWeight: FontWeight.bold)),
                  Text("£ ${factura.montoTotal.toStringAsFixed(2)}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.orange[900])),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _subirFacturasDeRespaldo(factura.id),
                icon: const Icon(Icons.file_upload),
                label: const Text("ADJUNTAR RESPALDO"),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.orange[800]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateRow(String label, DateTime date) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
        Text(DateFormat('dd/MM/yyyy').format(date), style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
import 'package:flutter/material.dart';
import '../models.dart';
import '../services/firestore_service.dart';
import '../services/pdf_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FacturasScreen extends StatefulWidget {
  const FacturasScreen({super.key});

  @override
  State<FacturasScreen> createState() => _FacturasScreenState();
}

class _FacturasScreenState extends State<FacturasScreen> {
  final FirestoreService _fs = FirestoreService();

  Future<void> _descargarPdfFactura(Factura factura) async {
    try {
      final jobQuery = await FirebaseFirestore.instance
          .collection('trabajos')
          .where('cliente_nombre', isEqualTo: factura.clienteId)
          .limit(1)
          .get();

      if (jobQuery.docs.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Proyecto no encontrado.")));
        return;
      }

      final jobAsociado = Job.fromFirestore(jobQuery.docs.first.data(), jobQuery.docs.first.id);
      await PdfService.generateInvoice(factura, factura.clienteId, jobAsociado);

    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    }
  }

  void _mostrarFormularioFactura({Factura? factura}) {
    final TextEditingController nroController = TextEditingController(text: factura?.facturaNro);
    final TextEditingController clienteController = TextEditingController(text: factura?.clienteId);
    final TextEditingController montoController = TextEditingController(text: factura?.montoTotal.toString());
    String selectedMetodo = factura?.paymentMethod ?? 'transferencia';
    bool isPaid = factura?.isPaid ?? false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(factura == null ? "Nueva Factura" : "Editar Factura"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nroController, decoration: const InputDecoration(labelText: "Nro Factura")),
                TextField(controller: clienteController, decoration: const InputDecoration(labelText: "Nombre del Cliente")),
                TextField(
                  controller: montoController, 
                  decoration: const InputDecoration(labelText: "Monto Total (£)"),
                  // Soporte para decimales
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                DropdownButtonFormField<String>(
                  initialValue: selectedMetodo,
                  items: ['transferencia', 'efectivo', 'tarjeta'].map((m) => 
                    DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                  onChanged: (val) => selectedMetodo = val!,
                  decoration: const InputDecoration(labelText: "Método de Pago"),
                ),
                CheckboxListTile(
                  title: const Text("¿Ya está pagada?"),
                  value: isPaid,
                  onChanged: (val) => setDialogState(() => isPaid = val!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[700]),
              onPressed: () async {
                // Reemplazar coma por punto para el double.tryParse
                String montoTexto = montoController.text.replaceAll(',', '.');
                
                final data = {
                  'factura_nro': nroController.text.trim(),
                  'cliente_id': clienteController.text.trim(),
                  'monto_total': double.tryParse(montoTexto) ?? 0.0,
                  'metodo_pago': selectedMetodo,
                  'is_paid': isPaid,
                  'estado_pago': isPaid ? 'pagado' : 'pendiente',
                  'fecha_emision': factura?.fechaEmision ?? FieldValue.serverTimestamp(),
                  'fecha_vencimiento': factura?.fechaVencimiento ?? DateTime.now().add(const Duration(days: 7)),
                };

                if (factura == null) {
                  await FirebaseFirestore.instance.collection('facturas').add(data);
                } else {
                  await FirebaseFirestore.instance.collection('facturas').doc(factura.id).update(data);
                }
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text("Guardar", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmarEliminar(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("¿Eliminar Factura?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("No")),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance.collection('facturas').doc(id).delete();
              if (context.mounted) Navigator.pop(context);
            }, 
            child: const Text("Eliminar", style: TextStyle(color: Colors.red))
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestión de Facturas"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.purple[700],
        onPressed: () => _mostrarFormularioFactura(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: StreamBuilder<List<Factura>>(
        stream: _fs.getInvoices(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("No hay facturas."));

          final facturas = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: facturas.length,
            itemBuilder: (context, index) => _buildInvoiceCard(facturas[index]),
          );
        },
      ),
    );
  }

  Widget _buildInvoiceCard(Factura factura) {
    final Color statusColor = factura.isPaid ? Colors.green : Colors.red;

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(factura.facturaNro, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue)),
                    Text(factura.clienteId, style: const TextStyle(fontSize: 14, color: Colors.grey)),
                  ],
                ),
                Row(
                  children: [
                    IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _mostrarFormularioFactura(factura: factura)),
                    IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20), onPressed: () => _confirmarEliminar(factura.id)),
                  ],
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Monto Total (inc. VAT)", style: TextStyle(fontSize: 12, color: Colors.grey)),
                    Text("£ ${factura.montoTotal.toStringAsFixed(2)}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => _descargarPdfFactura(factura),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text("PDF"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: statusColor.withValues(alpha: 0.8),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Método: ${factura.paymentMethod.toUpperCase()}", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor),
                  ),
                  child: Text(factura.isPaid ? "PAGADA" : "PENDIENTE", style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
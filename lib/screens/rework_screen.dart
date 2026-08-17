import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models.dart';
import '../services/firestore_service.dart';


class ReworkScreen extends StatefulWidget {
  const ReworkScreen({super.key});

  @override
  State<ReworkScreen> createState() => _ReworkScreenState();
}

class _ReworkScreenState extends State<ReworkScreen> {
  final FirestoreService _fs = FirestoreService();
  final double tarifaManoObra = 13.5;

  // ==========================================
  // --- GESTIÓN DE REGISTROS (CRUD) ---
  // ==========================================
  void _gestionarRetrabajo({Rework? rework}) {
    final clientCtrl = TextEditingController(text: rework?.clientName);
    final jobCtrl = TextEditingController(text: rework?.jobTitle);
    final techCtrl = TextEditingController(text: rework?.technicianName);
    final techHoursCtrl = TextEditingController(text: rework?.technicianHours.toString());
    final materialsCtrl = TextEditingController(text: rework?.materialCosts.toString());
    final reworkHoursCtrl = TextEditingController(text: rework?.reworkHours.toString());
    final budgetCtrl = TextEditingController(text: rework?.budget.toString());
    final detailsCtrl = TextEditingController(text: rework?.details);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(rework == null ? "Nuevo Registro de Calidad" : "Editar Retrabajo"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: clientCtrl, decoration: const InputDecoration(labelText: "Cliente")),
                TextField(controller: jobCtrl, decoration: const InputDecoration(labelText: "Trabajo")),
                TextField(controller: techCtrl, decoration: const InputDecoration(labelText: "Técnico Responsable")),
                const Divider(),
                TextField(controller: budgetCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Presupuesto Total (£)")),
                TextField(controller: techHoursCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Horas Estimadas")),
                TextField(controller: reworkHoursCtrl, keyboardType: TextInputType.number, 
                  decoration: const InputDecoration(labelText: "HORAS DE RETRABAJO", labelStyle: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                TextField(controller: materialsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Costos Materiales (£)")),
                TextField(controller: detailsCtrl, maxLines: 2, decoration: const InputDecoration(labelText: "Motivo del error")),
              ],
            ),
          ),
          actions: [
            if (rework != null)
              IconButton(icon: const Icon(Icons.delete_forever, color: Colors.red), onPressed: () async {
                await _fs.deleteRework(rework.id);
                if (mounted) Navigator.pop(context);
              }),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900]),
              onPressed: () async {
                if (clientCtrl.text.isEmpty || techCtrl.text.isEmpty) return;
                final data = {
                  'cliente_nombre': clientCtrl.text,
                  'trabajo_titulo': jobCtrl.text,
                  'tecnico_nombre': techCtrl.text,
                  'horas_tecnico': double.tryParse(techHoursCtrl.text) ?? 0.0,
                  'horas_retrabajo': double.tryParse(reworkHoursCtrl.text) ?? 0.0,
                  'costos_materiales': double.tryParse(materialsCtrl.text) ?? 0.0,
                  'presupuesto': double.tryParse(budgetCtrl.text) ?? 0.0,
                  'detalles': detailsCtrl.text,
                  'fecha': rework?.date ?? Timestamp.now(),
                };
                rework == null ? await _fs.addRework(data) : await _fs.updateRework(rework.id, data);
                if (mounted) Navigator.pop(context);
              },
              child: const Text("GUARDAR", style: TextStyle(color: Colors.white)),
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
        title: const Text("Control de Retrabajo y Calidad"),
        backgroundColor: Colors.red[900],
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<Rework>>(
        stream: _fs.getReworks(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final lista = snapshot.data!;

          // CÁLCULOS PARA EL DASHBOARD SUPERIOR (INFORME MENSUAL)
          Map<String, Map<String, double>> resumenTecnico = {};
          for (var r in lista) {
            String nombre = r.technicianName.toUpperCase();
            resumenTecnico.putIfAbsent(nombre, () => {'retrabajo': 0});
            resumenTecnico[nombre]!['retrabajo'] = resumenTecnico[nombre]!['retrabajo']! + (r.reworkHours * tarifaManoObra);
          }

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- SECCIÓN 1: INFORME MENSUAL (TABLA DE TÉCNICOS) ---
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.red[50],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("RENDIMIENTO Y COSTO DE CALIDAD", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 25,
                          columns: const [
                            DataColumn(label: Text("Técnico")),
                            DataColumn(label: Text("Costo Arreglos")),
                            DataColumn(label: Text("Estado")),
                          ],
                          rows: resumenTecnico.entries.map((e) {
                            bool esMalo = e.value['retrabajo']! > 100; // Ejemplo: más de £100 en errores
                            return DataRow(cells: [
                              DataCell(Text(e.key, style: const TextStyle(fontSize: 12))),
                              DataCell(Text("£${e.value['retrabajo']!.toStringAsFixed(0)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))),
                              DataCell(Text(esMalo ? "☹️" : "🙂", style: const TextStyle(fontSize: 20))),
                            ]);
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text("DETALLE DE TRABAJOS CON RETRABAJO", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),

                // --- SECCIÓN 2: LISTA DE REGISTROS ---
                ...lista.map((r) {
                  double margenReal = r.budget - r.materialCosts - (r.technicianHours * tarifaManoObra) - (r.reworkHours * tarifaManoObra);
                  bool alerta = r.reworkHours > (r.technicianHours * 0.10);

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: alerta ? Colors.red : Colors.green, width: 2),
                      borderRadius: BorderRadius.circular(10)
                    ),
                    child: InkWell(
                      onTap: () => _gestionarRetrabajo(rework: r),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.clientName, style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text(r.jobTitle, style: const TextStyle(fontSize: 13, color: Colors.grey)),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _miniDato("Horas Arreglo", "${r.reworkHours}h", Colors.red),
                                _miniDato("Margen Real", "£${margenReal.toStringAsFixed(0)}", margenReal > 0 ? Colors.green : Colors.red),
                              ],
                            ),
                            if (alerta)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text("⚠️ EL RETRABAJO SUPERA EL 10%", style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
                const SizedBox(height: 100), // Espacio para el botón flotante
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.red[900],
        onPressed: () => _gestionarRetrabajo(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _miniDato(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
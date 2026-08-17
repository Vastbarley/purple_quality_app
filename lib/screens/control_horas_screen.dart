import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models.dart';

class ControlHorasScreen extends StatefulWidget {
  final Job job;
  const ControlHorasScreen({super.key, required this.job});

  @override
  State<ControlHorasScreen> createState() => _ControlHorasScreenState();
}

class _ControlHorasScreenState extends State<ControlHorasScreen> {
  final double costeHora = 13.50; // Tarifa fija solicitada

  // --- FUNCIÓN PARA CARGAR (NUEVO) ---
  void _cargarHoras() {
    _mostrarDialogoRegistro();
  }

  // --- FUNCIÓN PARA ELIMINAR CON CONFIRMACIÓN ---
  void _eliminarRegistro(dynamic registro) async {
    bool? confirmar = await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("¿Eliminar registro?"),
        content: const Text("Esta acción no se puede deshacer."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("CANCELAR")),
          TextButton(
            onPressed: () => Navigator.pop(c, true), 
            child: const Text("ELIMINAR", style: TextStyle(color: Colors.red))
          ),
        ],
      )
    );

    if (confirmar == true) {
      await FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).update({
        'registro_horas': FieldValue.arrayRemove([registro])
      });
    }
  }

  // --- FUNCIÓN PARA EDITAR O CREAR (LÓGICA UNIFICADA) ---
  void _mostrarDialogoRegistro({Map<String, dynamic>? registroExistente}) {
    final bool esEdicion = registroExistente != null;
    final techCtrl = TextEditingController(text: esEdicion ? registroExistente['tecnico'] : "");
    final horasCtrl = TextEditingController(text: esEdicion ? registroExistente['horas'].toString() : "");
    final obsCtrl = TextEditingController(text: esEdicion ? registroExistente['observacion'] : "");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(esEdicion ? "Editar Registro" : "Cargar Horas del Día"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: techCtrl, decoration: const InputDecoration(labelText: "Nombre del Técnico")),
              TextField(
                controller: horasCtrl, 
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: "Horas trabajadas", suffixText: "h"),
              ),
              TextField(controller: obsCtrl, decoration: const InputDecoration(labelText: "Observación")),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C), foregroundColor: Colors.white),
            onPressed: () async {
              double horasIngresadas = double.tryParse(horasCtrl.text.replaceAll(',', '.')) ?? 0.0;
              if (horasIngresadas > 0 && techCtrl.text.isNotEmpty) {
                
                DocumentReference docRef = FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id);

                if (esEdicion) {
                  // LÓGICA DE EDICIÓN: Bajamos la lista, editamos el índice y subimos
                  DocumentSnapshot doc = await docRef.get();
                  List<dynamic> lista = List.from(doc['registro_horas'] ?? []);
                  
                  int index = lista.indexWhere((item) => item['timestamp'] == registroExistente['timestamp']);
                  
                  if (index != -1) {
                    lista[index] = {
                      'fecha': registroExistente['fecha'], // Mantenemos fecha original
                      'tecnico': techCtrl.text,
                      'horas': horasIngresadas,
                      'coste': horasIngresadas * costeHora,
                      'observacion': obsCtrl.text,
                      'timestamp': registroExistente['timestamp'],
                    };
                    await docRef.update({'registro_horas': lista});
                  }
                } else {
                  // LÓGICA DE CARGA NUEVA
                  final nuevoRegistro = {
                    'fecha': DateFormat('dd/MM/yyyy').format(DateTime.now()),
                    'tecnico': techCtrl.text,
                    'horas': horasIngresadas,
                    'coste': horasIngresadas * costeHora,
                    'observacion': obsCtrl.text,
                    'timestamp': Timestamp.now(),
                  };
                  await docRef.update({
                    'registro_horas': FieldValue.arrayUnion([nuevoRegistro])
                  });
                }

                if (mounted) Navigator.pop(context);
              }
            },
            child: Text(esEdicion ? "ACTUALIZAR" : "GUARDAR")
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Control de Horas"),
        backgroundColor: const Color(0xFF4A148C),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final data = snapshot.data?.data() as Map<String, dynamic>?;
          if (data == null) return const SizedBox.shrink();

          List<dynamic> registroHoras = data['registro_horas'] ?? [];
          
          double horasCargadas = 0.0;
          for (var reg in registroHoras) {
            horasCargadas += (reg['horas'] ?? 0.0).toDouble();
          }

          double horasPresupuestadas = widget.job.horasEstimadas;
          double presupuestoLaboral = horasPresupuestadas * costeHora;
          double costeActual = horasCargadas * costeHora;
          
          double porcentaje = horasPresupuestadas > 0 ? (horasCargadas / horasPresupuestadas) * 100 : 0.0;
          double horasRestantes = horasPresupuestadas - horasCargadas;
          double balanceEconomico = presupuestoLaboral - costeActual;

          Color alertColor = Colors.green;
          String alertText = "BIEN";
          if (porcentaje > 100) { alertColor = Colors.red[900]!; alertText = "EXCEDIDO"; }
          else if (porcentaje == 100) { alertColor = Colors.red; alertText = "AGOTADO"; }
          else if (porcentaje >= 90) { alertColor = Colors.orange; alertText = "CRÍTICO"; }
          else if (porcentaje >= 80) { alertColor = Colors.yellow[800]!; alertText = "ATENCIÓN"; }

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: alertColor.withAlpha(25),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("ESTADO:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Chip(
                          backgroundColor: alertColor,
                          label: Text("$alertText (${porcentaje.toStringAsFixed(1)}%)", 
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    const Divider(),
                    _buildSummaryRow("Horas presupuestadas:", "${horasPresupuestadas.toStringAsFixed(1)} h"),
                    _buildSummaryRow("Horas cargadas:", "${horasCargadas.toStringAsFixed(1)} h", isBold: true),
                    const Divider(),
                    _buildSummaryRow("Presupuesto laboral:", "£${presupuestoLaboral.toStringAsFixed(2)}"),
                    _buildSummaryRow("Coste actual (a £$costeHora/h):", "£${costeActual.toStringAsFixed(2)}", isBold: true),
                    const Divider(),
                    if (horasRestantes >= 0)
                      _buildSummaryRow("Restante:", "${horasRestantes.toStringAsFixed(1)} h  /  £${balanceEconomico.toStringAsFixed(2)}", color: Colors.green)
                    else
                      _buildSummaryRow("Pérdida por exceso:", "${(horasRestantes * -1).toStringAsFixed(1)} h  /  £${(balanceEconomico * -1).toStringAsFixed(2)}", color: Colors.red[900]),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(12.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                    onPressed: _cargarHoras,
                    icon: const Icon(Icons.add_alarm),
                    label: const Text("CARGAR HORAS DIARIAS"),
                  ),
                ),
              ),

              Expanded(
                child: registroHoras.isEmpty
                    ? const Center(child: Text("No hay horas registradas aún.", style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        itemCount: registroHoras.length,
                        itemBuilder: (context, index) {
                          final item = registroHoras[registroHoras.length - 1 - index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              leading: const CircleAvatar(backgroundColor: Colors.blueGrey, child: Icon(Icons.person, color: Colors.white)),
                              title: Text(item['tecnico'] ?? 'Desconocido', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("${item['fecha']} - ${item['observacion']}"),
                                  Text("Coste: £${(item['coste'] ?? 0.0).toStringAsFixed(2)}", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text("${item['horas']} h", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                    onPressed: () => _mostrarDialogoRegistro(registroExistente: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                    onPressed: () => _eliminarRegistro(item),
                                  )
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        }
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[800])),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: isBold || color != null ? FontWeight.bold : FontWeight.normal, color: color ?? Colors.black)),
        ],
      ),
    );
  }
}
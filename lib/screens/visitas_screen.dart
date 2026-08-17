import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/firestore_service.dart';

class VisitasScreen extends StatefulWidget {
  const VisitasScreen({super.key});

  @override
  State<VisitasScreen> createState() => _VisitasScreenState();
}

class _VisitasScreenState extends State<VisitasScreen> {
  final FirestoreService _fs = FirestoreService();
  String _busqueda = "";
  String _filtroEstado = "TODOS"; // Opciones: TODOS, PENDIENTES, COMPLETADOS

  // Mapa de Estructura de Zonas (Chorley + Noroeste)
  final Map<String, List<String>> _mapaZonas = {
    'CHORLEY': ['PR6', 'PR7', 'PR5'],
    'LEYLAND': ['PR25', 'PR26', 'PR4'],
    'PRESTON': ['PR1', 'PR2', 'PR3'],
    'COSTA/BLACKPOOL': ['FY1', 'FY2', 'FY3', 'FY4', 'FY5', 'FY6', 'FY7', 'FY8'],
    'WIGAN': ['WN1', 'WN2', 'WN3', 'WN4', 'WN5', 'WN6', 'WN7', 'WN8'],
    'BOLTON': ['BL1', 'BL2', 'BL3', 'BL4', 'BL5', 'BL6', 'BL7', 'BL9'],
    'BLACKBURN': ['BB1', 'BB2', 'BB3', 'BB4', 'BB5', 'BB6'],
    'MANCHESTER': ['M1', 'M2', 'M3', 'M4', 'M5', 'M8', 'M9', 'M11', 'M12', 'M13', 'M14', 'M15', 'M16', 'M17', 'M18', 'M19', 'M20', 'M21', 'M22', 'M23', 'M24', 'M25', 'M26', 'M27', 'M28', 'M29', 'M30', 'M31', 'M32', 'M33', 'M34', 'M35', 'M38', 'M40', 'M41', 'M43', 'M44', 'M45', 'M46', 'M50', 'M60', 'M90', 'M99'],
    'LIVERPOOL': ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8', 'L9', 'L10', 'L11', 'L12', 'L13', 'L14', 'L15', 'L16', 'L17', 'L18', 'L19', 'L20', 'L21', 'L22', 'L23', 'L24', 'L25', 'L26', 'L27', 'L28', 'L29', 'L30', 'L31', 'L32', 'L33', 'L34', 'L35', 'L36', 'L37', 'L38', 'L67', 'L68', 'L69', 'L70', 'L71', 'L72', 'L73', 'L74', 'L75'],
    'SOUTHPORT': ['PR8', 'PR9'],
  };

  bool _coincideConFiltro(Map<String, dynamic> visita) {
    // 1. Filtro de búsqueda por texto (CP o Zona)
    String cp = (visita['cp'] ?? "").toString().toUpperCase();
    String busqueda = _busqueda.toUpperCase();
    bool coincideBusqueda = busqueda.isEmpty || cp.contains(busqueda);

    if (!coincideBusqueda) {
      for (var zona in _mapaZonas.entries) {
        if (zona.key.contains(busqueda)) {
          if (zona.value.any((prefijo) => cp.startsWith(prefijo))) {
            coincideBusqueda = true;
            break;
          }
        }
      }
    }

    // 2. Filtro de estado (Pendiente / Completado)
    bool esCompletada = visita['completada'] ?? false;
    bool coincideEstado = true;
    if (_filtroEstado == "PENDIENTES") coincideEstado = !esCompletada;
    if (_filtroEstado == "COMPLETADOS") coincideEstado = esCompletada;

    return coincideBusqueda && coincideEstado;
  }

  void _mostrarDialogoFormulario({Map<String, dynamic>? visitaExistente}) {
    final nameCtrl = TextEditingController(text: visitaExistente?['cliente']);
    final cpCtrl = TextEditingController(text: visitaExistente?['cp']);
    final locCtrl = TextEditingController(text: visitaExistente?['ubicacion']);
    final jobCtrl = TextEditingController(text: visitaExistente?['tipo_trabajo']);
    
    DateTime? fecha = visitaExistente?['fecha_visita'] != null 
        ? (visitaExistente!['fecha_visita']).toDate() : null;
    TimeOfDay? hora = visitaExistente?['hora_visita'] != null 
        ? TimeOfDay(
            hour: int.parse(visitaExistente!['hora_visita'].split(":")[0]),
            minute: int.parse(visitaExistente['hora_visita'].split(":")[1]))
        : null;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Text(visitaExistente == null ? "Nueva Visita" : "Editar Visita"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildField(nameCtrl, "Cliente", Icons.person),
                _buildField(cpCtrl, "Código Postal", Icons.map),
                _buildField(locCtrl, "Dirección", Icons.location_city),
                _buildField(jobCtrl, "Trabajo", Icons.work_outline),
                ListTile(
                  leading: const Icon(Icons.calendar_today, color: Color(0xFF4A148C)),
                  title: Text(fecha == null ? "Elegir Fecha" : DateFormat('dd/MM/yyyy').format(fecha!)),
                  onTap: () async {
                    final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                    if (p != null) setDialogState(() => fecha = p);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.access_time, color: Color(0xFF4A148C)),
                  title: Text(hora == null ? "Elegir Hora" : hora!.format(context)),
                  onTap: () async {
                    final p = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                    if (p != null) setDialogState(() => hora = p);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
            ElevatedButton(
              onPressed: () async {
                final data = {
                  'cliente': nameCtrl.text.trim(),
                  'cp': cpCtrl.text.trim().toUpperCase(),
                  'ubicacion': locCtrl.text.trim(),
                  'tipo_trabajo': jobCtrl.text.trim(),
                  'fecha_visita': fecha,
                  'hora_visita': hora != null ? "${hora!.hour}:${hora!.minute.toString().padLeft(2, '0')}" : null,
                  'completada': visitaExistente?['completada'] ?? false,
                };
                visitaExistente == null ? await _fs.addVisita(data) : await _fs.updateVisita(visitaExistente['id'], data);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text("Guardar"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: ctrl, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Visitas y Presupuestos"), backgroundColor: const Color(0xFF4A148C), foregroundColor: Colors.white),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _mostrarDialogoFormulario(),
        backgroundColor: const Color(0xFF6A1B9A),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(
        children: [
          // BARRA DE BÚSQUEDA Y FILTROS
          Container(
            color: const Color(0xFF4A148C),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _busqueda = val),
                  decoration: InputDecoration(
                    hintText: "Buscar por CP o Zona...",
                    fillColor: Colors.white, filled: true,
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                // FILTRO DE ESTADO (Chips)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ["TODOS", "PENDIENTES", "COMPLETADOS"].map((estado) {
                      bool isSelected = _filtroEstado == estado;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(estado, style: TextStyle(color: isSelected ? Colors.white : Colors.black)),
                          selected: isSelected,
                          selectedColor: const Color(0xFF6A1B9A),
                          onSelected: (val) => setState(() => _filtroEstado = estado),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _fs.getVisitas(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final visitas = snapshot.data!.where((v) => _coincideConFiltro(v)).toList();

                if (visitas.isEmpty) return const Center(child: Text("No se encontraron visitas."));

                return ListView.builder(
                  itemCount: visitas.length,
                  padding: const EdgeInsets.all(12),
                  itemBuilder: (context, index) {
                    final v = visitas[index];
                    bool esCompletada = v['completada'] ?? false;

                    return Card(
                      color: esCompletada ? Colors.green[50] : Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        onTap: () => _mostrarDialogoFormulario(visitaExistente: v),
                        leading: Checkbox(
                          value: esCompletada,
                          activeColor: Colors.green,
                          onChanged: (val) async => await _fs.updateVisita(v['id'], {'completada': val}),
                        ),
                        title: Text(v['cliente'], style: TextStyle(fontWeight: FontWeight.bold, decoration: esCompletada ? TextDecoration.lineThrough : null)),
                        subtitle: Text("${v['tipo_trabajo']}\n${v['cp']} - ${v['hora_visita'] ?? 'S/H'}"),
                        trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), 
                          onPressed: () => _fs.deleteVisita(v['id'])),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
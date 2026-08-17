import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import '../services/firestore_service.dart';

class EmpleadosScreen extends StatefulWidget {
  const EmpleadosScreen({super.key});

  @override
  State<EmpleadosScreen> createState() => _EmpleadosScreenState();
}

class _EmpleadosScreenState extends State<EmpleadosScreen> {
  final FirestoreService _fs = FirestoreService();

  // --- FUNCIÓN PARA CONTACTAR VÍA WHATSAPP ---
  Future<void> _contactarEmpleado(String? telefono) async {
    if (telefono == null || telefono.isEmpty) return;
    final String soloNumeros = telefono.replaceAll(RegExp(r'[^0-9]'), '');
    final Uri url = Uri.parse('https://wa.me/$soloNumeros');
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw Exception('No se pudo abrir WhatsApp');
      }
    } catch (e) {
      debugPrint("Error al abrir WhatsApp: $e");
    }
  }

  // --- FUNCIÓN PARA ELIMINAR EMPLEADO (REINTEGRADA) ---
  void _confirmarBorrado(String id, String nombre) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("¿Eliminar Personal?"),
        content: Text("¿Estás seguro de eliminar a $nombre? Esta acción no se puede deshacer."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text("CANCELAR")
          ),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance.collection('empleados').doc(id).delete();
              if (mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Empleado eliminado"), backgroundColor: Colors.red)
                );
              }
            },
            child: const Text("ELIMINAR", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // --- DIÁLOGO PARA AGREGAR/EDITAR (CON SELECTOR DE DÍAS) ---
  void _mostrarFormularioEmpleado({Employee? emp}) {
    final TextEditingController nombreController = TextEditingController(text: emp?.nombre);
    final TextEditingController contactoController = TextEditingController(text: emp?.contacto);
    final TextEditingController especialidadController = TextEditingController(text: emp?.especialidad);
    
    // Lista de días estándar para tildar
    final List<String> diasSemana = ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"];
    
    // Inicializamos el mapa de disponibilidad basado en Firebase (Map<String, dynamic>)
    Map<String, dynamic> disponibilidadLocal = emp != null ? Map.from(emp.availability) : {};

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text(emp == null ? "Nuevo Empleado" : "Editar Empleado"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nombreController, 
                  decoration: const InputDecoration(labelText: "Nombre completo"),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contactoController, 
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: "WhatsApp (Ej: 447123456789)"),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: especialidadController, 
                  decoration: const InputDecoration(labelText: "Especialidad"),
                ),
                const SizedBox(height: 20),
                const Text("Disponibilidad (Tildar días)", style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: diasSemana.map((dia) {
                    final isSelected = disponibilidadLocal.containsKey(dia);
                    return FilterChip(
                      label: Text(dia, style: TextStyle(color: isSelected ? Colors.white : Colors.black, fontSize: 11)),
                      selected: isSelected,
                      selectedColor: const Color(0xFF4A148C),
                      checkmarkColor: Colors.white,
                      onSelected: (bool selected) {
                        setModalState(() {
                          if (selected) {
                            disponibilidadLocal[dia] = "8"; // Valor por defecto de horas
                          } else {
                            disponibilidadLocal.remove(dia);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C)),
              onPressed: () async {
                if (nombreController.text.isEmpty) return;

                final data = {
                  'nombre': nombreController.text.trim(),
                  'contacto': contactoController.text.trim(),
                  'especialidad': especialidadController.text.trim(),
                  'disponibilidad': disponibilidadLocal, 
                  'esta_libre': emp?.estaLibre ?? true,
                };

                if (emp == null) {
                  await FirebaseFirestore.instance.collection('empleados').add(data);
                } else {
                  await FirebaseFirestore.instance.collection('empleados').doc(emp.id).update(data);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Nómina de Personal"),
        backgroundColor: const Color(0xFF4A148C),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF4A148C),
        onPressed: () => _mostrarFormularioEmpleado(),
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
      body: StreamBuilder<List<Employee>>(
        stream: _fs.getEmployees(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text("Error al cargar datos"));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          
          final empleados = snapshot.data ?? [];
          if (empleados.isEmpty) return const Center(child: Text("No hay empleados registrados."));

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: empleados.length,
            itemBuilder: (context, index) {
              final emp = empleados[index];

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  onTap: () => _mostrarFormularioEmpleado(emp: emp),
                  leading: CircleAvatar(
                    radius: 25,
                    backgroundColor: const Color(0xFF4A148C),
                    child: Text(emp.nombre[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  title: Text(emp.nombre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.circle, size: 10, color: emp.estaLibre ? Colors.green : Colors.red),
                          const SizedBox(width: 5),
                          Text(emp.estaLibre ? "Disponible" : "En trabajo", 
                            style: TextStyle(color: emp.estaLibre ? Colors.green[700] : Colors.red[700], fontWeight: FontWeight.w500, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (emp.availability.isNotEmpty)
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: emp.availability.keys.map((dia) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.purple[50],
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.purple[200]!)
                            ),
                            child: Text(dia, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF4A148C))),
                          )).toList(),
                        )
                      else
                        const Text("Sin disponibilidad cargada", style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic)),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // BOTÓN DE ELIMINAR (Para empleados temporales)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _confirmarBorrado(emp.id, emp.nombre),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chat_outlined, color: Colors.green, size: 28),
                        onPressed: () => _contactarEmpleado(emp.contacto),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
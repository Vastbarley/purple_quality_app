import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GestionPersonalScreen extends StatelessWidget {
  const GestionPersonalScreen({super.key});

  void _cambiarNombreReal(BuildContext context, String uid, String nombreActual) {
    final controller = TextEditingController(text: nombreActual);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Asignar Nombre Profesional"),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: "Ej: Alejo PQ",
            helperText: "Así aparecerá en las listas de equipo.",
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C)),
            onPressed: () async {
              await FirebaseFirestore.instance.collection('usuarios').doc(uid).update({
                'nombre': controller.text.trim(),
              });
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("GUARDAR", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestión de Cuentas"),
        backgroundColor: const Color(0xFF4A148C),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // CONSULTA TOTAL: Sin filtros .where() para que traiga a TODOS los registrados
        stream: FirebaseFirestore.instance.collection('usuarios').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No hay usuarios en la base de datos."));
          }

          final docs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: docs.length,
            padding: const EdgeInsets.all(10),
            itemBuilder: (context, index) {
              var user = docs[index];
              var data = user.data() as Map<String, dynamic>;
              String uid = user.id;
              String nombre = data['nombre'] ?? "Nuevo Usuario (Sin Nombre)";
              String rol = (data['rol'] ?? "empleado").toString().toUpperCase();
              String email = data['email'] ?? "Sin Email";

              return Card(
                elevation: 2,
                margin: const EdgeInsets.symmetric(vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: rol == 'ADMIN' ? Colors.red[700] : Colors.blue[700],
                    child: const Icon(Icons.person, color: Colors.white),
                  ),
                  title: Text(nombre, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("$email\nROL: $rol"),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_note, color: Colors.purple),
                    onPressed: () => _cambiarNombreReal(context, uid, nombre),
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
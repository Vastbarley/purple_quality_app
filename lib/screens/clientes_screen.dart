import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Para restricciones de texto
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models.dart';
import '../services/firestore_service.dart';

class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});

  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  String _searchQuery = "";
  final FirestoreService _fs = FirestoreService();

  void _manageClient(Cliente? cliente) {
    final nom = TextEditingController(text: cliente?.nombre);
    final tel = TextEditingController(text: cliente?.telefono);
    final dir = TextEditingController(text: cliente?.direccion);
    final pc = TextEditingController(text: cliente?.postcode);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(cliente == null ? "Nuevo Cliente" : "Datos del Cliente"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // RESTRICCIÓN: Solo letras para el nombre
              TextField(
                controller: nom, 
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]'))],
                decoration: const InputDecoration(labelText: "Nombre (Solo letras)")
              ),
              // RESTRICCIÓN: Solo números para el teléfono
              TextField(
                controller: tel, 
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: "Teléfono (Solo números)")
              ),
              // MIXTO: Dirección y Postcode permiten todo
              TextField(controller: dir, decoration: const InputDecoration(labelText: "Dirección")),
              TextField(
                controller: pc, 
                textCapitalization: TextCapitalization.characters, // Auto-mayúsculas
                decoration: const InputDecoration(labelText: "Postcode")
              ),
            ],
          ),
        ),
        actions: [
          if (cliente != null)
            TextButton(
              onPressed: () => _confirmDelete(cliente.id),
              child: const Text("BORRAR", style: TextStyle(color: Colors.red)),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              if (nom.text.isEmpty) return;
              final data = {
                'nombre': nom.text.trim(),
                'telefono': tel.text.trim(),
                'direccion': dir.text.trim(),
                'postcode': pc.text.trim().toUpperCase(),
              };

              if (cliente == null) {
                await _fs.addClient(data);
              } else {
                await FirebaseFirestore.instance.collection('clientes').doc(cliente.id).update(data);
              }
              
              if (mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Cliente guardado"), backgroundColor: Colors.green)
                );
              }
            },
            child: const Text("GUARDAR"),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("¿Eliminar Cliente?"),
        content: const Text("Esta acción no se puede deshacer."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance.collection('clientes').doc(id).delete();
              if (mounted) {
                Navigator.pop(context); // Cierra confirmación
                Navigator.pop(context); // Cierra edición
              }
            },
            child: const Text("ELIMINAR", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Directorio de Clientes"), backgroundColor: Colors.blue[700], foregroundColor: Colors.white),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _manageClient(null),
        backgroundColor: Colors.blue[700],
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Buscar por nombre...",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Cliente>>(
              stream: _fs.getClients(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final filteredList = snapshot.data!.where((c) => c.nombre.toLowerCase().contains(_searchQuery)).toList();
                return ListView.builder(
                  itemCount: filteredList.length,
                  itemBuilder: (context, index) {
                    final cliente = filteredList[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        onTap: () => _manageClient(cliente),
                        leading: CircleAvatar(backgroundColor: Colors.blue[100], child: Text(cliente.nombre[0].toUpperCase())),
                        title: Text(cliente.nombre, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("${cliente.direccion}, ${cliente.postcode}"),
                        trailing: IconButton(
                          icon: const Icon(Icons.phone, color: Colors.green),
                          onPressed: () => launchUrl(Uri.parse("tel:${cliente.telefono}")),
                        ),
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
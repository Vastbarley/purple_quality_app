import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import '../models.dart';
import '../services/firestore_service.dart';
import 'job_detail_screen.dart';

class TrabajosScreen extends StatefulWidget {
  const TrabajosScreen({super.key});

  @override
  State<TrabajosScreen> createState() => _TrabajosScreenState();
}

class _TrabajosScreenState extends State<TrabajosScreen> {
  String _searchQuery = "";
  String _filterStatus = "todos";
  String _filterRisk = "ninguno"; // NUEVO: Estado para los filtros de riesgo de la Fase 3
  final FirestoreService _fs = FirestoreService();
  
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? "";

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: _fs.getUserRole(_uid), 
      builder: (context, roleSnapshot) {
        final bool esJefe = roleSnapshot.data == 'admin';

        return Scaffold(
          appBar: AppBar(
            title: Text(esJefe ? "Gestión de Proyectos" : "Mis Proyectos"),
            backgroundColor: const Color(0xFF4A148C),
            foregroundColor: Colors.white,
          ),
          body: Column(
            children: [
              // 1. BARRA DE BÚSQUEDA Y FILTROS 
              Container(
                color: const Color(0xFF4A148C),
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      style: const TextStyle(color: Colors.black),
                      decoration: InputDecoration(
                        hintText: "Buscar por nombre de cliente...",
                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                        fillColor: Colors.white,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                    ),
                    const SizedBox(height: 10),
                    
                    // FILTROS DE ESTADO NORMALES
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['todos', 'pendiente', 'en progreso', 'finalizado'].map((status) {
                          bool isSelected = _filterStatus == status;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(status.toUpperCase(), 
                                style: TextStyle(color: isSelected ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontSize: 11)),
                              selected: isSelected,
                              selectedColor: const Color(0xFF6A1B9A),
                              backgroundColor: Colors.purple[50],
                              onSelected: (bool selected) {
                                setState(() => _filterStatus = status);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // FILTROS DE RIESGO (Fase 3 - Solo Jefes)
                    if (esJefe) ...[
                      const SizedBox(height: 10),
                      const Text("Filtros de Riesgo:", style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ['ninguno', 'en riesgo', 'margen bajo', 'horas altas'].map((risk) {
                            bool isSelected = _filterRisk == risk;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: Text(risk.toUpperCase(), 
                                  style: TextStyle(color: isSelected ? Colors.white : Colors.red[900], fontWeight: FontWeight.bold, fontSize: 10)),
                                selected: isSelected,
                                selectedColor: Colors.red[700],
                                backgroundColor: Colors.red[100],
                                onSelected: (bool selected) {
                                  setState(() => _filterRisk = selected ? risk : 'ninguno');
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ]
                  ],
                ),
              ),

              // 2. LISTADO DE TRABAJOS CON FILTRADO POR ROL Y RIESGO
              Expanded(
                child: StreamBuilder<List<Job>>(
                  stream: esJefe 
                      ? _fs.getRecentJobs() 
                      : _fs.getJobsByEmployee(_uid), 
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return Center(
                        child: Text(
                          esJefe ? "No hay trabajos registrados." : "No tienes proyectos asignados.",
                          style: const TextStyle(color: Colors.grey)
                        )
                      );
                    }

                    // Filtrado local (Búsqueda + Estado + Riesgo)
                    final filteredList = snapshot.data!.where((job) {
                      final matchesSearch = job.clientName.toLowerCase().contains(_searchQuery);
                      final matchesStatus = _filterStatus == "todos" || job.status == _filterStatus;
                      
                      // Lógica de Fase 3: Filtrar por alertas de riesgo
                      bool matchesRisk = true;
                      if (esJefe && _filterRisk != "ninguno") {
                        if (_filterRisk == "en riesgo") matchesRisk = job.isEnRiesgo;
                        if (_filterRisk == "margen bajo") matchesRisk = job.tieneMargenBajo;
                        if (_filterRisk == "horas altas") matchesRisk = job.excedeHoras;
                      }

                      return matchesSearch && matchesStatus && matchesRisk;
                    }).toList();

                    // Orden automático (Fase 3.3): Los de menor margen van primero si son jefes
                    if (esJefe) {
                      filteredList.sort((a, b) {
                        // Prioridad 1: Proyectos en riesgo arriba de todo
                        if (a.isEnRiesgo && !b.isEnRiesgo) return -1;
                        if (!a.isEnRiesgo && b.isEnRiesgo) return 1;
                        // Prioridad 2: Ordenar por menor margen
                        return a.margenActualPorcentaje.compareTo(b.margenActualPorcentaje);
                      });
                    }

                    if (filteredList.isEmpty) {
                      return const Center(child: Text("No se encontraron coincidencias."));
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: filteredList.length,
                      itemBuilder: (context, index) {
                        final job = filteredList[index];
                        return _buildJobCard(job, esJefe);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      }
    );
  }

  // Se añade el parámetro 'esJefe' para mostrar métricas financieras solo si corresponde
  Widget _buildJobCard(Job job, bool esJefe) {
    Color statusColor = _getStatusColor(job.status);
    
    // Borde rojo si está en riesgo (Fase 2.5)
    BoxBorder? cardBorder;
    if (esJefe && job.isEnRiesgo) {
      cardBorder = Border.all(color: Colors.red, width: 2);
    }

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: cardBorder != null ? const BorderSide(color: Colors.red, width: 2) : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        onTap: () => Navigator.push(
          context, 
          MaterialPageRoute(builder: (context) => JobDetailScreen(job: job))
        ),
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.1),
          child: Icon(Icons.engineering, color: statusColor),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                job.clientName, 
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Icono de alerta roja gigante (Fase 2.5)
            if (esJefe && job.isEnRiesgo) 
              const Icon(Icons.warning_amber_rounded, color: Colors.red),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text("${job.address}, ${job.postcode}", maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            
            // FASE 3.1: Mostrar datos clave rápidos en la tarjeta
            if (esJefe) ...[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Presupuesto: £${job.totalAmount.toStringAsFixed(0)}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        Text("Margen: ${job.margenActualPorcentaje.toStringAsFixed(1)}%", 
                             style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: job.tieneMargenBajo ? Colors.red : Colors.green)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text("Horas consumidas: ${job.horasUsadas} / ${job.horasEstimadas} h", 
                         style: TextStyle(fontSize: 11, color: job.excedeHoras ? Colors.red : Colors.black87)),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ] else ...[
              Row(
                children: [
                  const Icon(Icons.calendar_month, size: 14, color: Colors.blueGrey),
                  const SizedBox(width: 4),
                  Text(
                    "Inicio: ${job.startDate != null ? DateFormat('dd/MM/yyyy').format(job.startDate!) : 'Pendiente'}",
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                  ),
                ],
              ),
            ],
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                job.status.toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 5),
            const Icon(Icons.arrow_forward_ios, size: 12, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    String s = status.toLowerCase();
    if (s.contains('progreso')) return Colors.orange[700]!;
    if (s.contains('finalizado') || s.contains('terminado')) return Colors.green[700]!;
    return Colors.red[700]!;
  }
}
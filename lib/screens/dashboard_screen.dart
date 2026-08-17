import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models.dart'; 
import '../services/firestore_service.dart';
import '../widgets/responsive_layout.dart'; 
import 'clientes_screen.dart';
import 'empleados_screen.dart';
import 'trabajos_screen.dart';
import 'facturas_screen.dart';
import 'add_job_screen.dart'; 
import 'job_detail_screen.dart';
import 'visitas_screen.dart';
import 'arrears_screen.dart';
import 'gestion_personal_screen.dart';
import 'agenda_screen.dart';
import 'vat_screen.dart';
import 'rework_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  final FirestoreService _fs = FirestoreService();
  DateTime _focusedDay = DateTime.now();
  Map<DateTime, List<dynamic>> _events = {};

  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? "";

  void _confirmDeleteJob(BuildContext context, String jobId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("¿Eliminar Proyecto?"),
        content: const Text("Esta acción eliminará el registro de forma permanente."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await _fs.deleteJob(jobId); 
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Proyecto eliminado"), backgroundColor: Colors.red)
                );
              }
            }, 
            child: const Text("ELIMINAR", style: TextStyle(color: Colors.white))
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: _fs.getUserRole(_uid),
      builder: (context, roleSnapshot) {
        final String rol = roleSnapshot.data ?? 'empleado';
        final bool esJefe = rol == 'admin';

        return Scaffold(
          backgroundColor: Colors.grey[100],
          floatingActionButton: esJefe ? FloatingActionButton(
            backgroundColor: Colors.purple[700],
            child: const Icon(Icons.add, color: Colors.white),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AddJobScreen())),
          ) : null,
          appBar: AppBar(
            backgroundColor: Colors.purple[700],
            elevation: 2,
            leading: const Icon(Icons.account_circle, color: Colors.white, size: 30),
            title: Text(esJefe ? "PQ Admin" : "PQ Staff", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.white),
                tooltip: "Cerrar Sesión",
                onPressed: () => FirebaseAuth.instance.signOut(),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ResponsiveLayout(
            mobileBody: _buildMainContent(context, esJefe, crossAxisCount: 2, isMobile: true),
            desktopBody: Row(
              children: [
                Container(
                  width: 260,
                  color: Colors.white,
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      Image.asset('assets/logo_purple.png', width: 140, errorBuilder: (c, e, s) => const Icon(Icons.business, size: 50)),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _buildSidebarItem(0, Icons.dashboard_customize, "Inicio"),
                              _buildSidebarItem(1, Icons.map, "Visitas/CP"),
                              _buildSidebarItem(8, Icons.event_note, "Agenda"),
                              if (esJefe) ...[
                                _buildSidebarItem(2, Icons.badge, "Clientes"),
                                _buildSidebarItem(3, Icons.engineering, "Disponibilidad"),
                                _buildSidebarItem(7, Icons.manage_accounts, "Cuentas de Usuario"),
                                _buildSidebarItem(4, Icons.architecture, "Proyectos"),
                                _buildSidebarItem(5, Icons.request_quote, "Finanzas"),
                                _buildSidebarItem(9, Icons.receipt_long, "Gestión VAT"),
                                _buildSidebarItem(10, Icons.build_circle, "Retrabajos"), 
                                _buildSidebarItem(6, Icons.money_off, "Arrears", color: Colors.orange[800]), 
                              ],
                              const Divider(),
                              const Text("Agenda", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.purple)),
                              _buildCalendar(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const VerticalDivider(thickness: 1, width: 1),
                Expanded(child: _buildMainContent(context, esJefe, crossAxisCount: 3, isMobile: false)),
              ],
            ),
          ),
        );
      }
    );
  }

  Widget _buildCalendar() {
    return StreamBuilder<Map<DateTime, List<dynamic>>>(
      stream: _fs.getCalendarEvents(),
      builder: (context, snapshot) {
        if (snapshot.hasData) _events = snapshot.data!;
        return TableCalendar(
          firstDay: DateTime.utc(2020, 1, 1),
          lastDay: DateTime.utc(2030, 12, 31),
          focusedDay: _focusedDay,
          calendarFormat: CalendarFormat.month,
          rowHeight: 38,
          eventLoader: (day) => _events[DateTime(day.year, day.month, day.day)] ?? [],
          headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true, titleTextStyle: TextStyle(fontSize: 12)),
          calendarStyle: CalendarStyle(
            todayDecoration: BoxDecoration(color: Colors.purple.withOpacity(0.3), shape: BoxShape.circle),
            markerDecoration: const BoxDecoration(color: Colors.purple, shape: BoxShape.circle),
          ),
          onPageChanged: (focusedDay) => setState(() => _focusedDay = focusedDay),
        );
      }
    );
  }

  Widget _buildMainContent(BuildContext context, bool esJefe, {required int crossAxisCount, required bool isMobile}) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
            childAspectRatio: isMobile ? 1.6 : 2.2,
            children: [
              _buildMenuButton(context, "Visitas/CP", Icons.map, Colors.purple[400]!, const VisitasScreen()),
              _buildMenuButton(context, esJefe ? "Proyectos" : "Mis Proyectos", Icons.construction, Colors.blue, const TrabajosScreen()),
              _buildMenuButton(context, "Agenda", Icons.event_note, Colors.indigo, AgendaScreen(esAdmin: esJefe)),

              if (esJefe) ...[
                _buildMenuButton(context, "Clientes", Icons.people_alt, Colors.green, const ClientesScreen()),
                _buildMenuButton(context, "Personal", Icons.engineering, Colors.orange, const EmpleadosScreen()), 
                _buildMenuButton(context, "Finanzas", Icons.payments, Colors.red, const FacturasScreen()),
                _buildMenuButton(context, "Gestión VAT", Icons.receipt_long, Colors.blueGrey[800]!, const VatScreen()),
                _buildMenuButton(context, "Retrabajo", Icons.build_circle, Colors.red[900]!, const ReworkScreen()), 
                _buildMenuButton(context, "Arrears", Icons.money_off, Colors.orange[800]!, const ArrearsScreen()),
              ],
            ],
          ),
          const SizedBox(height: 35),
          Text(esJefe ? "Proyectos Recientes" : "Mis Tareas Asignadas", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 15),
          
          StreamBuilder<List<Job>>(
            stream: esJefe ? _fs.getRecentJobs() : _fs.getJobsByEmployee(_uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Text(esJefe ? "No hay proyectos registrados." : "No tienes proyectos asignados actualmente.");
              }

              // --- LÓGICA DE AGRUPACIÓN (EL TRUCO) ---
              Map<String, List<Job>> trabajosAgrupados = {};
              for (var job in snapshot.data!) {
                if (!trabajosAgrupados.containsKey(job.clientName)) {
                  trabajosAgrupados[job.clientName] = [];
                }
                trabajosAgrupados[job.clientName]!.add(job);
              }

              return Column(
                children: trabajosAgrupados.entries.map((entry) {
                  String cliente = entry.key;
                  List<Job> listaTrabajos = entry.value;

                  // Si el cliente tiene 1 solo trabajo, mostramos la tarjeta suelta
                  if (listaTrabajos.length == 1) {
                    return _buildJobCard(context, listaTrabajos.first, esJefe);
                  }

                  // Si tiene 2 o más, mostramos el "Acordeón"
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    child: ExpansionTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      collapsedBackgroundColor: Colors.purple.withOpacity(0.1), 
                      backgroundColor: Colors.purple.withOpacity(0.05),
                      iconColor: Colors.purple[700],
                      title: Text("$cliente - Proyectos Unificados (${listaTrabajos.length})", 
                             style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple[800])),
                      subtitle: Text("Postcode: ${listaTrabajos.first.postcode}"),
                      children: listaTrabajos.map((job) => Padding(
                        padding: const EdgeInsets.only(left: 16.0), // Sangría para anidados
                        child: _buildJobCard(context, job, esJefe, isNested: true),
                      )).toList(),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // Agregamos el parámetro isNested
  Widget _buildJobCard(BuildContext context, Job job, bool esJefe, {bool isNested = false}) {
    Color statusColor = job.status.toLowerCase().contains('finalizado') ? Colors.green : 
                        job.status.toLowerCase().contains('progreso') ? Colors.orange : Colors.red;
    return Card(
      elevation: isNested ? 0 : 2, // Si está anidado no lleva sombra
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(isNested ? job.jobTitle : "${job.clientName} - ${job.jobTitle}", 
               style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text("Postcode: ${job.postcode}"),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => JobDetailScreen(job: job))),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: statusColor)),
              child: Text(job.status.toUpperCase(), style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.bold)),
            ),
            if (esJefe) ...[
              IconButton(icon: const Icon(Icons.edit, color: Colors.blue, size: 20), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => AddJobScreen(job: job)))),
              IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 20), onPressed: () => _confirmDeleteJob(context, job.id)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarItem(int index, IconData icon, String label, {Color? color}) {
    bool isSelected = _selectedIndex == index;
    return ListTile(
      leading: Icon(icon, color: isSelected ? Colors.purple : (color ?? Colors.grey), size: 22),
      title: Text(label, style: TextStyle(color: isSelected ? Colors.purple : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 14)),
      onTap: () {
        setState(() => _selectedIndex = index);
        _handleSidebarNavigation(index, context);
      },
    );
  }

  void _handleSidebarNavigation(int index, BuildContext context) {
    _fs.getUserRole(_uid).first.then((rol) {
      final bool esJefe = rol == 'admin';
      Widget? screen;
      switch (index) {
        case 1: screen = const VisitasScreen(); break;
        case 2: screen = const ClientesScreen(); break;
        case 3: screen = const EmpleadosScreen(); break; 
        case 4: screen = const TrabajosScreen(); break;
        case 5: screen = const FacturasScreen(); break;
        case 6: screen = const ArrearsScreen(); break;
        case 7: screen = const GestionPersonalScreen(); break;
        case 8: screen = AgendaScreen(esAdmin: esJefe); break;
        case 9: screen = const VatScreen(); break;
        case 10: screen = const ReworkScreen(); break; 
      }
      if (screen != null) Navigator.push(context, MaterialPageRoute(builder: (context) => screen!));
    });
  }

  Widget _buildMenuButton(BuildContext context, String title, IconData icon, Color color, Widget destination) {
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => destination)),
      child: Container(
        decoration: BoxDecoration(
          color: color, 
          borderRadius: BorderRadius.circular(15), 
          boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))]
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 30),
            const SizedBox(height: 5),
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
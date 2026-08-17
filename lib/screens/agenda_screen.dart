import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';

class AgendaScreen extends StatefulWidget {
  final bool esAdmin;
  const AgendaScreen({super.key, required this.esAdmin});

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late TabController _tabController;
  
  CalendarFormat _calendarFormat = CalendarFormat.month; // MATRIZ DE MES
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ==========================================
  // --- GESTIÓN DE AGENDA (EDITAR/ELIMINAR) ---
  // ==========================================
  void _gestionarEvento({DocumentSnapshot? doc}) {
    final taskCtrl = TextEditingController(text: doc != null ? doc['tarea'] : "");
    DateTime fechaSeleccionada = doc != null ? (doc['fecha_hora'] as Timestamp).toDate() : _selectedDay!;
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(fechaSeleccionada);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(doc == null ? "Agendar Evento" : "Editar Evento"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: taskCtrl, decoration: const InputDecoration(labelText: "Tarea/Cita")),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today, size: 20),
                title: Text("Día: ${DateFormat('dd/MM/yyyy').format(fechaSeleccionada)}"),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context, 
                    initialDate: fechaSeleccionada,
                    firstDate: DateTime(2024), 
                    lastDate: DateTime(2030)
                  );
                  if (d != null) setDialogState(() => fechaSeleccionada = d);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time, size: 20),
                title: Text("Hora: ${selectedTime.format(context)}"),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: selectedTime);
                  if (t != null) setDialogState(() => selectedTime = t);
                },
              ),
            ],
          ),
          actions: [
            if (doc != null)
              IconButton(
                icon: const Icon(Icons.delete_forever, color: Colors.red),
                onPressed: () async {
                  await doc.reference.delete();
                  Navigator.pop(context);
                },
              ),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
            ElevatedButton(
              onPressed: () async {
                if (taskCtrl.text.isEmpty) return;
                final fullDateTime = DateTime(
                  fechaSeleccionada.year, fechaSeleccionada.month, fechaSeleccionada.day, 
                  selectedTime.hour, selectedTime.minute
                );
                
                final data = {
                  'tarea': taskCtrl.text.trim(),
                  'fecha_hora': Timestamp.fromDate(fullDateTime),
                  'completada': doc != null ? doc['completada'] : false,
                };

                doc == null 
                  ? await _db.collection('agenda_attila').add(data) 
                  : await doc.reference.update(data);
                
                if (mounted) Navigator.pop(context);
              }, 
              child: const Text("GUARDAR")
            )
          ],
        ),
      ),
    );
  }

  // ==========================================
  // --- GESTIÓN DE TO-DO (EDITAR/ELIMINAR) ---
  // ==========================================
  void _gestionarTareaTodo({DocumentSnapshot? doc}) {
    final taskCtrl = TextEditingController(text: doc != null ? doc['task'] : "");
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(doc == null ? "Nueva Tarea" : "Editar Tarea"),
        content: TextField(controller: taskCtrl, decoration: const InputDecoration(hintText: "Ej: Comprar pintura")),
        actions: [
          if (doc != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () async {
                await doc.reference.delete();
                Navigator.pop(context);
              },
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              if (taskCtrl.text.isEmpty) return;
              if (doc == null) {
                await _db.collection('checklist').add({
                  'task': taskCtrl.text.trim(),
                  'isDone': false,
                  'createdAt': FieldValue.serverTimestamp(),
                });
              } else {
                await doc.reference.update({'task': taskCtrl.text.trim()});
              }
              if (mounted) Navigator.pop(context);
            }, 
            child: const Text( "GUARDAR")
          )
        ],
      ),
    );
  }

  // ==========================================
  // --- GESTIÓN DE PROSPECTOS (EDITAR/ELIMINAR) ---
  // ==========================================
  void _gestionarProspecto({DocumentSnapshot? doc}) {
    final nameCtrl = TextEditingController(text: doc != null ? doc['contactName'] : "");
    final descCtrl = TextEditingController(text: doc != null ? doc['description'] : "");
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(doc == null ? "Nuevo Prospecto" : "Editar Prospecto"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Nombre")),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: "Detalle/Interés"), maxLines: 2),
          ],
        ),
        actions: [
          if (doc != null)
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              onPressed: () async {
                await doc.reference.delete();
                Navigator.pop(context);
              },
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isEmpty) return;
              final data = {
                'contactName': nameCtrl.text.trim(),
                'description': descCtrl.text.trim(),
                'status': doc != null ? doc['status'] : 'contactado',
                'date': doc != null ? doc['date'] : FieldValue.serverTimestamp(),
              };
              doc == null 
                ? await _db.collection('prospectos').add(data) 
                : await doc.reference.update(data);
              
              if (mounted) Navigator.pop(context);
            }, 
            child: const Text("GUARDAR")
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Agenda & Prospectos"),
        backgroundColor: const Color(0xFF4A148C),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: "MATRIZ", icon: Icon(Icons.calendar_month)),
            Tab(text: "TO-DO", icon: Icon(Icons.checklist)),
            Tab(text: "PROSPECTOS", icon: Icon(Icons.person_search)),
          ],
        ),
      ),
      floatingActionButton: widget.esAdmin ? FloatingActionButton(
        backgroundColor: Colors.purple[800],
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () {
          if (_tabController.index == 0) {
            _gestionarEvento();
          } else if (_tabController.index == 1) _gestionarTareaTodo();
          else _gestionarProspecto();
        },
      ) : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCronogramaTab(),
          _buildChecklistTab(),
          _buildProspectosTab(),
        ],
      ),
    );
  }

  // --- TAB 1: CRONOGRAMA ---
  Widget _buildCronogramaTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: _db.collection('agenda_attila').orderBy('fecha_hora').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final tareasDia = snapshot.data!.docs.where((doc) {
          final fecha = (doc['fecha_hora'] as Timestamp).toDate();
          return isSameDay(fecha, _selectedDay);
        }).toList();

        return Column(
          children: [
            TableCalendar(
              firstDay: DateTime.utc(2024, 1, 1), 
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay, 
              calendarFormat: _calendarFormat,
              headerStyle: const HeaderStyle(formatButtonVisible: true, titleCentered: true),
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (sel, foc) => setState(() { _selectedDay = sel; _focusedDay = foc; }),
              onFormatChanged: (fmt) => setState(() => _calendarFormat = fmt),
              calendarStyle: const CalendarStyle(
                todayDecoration: BoxDecoration(color: Colors.purpleAccent, shape: BoxShape.circle),
                selectedDecoration: BoxDecoration(color: Color(0xFF4A148C), shape: BoxShape.circle),
              ),
              eventLoader: (day) {
                return snapshot.data!.docs.where((doc) {
                  return isSameDay((doc['fecha_hora'] as Timestamp).toDate(), day);
                }).toList();
              },
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: tareasDia.length,
                itemBuilder: (context, i) {
                  final doc = tareasDia[i];
                  return ListTile(
                    leading: Text(DateFormat('HH:mm').format((doc['fecha_hora'] as Timestamp).toDate()), 
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4A148C))),
                    title: Text(doc['tarea']),
                    trailing: const Icon(Icons.edit, size: 20),
                    onTap: () => _gestionarEvento(doc: doc),
                  );
                },
              ),
            )
          ],
        );
      },
    );
  }

  // --- TAB 2: TO-DO ---
  Widget _buildChecklistTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: _db.collection('checklist').orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return ListView.builder(
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, i) {
            final doc = snapshot.data!.docs[i];
            return CheckboxListTile(
              title: Text(doc['task'], style: TextStyle(decoration: doc['isDone'] ? TextDecoration.lineThrough : null)),
              value: doc['isDone'],
              onChanged: (v) => doc.reference.update({'isDone': v}),
              secondary: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _gestionarTareaTodo(doc: doc)),
                  IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => doc.reference.delete()),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- TAB 3: PROSPECTOS ---
  Widget _buildProspectosTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: _db.collection('prospectos').orderBy('date', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(15), color: Colors.grey[200],
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statItem("Total", docs.length.toString(), Colors.black),
                  _statItem("Presupuesto", docs.where((d) => d['status'] == 'presupuesto_enviado').length.toString(), Colors.blue),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final data = docs[i].data() as Map<String, dynamic>;
                  return Card(
                    child: ListTile(
                      title: Text(data['contactName'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(data['description']),
                      trailing: const Icon(Icons.more_vert),
                      onTap: () => _opcionesProspecto(docs[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(children: [Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)), Text(label, style: const TextStyle(fontSize: 10))]);
  }

  void _opcionesProspecto(DocumentSnapshot doc) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Icons.edit, color: Colors.blue), title: const Text("Editar Datos"), onTap: () { Navigator.pop(context); _gestionarProspecto(doc: doc); }),
          ListTile(leading: const Icon(Icons.send, color: Colors.green), title: const Text("Presupuesto Enviado"), onTap: () { doc.reference.update({'status': 'presupuesto_enviado'}); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.delete_forever, color: Colors.red), title: const Text("Eliminar Registro"), onTap: () { doc.reference.delete(); Navigator.pop(context); }),
        ],
      ),
    );
  }
}
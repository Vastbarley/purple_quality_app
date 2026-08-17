import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart'; 
import '../services/pdf_service.dart';
import 'finish_job_screen.dart';
import 'control_horas_screen.dart'; // NUEVO: Importamos la pantalla que creamos
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class JobDetailScreen extends StatefulWidget {
  final Job job;
  const JobDetailScreen({super.key, required this.job});

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  final FirestoreService _fs = FirestoreService();
  final StorageService _storage = StorageService(); 
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? "";

  late String _currentStatus;
  late String _currentBrief; 
  late double _currentTotalAmount; 
  late String _currentTimesheetUrl;
  bool _isUploading = false;

  late int _fotosCount;
  late int _videosCount;
  late bool _jobSheetCargado;
  late List<String> _empleadosAsignados;
  
  Map<String, dynamic>? _localWorkOrderData;
  
  @override
  void initState() {
    super.initState();
    _currentStatus = widget.job.status;
    _currentBrief = widget.job.brief;
    _currentTotalAmount = widget.job.totalAmount; 
    _currentTimesheetUrl = widget.job.timesheetImageUrl;
    _empleadosAsignados = List.from(widget.job.empleadosIds);
    _localWorkOrderData = widget.job.workOrderData; 
    _refreshLocalState(); 
  }

  void _refreshLocalState() {
    setState(() {
      _fotosCount = widget.job.fotosAntes.length + 
                    widget.job.fotosDespues.length + 
                    widget.job.fotosEvidencia.length;
      _videosCount = widget.job.videosEvidencia.length;
      _jobSheetCargado = _currentTimesheetUrl.isNotEmpty;
    });
  }

  // ==========================================
  // --- FASE 1: SALUD DEL PROYECTO (EN VIVO) ---
  // ==========================================
  Widget _buildProjectHealthCard() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        if (data == null) return const SizedBox.shrink();

        // Creamos un Job actualizado con la data en vivo para usar los Getters matemáticos
        final liveJob = Job.fromFirestore(data, widget.job.id);

        // Lógica de semáforo (FASE 1 y 2)
        Color semaforoColor = Colors.green;
        if (liveJob.isEnRiesgo) {
          semaforoColor = Colors.red;
        } else if (liveJob.porcentajeHorasConsumidas >= 60.0 || liveJob.margenActualPorcentaje < 40.0) {
          semaforoColor = Colors.orange;
        }

        return Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: semaforoColor, width: 2),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.monitor_heart, color: semaforoColor),
                    const SizedBox(width: 8),
                    const Text(
                      "SALUD DEL PROYECTO (EN VIVO)",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                const Divider(),
                _buildHealthRow("Precio acordado:", "£${liveJob.totalAmount.toStringAsFixed(2)}"),
                _buildHealthRow("Coste acumulado hoy:", "£${liveJob.costeAcumulado.toStringAsFixed(2)}", isAlert: liveJob.costeAcumulado > liveJob.totalAmount),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Margen actual:", style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        Text("£${liveJob.margenActualLibras.toStringAsFixed(2)} (${liveJob.margenActualPorcentaje.toStringAsFixed(1)}%)", 
                             style: TextStyle(fontWeight: FontWeight.bold, color: liveJob.tieneMargenBajo ? Colors.red : Colors.green)),
                        const SizedBox(width: 5),
                        Icon(liveJob.tieneMargenBajo ? Icons.warning : Icons.check_circle, color: liveJob.tieneMargenBajo ? Colors.red : Colors.green, size: 16),
                      ],
                    )
                  ],
                ),
                const Divider(),
                _buildHealthRow("Horas estimadas:", "${liveJob.horasEstimadas} h"),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Horas usadas:", style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        Text("${liveJob.horasUsadas} h (${liveJob.porcentajeHorasConsumidas.toStringAsFixed(1)}%)", 
                             style: TextStyle(fontWeight: FontWeight.bold, color: liveJob.excedeHoras ? Colors.red : Colors.black87)),
                        if (liveJob.excedeHoras) ...[
                           const SizedBox(width: 5),
                           const Icon(Icons.warning, color: Colors.red, size: 16),
                        ]
                      ],
                    )
                  ],
                ),
                const Divider(),
                // --- NUEVO: BOTÓN A LA PANTALLA DE CONTROL DIARIO ---
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4A148C), 
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context, 
                        MaterialPageRoute(builder: (context) => ControlHorasScreen(job: widget.job))
                      );
                    },
                    icon: const Icon(Icons.timer),
                    label: const Text("CONTROL DE HORAS DIARIO"),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHealthRow(String label, String value, {bool isAlert = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: isAlert ? Colors.red : Colors.black87)),
        ],
      ),
    );
  }

  // ==========================================
  // --- GESTIÓN DE GASTOS SEPARADOS ---
  // ==========================================
  void _gestionarGasto({required String campoFirebase, Map<String, dynamic>? gastoExistente, int? index}) {
    final descCtrl = TextEditingController(text: gastoExistente != null ? gastoExistente['descripcion'] : "");
    final priceCtrl = TextEditingController(text: gastoExistente != null ? gastoExistente['precio'].toString() : "");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(gastoExistente == null ? "Agregar Gasto" : "Editar Gasto"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: "Descripción")),
            TextField(controller: priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: "Precio (£)", prefixText: "£ ")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              double precio = double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? 0.0;
              DocumentSnapshot doc = await FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).get();
              final data = doc.data() as Map<String, dynamic>?;
              List<dynamic> listaActualizada = List.from(data?[campoFirebase] ?? []);
              
              if (index == null) {
                listaActualizada.add({'descripcion': descCtrl.text, 'precio': precio});
              } else {
                listaActualizada[index] = {'descripcion': descCtrl.text, 'precio': precio};
              }

              await _fs.updateSingleField(widget.job.id, campoFirebase, listaActualizada);
              if (mounted) Navigator.pop(context);
            },
            child: const Text("GUARDAR")
          )
        ],
      ),
    );
  }

  // ==========================================
  // --- GESTIÓN DE FACTURA PERSISTENTE ---
  // ==========================================
  Future<void> _gestionarFactura() async {
    final doc = await FirebaseFirestore.instance.collection('facturas').doc(widget.job.id).get();
    final montoCtrl = TextEditingController(text: doc.exists ? doc['monto_total'].toString() : _currentTotalAmount.toString());
    final nroCtrl = TextEditingController(text: doc.exists ? doc['factura_nro'] : "INV-${widget.job.clientName.split(' ')[0].toUpperCase()}");

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Gestión de Factura"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nroCtrl, decoration: const InputDecoration(labelText: "Número de Factura")),
            const SizedBox(height: 10),
            TextField(controller: montoCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Monto Factura (£)", prefixText: "£ ")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              final double monto = double.tryParse(montoCtrl.text.replaceAll(',', '.')) ?? 0.0;
              final invoiceData = {
                'factura_nro': nroCtrl.text,
                'monto_total': monto,
                'job_id': widget.job.id,
                'cliente_id': widget.job.clientName,
                'fecha_emision': Timestamp.now(),
                'is_paid': false,
              };
              await FirebaseFirestore.instance.collection('facturas').doc(widget.job.id).set(invoiceData, SetOptions(merge: true));
              
              final facturaObj = Factura(
                id: widget.job.id, facturaNro: nroCtrl.text, clienteId: widget.job.clientName,
                fechaEmision: DateTime.now(), fechaVencimiento: DateTime.now().add(const Duration(days: 7)),
                montoTotal: monto, estadoPago: "pendiente", paymentMethod: "transferencia", isPaid: false
              );
              await PdfService.generateInvoice(facturaObj, widget.job.clientName, widget.job);
              if (mounted) Navigator.pop(context);
            }, 
            child: const Text("GUARDAR Y VER PDF")
          ),
        ],
      ),
    );
  }

  void _registrarPagoSemanal(bool esJefe) async {
    String? selectedEmpId;
    String? selectedEmpNombre;
    final montoCtrl = TextEditingController();
    final assigned = await _fs.getAssignedEmployees(_empleadosAsignados).first;
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Registro de Pago Semanal"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<String>(
                hint: const Text("Seleccionar Empleado"),
                value: selectedEmpId,
                isExpanded: true,
                items: assigned.map((e) => DropdownMenuItem(value: e.id, child: Text(e.nombre))).toList(),
                onChanged: (val) {
                  setDialogState(() {
                    selectedEmpId = val;
                    selectedEmpNombre = assigned.firstWhere((e) => e.id == val).nombre;
                  });
                },
              ),
              TextField(
                controller: montoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: "Monto pagado (£)", prefixText: "£ "),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
            ElevatedButton(
              onPressed: () async {
                if (selectedEmpId == null || montoCtrl.text.isEmpty) return;
                final nuevoPago = {
                  'empleado_id': selectedEmpId,
                  'empleado_nombre': selectedEmpNombre,
                  'monto': double.tryParse(montoCtrl.text.replaceAll(',', '.')) ?? 0.0,
                  'fecha_pago': DateFormat('dd/MM/yyyy').format(DateTime.now()),
                  'timestamp': Timestamp.now(),
                };
                await FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).update({
                  'pagos_semanales': FieldValue.arrayUnion([nuevoPago])
                });
                if (mounted) Navigator.pop(context);
              },
              child: const Text("REGISTRAR"),
            )
          ],
        ),
      ),
    );
  }

  void _eliminarPagoSemanal(dynamic pago) async {
    await FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).update({
      'pagos_semanales': FieldValue.arrayRemove([pago])
    });
  }

  void _editarCotizacion() {
    final ctrl = TextEditingController(text: _currentTotalAmount.toString());
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Editar Cotización"),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: "£ ", labelText: "Monto total"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            onPressed: () async {
              double nuevoMonto = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? _currentTotalAmount;
              await _fs.updateSingleField(widget.job.id, 'monto_total', nuevoMonto);
              setState(() { _currentTotalAmount = nuevoMonto; });
              if (mounted) Navigator.pop(context);
            },
            child: const Text("GUARDAR"),
          )
        ],
      ),
    );
  }

  void _gestionarRutaAccion({bool editar = false}) {
    final Map<String, dynamic>? dataToEdit = _localWorkOrderData;
    final descCtrl = TextEditingController(text: editar ? (dataToEdit?['description'] ?? "") : widget.job.brief);
    final exclCtrl = TextEditingController(text: editar ? (dataToEdit?['exclusions'] ?? "") : "");
    final startCtrl = TextEditingController(
      text: editar ? (dataToEdit?['start_date_time'] ?? "") : (widget.job.startDate != null ? DateFormat('EEEE d MMMM').format(widget.job.startDate!) : "")
    );
    final empCtrl = TextEditingController(text: editar ? (dataToEdit?['employee_names'] ?? "") : "");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(editar ? "EDITAR RUTA DE ACCIÓN" : "NUEVA RUTA DE ACCIÓN"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: empCtrl, decoration: const InputDecoration(labelText: "Employee Name(s)")),
              TextField(controller: startCtrl, decoration: const InputDecoration(labelText: "Start Date & Time")),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: "Job Description"), maxLines: 4),
              TextField(controller: exclCtrl, decoration: const InputDecoration(labelText: "Exclusions – DO NOT TOUCH"), maxLines: 3),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCELAR")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple[800]),
            onPressed: () async {
              final Map<String, dynamic> newWorkData = {
                'employee_names': empCtrl.text,
                'start_date_time': startCtrl.text,
                'description': descCtrl.text,
                'exclusions': exclCtrl.text,
                'materials': "All materials are provided by Purple Quality Building & Maintenance.",
                'important': "The technician must take clear photos before starting the job and after completing the work.",
              };
              await _fs.updateSingleField(widget.job.id, 'work_order_data', newWorkData);
              if (!mounted) return;
              setState(() { _localWorkOrderData = newWorkData; });
              await PdfService.generateWorkOrder(widget.job, newWorkData); 
              Navigator.pop(context);
            },
            child: const Text("GUARDAR Y VER PDF", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  Future<void> _eliminarRutaAccion() async {
    bool confirmar = await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("¿Eliminar Ruta?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("NO")),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("SÍ, ELIMINAR", style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;
    if (confirmar) {
      await _fs.updateSingleField(widget.job.id, 'work_order_data', null);
      if (mounted) setState(() { _localWorkOrderData = null; });
    }
  }

  Future<void> _verJobSheet() async {
    if (_currentTimesheetUrl.isEmpty) return;
    final Uri url = Uri.parse(_currentTimesheetUrl);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _subirArchivoBrief() async {
    setState(() => _isUploading = true);
    final resultado = await _storage.uploadBriefFile(widget.job.id);
    if (resultado != null && mounted) {
      await _fs.updateJobBriefFile(widget.job.id, resultado['url']!, resultado['name']!);
      setState(() { _currentBrief = "Archivo: ${resultado['name']}"; _isUploading = false; });
    } else if (mounted) { setState(() => _isUploading = false); }
  }

  Future<void> _descargarYVerArchivo() async {
    if (widget.job.briefArchivoUrl == null || widget.job.briefArchivoUrl!.isEmpty) return;
    final Uri url = Uri.parse(widget.job.briefArchivoUrl!);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _verGaleria() {
    final List<String> fotos = [...widget.job.fotosAntes, ...widget.job.fotosDespues, ...widget.job.fotosEvidencia];
    showModalBottomSheet(context: context, isScrollControlled: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))), builder: (context) => Container(height: MediaQuery.of(context).size.height * 0.75, padding: const EdgeInsets.all(16), child: Column(children: [const Text("Evidencia", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), const Divider(), Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8), itemCount: fotos.length, itemBuilder: (context, index) => Image.network(fotos[index], fit: BoxFit.cover)))])));
  }

  Future<void> _subirMedia(String tipo) async {
    setState(() => _isUploading = true);
    bool esVideo = tipo == "VIDEO";
    final urls = await _storage.uploadMultipleMedia(jobId: widget.job.id, isVideo: esVideo);
    if (urls.isNotEmpty && mounted) {
      String campo = tipo == "JOBSHEET" ? 'foto_timesheet' : (esVideo ? 'videos_evidencia' : 'fotos_evidencia');
      await _fs.updateSingleField(widget.job.id, campo, tipo == "JOBSHEET" ? urls.first : FieldValue.arrayUnion(urls));
      if (tipo == "JOBSHEET") setState(() { _currentTimesheetUrl = urls.first; });
      _refreshLocalState();
    }
    if (mounted) setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: _fs.getUserRole(_uid),
      builder: (context, snapshot) {
        final bool esJefe = snapshot.data == 'admin';
        final bool tieneRuta = _localWorkOrderData != null; 

        return Scaffold(
          appBar: AppBar(
            title: Text("Proyecto: ${widget.job.clientName}"), 
            backgroundColor: const Color(0xFF4A148C), foregroundColor: Colors.white,
            actions: [if (esJefe) IconButton(icon: const Icon(Icons.picture_as_pdf), onPressed: _gestionarFactura, tooltip: "Factura")],
          ),
          body: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    
                    // --- AGREGAMOS EL BLOQUE VITAL AQUÍ ARRIBA ---
                    if (esJefe) ...[
                      _buildProjectHealthCard(),
                      const SizedBox(height: 15),
                    ],

                    _buildBriefSection(esJefe),
                    const SizedBox(height: 15),

                    _buildCard("Información Económica", [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text("Monto Total: £${_currentTotalAmount.toStringAsFixed(2)}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                          if (esJefe) IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: _editarCotizacion),
                      ]),
                    ]),
                    const SizedBox(height: 15),

                    // --- SECCIÓN: GASTOS DEL CLIENTE ---
                    if (esJefe) _buildCard("Gastos Pagados por el Cliente", [
                      _buildDynamicExpenseList('gastos_cliente', Colors.blue),
                    ]),
                    const SizedBox(height: 15),

                    // --- SECCIÓN: GASTOS PURPLE QUALITY ---
                    if (esJefe) _buildCard("Gastos de Purple Quality (Restan Ganancia)", [
                      _buildDynamicExpenseList('desglose_materiales', Colors.red),
                    ]),
                    const SizedBox(height: 15),

                    _buildCard("Pagos Semanales (Payroll)", [
                      StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).snapshots(),
                        builder: (context, jobSnap) {
                          if (!jobSnap.hasData) return const LinearProgressIndicator();
                          final data = jobSnap.data?.data() as Map<String, dynamic>?;
                          List<dynamic> pagos = data?['pagos_semanales'] ?? [];
                          double totalP = 0; for (var p in pagos) { totalP += (p['monto'] ?? 0); }

                          return Column(
                            mainAxisSize: MainAxisSize.min, 
                            children: [
                              if (pagos.isEmpty) const Text("Sin adelantos.", style: TextStyle(fontSize: 12, color: Colors.grey)),
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: pagos.length,
                                itemBuilder: (context, index) {
                                  final p = pagos[index];
                                  return ListTile(
                                    dense: true, contentPadding: EdgeInsets.zero, 
                                    title: Text("${p['empleado_nombre']}"), subtitle: Text("Semana: ${p['fecha_pago']}"), 
                                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                        Text("£${p['monto']}"), 
                                        if (esJefe) IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18), onPressed: () => _eliminarPagoSemanal(p))
                                      ]
                                    )
                                  );
                                }
                              ),
                              const Divider(),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text("Total: £${totalP.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey)), 
                                  if (esJefe) ElevatedButton.icon(onPressed: () => _registrarPagoSemanal(esJefe), icon: const Icon(Icons.add, size: 16), label: const Text("PAGAR VIERNES"), style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[800], foregroundColor: Colors.white))
                                ]
                              ),
                            ]
                          );
                        },
                      ),
                    ]),
                    const SizedBox(height: 15),

                    if (tieneRuta || esJefe) ...[
                      _buildCard(tieneRuta ? "Instrucciones Operativas" : "Ruta de Acción", [
                        if (!tieneRuta && esJefe) SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _gestionarRutaAccion(), icon: const Icon(Icons.add_task), label: const Text("CREAR RUTA DE ACCIÓN"), style: ElevatedButton.styleFrom(backgroundColor: Colors.purple[900], foregroundColor: Colors.white)))
                        else if (tieneRuta) Row(children: [Expanded(child: ElevatedButton.icon(onPressed: () => PdfService.generateWorkOrder(widget.job, _localWorkOrderData!), icon: const Icon(Icons.file_download), label: Text(esJefe ? "VER/DESCARGAR" : "VER INSTRUCCIONES PDF"), style: ElevatedButton.styleFrom(backgroundColor: esJefe ? Colors.green[700] : Colors.blue[700], foregroundColor: Colors.white))), if (esJefe) ...[const SizedBox(width: 8), IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _gestionarRutaAccion(editar: true)), IconButton(icon: const Icon(Icons.delete_forever, color: Colors.red), onPressed: _eliminarRutaAccion)]]),
                      ]),
                      const SizedBox(height: 15),
                    ],

                    _buildCard("Ubicaciones y Tiempos", [
                      _buildRow(Icons.location_on, "Principal", "${widget.job.address}, ${widget.job.postcode}", isLink: true, url: widget.job.mapsLink),
                      if (widget.job.ubicaciones.isNotEmpty) ...[
                        const Divider(),
                        ...widget.job.ubicaciones.map((u) => _buildRow(
                          Icons.home_work, "Sitio Extra", "${u['direccion'] ?? ''}, ${u['codigo_postal'] ?? ''}", isLink: true, url: u['google_maps_link']
                        )),
                      ],
                      const Divider(),
                      _buildRow(Icons.calendar_month, "Fecha Inicio", widget.job.startDate != null ? DateFormat('dd/MM/yyyy').format(widget.job.startDate!) : "N/D"),
                      _buildRow(Icons.timer, "Duración", widget.job.duration),
                    ]),

                    _buildCard("Evidencia", [
                      Row(children: [Expanded(child: _buildMediaButton("FOTO", Icons.add_a_photo, _fotosCount > 0)), const SizedBox(width: 10), Expanded(child: _buildMediaButton("VIDEO", Icons.videocam, _videosCount > 0))]),
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: _verGaleria, icon: const Icon(Icons.collections), label: const Text("VER GALERÍA"))),
                      Text("📊 $_fotosCount fotos, $_videosCount videos", style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
                    ]),

                    _buildCard("JobSheet / Firma", [
                      Row(children: [Expanded(child: _buildMediaButton("JOBSHEET", Icons.assignment_turned_in, _jobSheetCargado)), if (_jobSheetCargado) ...[const SizedBox(width: 10), Expanded(child: ElevatedButton.icon(onPressed: _verJobSheet, icon: const Icon(Icons.remove_red_eye), label: const Text("VER FIRMA"), style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[800], foregroundColor: Colors.white)))]])
                    ]),

                    _buildCard("Estado del Proyecto", [
                      DropdownButtonFormField<String>(
                        initialValue: _currentStatus,
                        items: ['pendiente', 'en progreso', 'finalizado'].map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase()))).toList(),
                        onChanged: (newVal) async {
                          if (newVal == 'finalizado' && esJefe) { 
                            final assigned = await _fs.getAssignedEmployees(_empleadosAsignados).first;
                            if (mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => FinishJobScreen(job: widget.job.copyWith(totalAmount: _currentTotalAmount), assignedEmployees: assigned)));
                          } else if (newVal != null) {
                            setState(() => _currentStatus = newVal);
                            await _fs.updateJobStatus(widget.job.id, newVal, _empleadosAsignados);
                          }
                        },
                      ),
                    ]),
                    if (esJefe) ...[const Divider(height: 40), const Text("Seleccionar Equipo", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), _buildEmployeeSelectionList()],
                ]),
              ),
              if (_isUploading) Container(color: Colors.black45, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
            ],
          ),
        );
      }
    );
  }

  // --- FUNCIÓN GENÉRICA PARA LISTAS DE GASTOS ---
  Widget _buildDynamicExpenseList(String campo, Color totalColor) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final data = snap.data?.data() as Map<String, dynamic>?;
        final List<dynamic> lista = data?[campo] ?? [];
        double total = 0; for (var g in lista) { total += (g['precio'] ?? 0.0); }

        return Column(
          children: [
            if (lista.isEmpty) const Text("Sin registros.", style: TextStyle(fontSize: 12, color: Colors.grey)),
            ...lista.asMap().entries.map((entry) => ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              title: Text(entry.value['descripcion']?.toString().toUpperCase() ?? "MATERIAL"),
              subtitle: Text("£${(entry.value['precio'] ?? 0.0).toStringAsFixed(2)}"),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.edit, size: 18, color: Colors.blue), onPressed: () => _gestionarGasto(campoFirebase: campo, gastoExistente: entry.value, index: entry.key)),
                IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red), onPressed: () async {
                  List<dynamic> nueva = List.from(lista)..removeAt(entry.key);
                  await _fs.updateSingleField(widget.job.id, campo, nueva);
                }),
              ]),
            )),
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text("Total: £${total.toStringAsFixed(2)}", style: TextStyle(fontWeight: FontWeight.bold, color: totalColor)),
              ElevatedButton.icon(onPressed: () => _gestionarGasto(campoFirebase: campo), icon: const Icon(Icons.add, size: 16), label: const Text("AGREGAR"))
            ]),
          ],
        );
      },
    );
  }

  Widget _buildBriefSection(bool esJefe) {
    bool tieneArchivo = _currentBrief.contains("Archivo:");
    return Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: tieneArchivo ? Colors.green[50] : const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(12), border: Border.all(color: tieneArchivo ? Colors.green : Colors.amber[700]!, width: 2)), child: Column(children: [if (tieneArchivo) const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle, color: Colors.green, size: 20), SizedBox(width: 8), Text("DOCUMENTO VINCULADO", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))]), const SizedBox(height: 8), Text(_currentBrief, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)), const Divider(), Row(children: [if (esJefe) Expanded(child: OutlinedButton.icon(onPressed: _subirArchivoBrief, icon: Icon(tieneArchivo ? Icons.refresh : Icons.upload_file), label: const Text("SUBIR"))), if (tieneArchivo) const SizedBox(width: 10), if (tieneArchivo) Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700], foregroundColor: Colors.white), onPressed: _descargarYVerArchivo, icon: const Icon(Icons.file_open), label: const Text("VER DOC")))])]));
  }

  Widget _buildEmployeeSelectionList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _fs.getRegisteredEmployees(), 
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const LinearProgressIndicator();
        List<Map<String, dynamic>> allUsers = List.from(snapshot.data!);
        final manualStaff = [{'id': 'manual_estefan', 'nombre': 'Estefan', 'email': 'Sin cuenta', 'rol': 'empleado'}, {'id': 'manual_pedro', 'nombre': 'Pedro', 'email': 'Sin cuenta', 'rol': 'empleado'}];
        for (var staff in manualStaff) { if (!allUsers.any((u) => u['id'] == staff['id'])) allUsers.add(staff); }
        return ListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: allUsers.length, itemBuilder: (context, index) {
            final user = allUsers[index];
            final String userId = user['id']; 
            String name = (user['nombre'] ?? "").toUpperCase();
            if (name.isEmpty || name == "NUEVO USUARIO") name = (user['email'] ?? "").split('@')[0].replaceAll('.', ' ').toUpperCase();
            bool isSelected = _empleadosAsignados.contains(userId);
            return CheckboxListTile(title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)), subtitle: Text(user['email'] ?? "", style: const TextStyle(fontSize: 10, color: Colors.grey)), value: isSelected, onChanged: (bool? value) async {
                setState(() { value == true ? _empleadosAsignados.add(userId) : _empleadosAsignados.remove(userId); });
                await _fs.updateSingleField(widget.job.id, 'empleados_ids', _empleadosAsignados);
            });
        });
      },
    );
  }

  Widget _buildMediaButton(String tipo, IconData icono, bool tieneCarga) { return ElevatedButton.icon(onPressed: () => _subirMedia(tipo), icon: Icon(tieneCarga ? Icons.check_circle : icono), label: Text(tipo), style: ElevatedButton.styleFrom(backgroundColor: tieneCarga ? Colors.green[600] : Colors.blueGrey[700], foregroundColor: Colors.white)); }
  Widget _buildCard(String title, List<Widget> rows) { return Card(elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)), const Divider(), ...rows]))); }
  Widget _buildRow(IconData icon, String label, String value, {bool isLink = false, String? url}) { return ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(icon, color: const Color(0xFF4A148C)), title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)), subtitle: Text(value, style: TextStyle(color: isLink ? Colors.blue : Colors.black, fontWeight: FontWeight.bold)), onTap: isLink && url != null ? () => _launchURL(url) : null); }
  void _launchURL(String url) async { if (url.isEmpty) return; final Uri uri = Uri.parse(url); if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication); }
}
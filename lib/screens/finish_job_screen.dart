import 'package:flutter/material.dart';
import '../models.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../services/pdf_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FinishJobScreen extends StatefulWidget {
  final Job job;
  final List<Employee> assignedEmployees;

  const FinishJobScreen({super.key, required this.job, required this.assignedEmployees});

  @override
  State<FinishJobScreen> createState() => _FinishJobScreenState();
}

class _FinishJobScreenState extends State<FinishJobScreen> {
  final Map<String, TextEditingController> _hourControllers = {};
  final Map<String, TextEditingController> _pactadoControllers = {}; 
  final Map<String, bool> _isFlatRateMap = {}; 

  // --- LÓGICA DE MATERIALES DESGLOSADOS ---
  final List<Map<String, dynamic>> _materialItems = []; 
  
  final _notesController = TextEditingController(); 
  final _fixedPriceController = TextEditingController(); 
  final StorageService _storage = StorageService(); 
  final FirestoreService _fs = FirestoreService();

  bool _accompaniedByManager = false; 
  bool _isFixedPrice = false; 
  bool _isUploading = false;

  final List<String?> _urlsAntes = [null, null, null];
  final List<String?> _urlsDespues = [null, null, null];
  final List<String?> _urlsFirmas = [null, null, null];

  @override
  void initState() {
    super.initState();
    
    // CARGA DE DATOS EXISTENTES (NOMBRES CORREGIDOS SEGÚN MODELS.DART)
    _notesController.text = widget.job.completionNotes ?? "";
    
    for (var emp in widget.assignedEmployees) {
      double horasPrevias = widget.job.employeeHours[emp.id] ?? 0.0;
      _hourControllers[emp.id] = TextEditingController(
        text: horasPrevias > 0 ? horasPrevias.toString() : ""
      );
      _pactadoControllers[emp.id] = TextEditingController();
      _isFlatRateMap[emp.id] = false; 
    }

    _fixedPriceController.text = widget.job.totalAmount.toStringAsFixed(2);

    // CARGAR GASTOS PREVIOS SI EXISTEN
    if (widget.job.desgloseMateriales.isNotEmpty) {
      for (var mat in widget.job.desgloseMateriales) {
        _materialItems.add({
          'controller_desc': TextEditingController(text: mat['descripcion']?.toString() ?? ""),
          'controller_price': TextEditingController(text: mat['precio']?.toString() ?? ""),
        });
      }
    } else {
      _addMaterialField(); 
    }

    // CARGAR FOTOS PREVIAS
    if (widget.job.fotosAntes.isNotEmpty) _urlsAntes[0] = widget.job.fotosAntes.first;
    if (widget.job.fotosDespues.isNotEmpty) _urlsDespues[0] = widget.job.fotosDespues.first;
    if (widget.job.timesheetImageUrl.isNotEmpty) _urlsFirmas[0] = widget.job.timesheetImageUrl;
  }

  // --- FUNCIONES PARA MATERIALES DINÁMICOS ---
  void _addMaterialField() {
    setState(() {
      _materialItems.add({
        'controller_desc': TextEditingController(),
        'controller_price': TextEditingController(),
      });
    });
  }

  void _removeMaterialField(int index) {
    if (_materialItems.length > 1) {
      setState(() => _materialItems.removeAt(index));
    }
  }

  double _getTotalMaterialCosts() {
    double total = 0;
    for (var item in _materialItems) {
      double price = double.tryParse(item['controller_price'].text.replaceAll(',', '.')) ?? 0.0;
      total += price;
    }
    return total;
  }

  double _calcularPagoEmpleado(Employee emp, String id) {
    if (_isFlatRateMap[id] == true) {
      return double.tryParse(_pactadoControllers[id]!.text.replaceAll(',', '.')) ?? 0.0;
    }
    double horas = double.tryParse(_hourControllers[id]!.text.replaceAll(',', '.')) ?? 0.0;
    if (horas <= 0) return 0;
    if (emp.nombre.toUpperCase().contains("VALERIA")) return horas * 13.50;
    if (_accompaniedByManager) return horas * 13.50;
    if (horas <= 1) return horas * 25;
    return 25 + ((horas - 1) * 15);
  }

  void _descargarComprobante(Employee emp, double total) {
    double horas = double.tryParse(_hourControllers[emp.id]!.text.replaceAll(',', '.')) ?? 0.0;
    PdfService.generateEmployeeReceipt(employee: emp, job: widget.job, hours: horas, totalPay: total);
  }

  Future<void> _capturarEvidenciaMulti(String tipo, int index) async {
    setState(() => _isUploading = true);
    final urls = await _storage.uploadMultipleMedia(jobId: "${widget.job.id}_site_$index", isVideo: false);
    if (urls.isNotEmpty && mounted) {
      setState(() {
        if (tipo == "ANTES") {
          _urlsAntes[index] = urls.first;
        } else if (tipo == "DESPUÉS") _urlsDespues[index] = urls.first;
        else if (tipo == "FIRMA") _urlsFirmas[index] = urls.first;
      });
    }
    if (mounted) setState(() => _isUploading = false);
  }

  void _mostrarDialogoPago() async {
    String? metodoPago; 
    bool? fuePagado;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Confirmación de Pago"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("¿El cliente pagó el total del trabajo ahora mismo?"),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => setDialogState(() { fuePagado = false; Navigator.pop(context); }), child: const Text("NO (Ir a Arrears)"))),
                  const SizedBox(width: 10),
                  Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.green), onPressed: () => setDialogState(() => fuePagado = true), child: const Text("SÍ, PAGÓ"))),
                ],
              ),
              if (fuePagado == true) ...[
                const SizedBox(height: 20),
                const Text("Método:", style: TextStyle(fontWeight: FontWeight.bold)),
                RadioListTile(title: const Text("Transferencia"), value: "transferencia", groupValue: metodoPago, onChanged: (val) => setDialogState(() => metodoPago = val)),
                RadioListTile(title: const Text("Efectivo"), value: "efectivo", groupValue: metodoPago, onChanged: (val) => setDialogState(() => metodoPago = val)),
                ElevatedButton(onPressed: metodoPago == null ? null : () => Navigator.pop(context), child: const Text("CONFIRMAR Y GUARDAR")),
              ]
            ],
          ),
        ),
      ),
    );

    if (fuePagado != null) _procesarCierreFinal(fuePagado!, metodoPago);
  }

  void _procesarCierreFinal(bool pagado, String? metodo) async {
    setState(() => _isUploading = true);
    Map<String, double> finalHours = {};
    _hourControllers.forEach((id, controller) => finalHours[id] = double.tryParse(controller.text.replaceAll(',', '.')) ?? 0.0);

    double montoFinal = _isFixedPrice ? (double.tryParse(_fixedPriceController.text.replaceAll(',', '.')) ?? 0.0) : widget.job.totalAmount;

    List<dynamic> currentLocs = widget.job.ubicaciones.isNotEmpty ? List.from(widget.job.ubicaciones) : [{'direccion': widget.job.address, 'postcode': widget.job.postcode, 'brief': widget.job.brief}];
    List<Map<String, dynamic>> updatedLocs = [];
    for (int i = 0; i < currentLocs.length; i++) {
      updatedLocs.add({...currentLocs[i], 'foto_antes': _urlsAntes[i] ?? "", 'foto_despues': _urlsDespues[i] ?? "", 'firma': _urlsFirmas[i] ?? "", 'completado': true});
    }

    List<Map<String, dynamic>> materialesDB = _materialItems.map((m) => {
      'descripcion': m['controller_desc'].text,
      'precio': double.tryParse(m['controller_price'].text.replaceAll(',', '.')) ?? 0.0
    }).toList();

    try {
      // LLAMADA CORREGIDA: Se usa 'employeeHours' y 'completionNotes' según models.dart
      await _fs.finalizeJob(
        jobId: widget.job.id, 
        hours: finalHours, 
        materials: _getTotalMaterialCosts(),
        desgloseGastos: materialesDB, 
        employeeIds: widget.job.empleadosIds, 
        fotoAntes: _urlsAntes[0] ?? (widget.job.fotosAntes.isNotEmpty ? widget.job.fotosAntes.first : ""), 
        fotoDespues: _urlsDespues[0] ?? (widget.job.fotosDespues.isNotEmpty ? widget.job.fotosDespues.first : ""), 
        fotoFirma: _urlsFirmas[0] ?? widget.job.timesheetImageUrl, 
        montoFinalFactura: montoFinal,
        clienteNombre: widget.job.clientName,
        completionNotes: _notesController.text,
      );

      // GUARDADO MANUAL PARA PERSISTENCIA TOTAL
      await FirebaseFirestore.instance.collection('trabajos').doc(widget.job.id).update({
        'ubicaciones': updatedLocs,
        'desglose_materiales': materialesDB,
        'estado': 'finalizado'
      });
      
      final query = await FirebaseFirestore.instance.collection('facturas').where('job_id', isEqualTo: widget.job.id).get();
      if (query.docs.isNotEmpty) {
        await query.docs.first.reference.update({'is_paid': pagado, 'estado_pago': pagado ? 'pagado' : 'pendiente', 'metodo_pago': metodo ?? 'n/a'});
      }

      if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally { if (mounted) setState(() => _isUploading = false); }
  }

  @override
  Widget build(BuildContext context) {
    List<dynamic> ubicaciones = widget.job.ubicaciones.isNotEmpty ? widget.job.ubicaciones : [{'direccion': widget.job.address, 'brief': widget.job.brief}];

    return Scaffold(
      appBar: AppBar(title: const Text("Cierre y Balance Final"), backgroundColor: const Color(0xFF4A148C), foregroundColor: Colors.white),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeader("1. Condición de Trabajo"),
                _buildToggleCard(title: "¿Acompañados por Manager?", subtitle: _accompaniedByManager ? "Tarifa equipo: £13.50/h" : "Tarifa equipo: £25 + £15/h", value: _accompaniedByManager, onChanged: (val) => setState(() => _accompaniedByManager = val)),
                
                const SizedBox(height: 20),
                _sectionHeader("2. Cobro al Cliente (Ingreso)"),
                _buildToggleCard(title: "¿Precio Pactado con Cliente?", subtitle: _isFixedPrice ? "Monto manual" : "Monto de presupuesto", value: _isFixedPrice, onChanged: (val) => setState(() => _isFixedPrice = val)),
                if (_isFixedPrice) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _fixedPriceController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: "Monto Factura Cliente (£)", border: OutlineInputBorder(), prefixText: "£ "))),
                
                const SizedBox(height: 20),
                _sectionHeader("3. Pago a Técnicos (Gasto de Labor)"),
                ...widget.assignedEmployees.map((emp) => _buildEmployeePaymentCard(emp)),
                
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sectionHeader("4. Gastos Adicionales / Materiales"),
                    IconButton(onPressed: _addMaterialField, icon: const Icon(Icons.add_circle, color: Colors.green, size: 30)),
                  ],
                ),
                ..._materialItems.asMap().entries.map((entry) {
                  int idx = entry.key;
                  var controllers = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      children: [
                        Expanded(flex: 3, child: TextField(controller: controllers['controller_desc'], decoration: const InputDecoration(hintText: "Ej: Nafta / Luz", border: OutlineInputBorder()))),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: TextField(controller: controllers['controller_price'], keyboardType: TextInputType.number, decoration: const InputDecoration(prefixText: "£ ", border: OutlineInputBorder()), onChanged: (_) => setState(() {}))),
                        IconButton(onPressed: () => _removeMaterialField(idx), icon: const Icon(Icons.remove_circle, color: Colors.red)),
                      ],
                    ),
                  );
                }),

                const Divider(height: 40),
                _sectionHeader("5. Evidencia por Ubicación"),
                ...ubicaciones.asMap().entries.map((entry) {
                  int idx = entry.key; var loc = entry.value;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 15),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("CASA: ${loc['direccion']}", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4A148C))),
                          const SizedBox(height: 10),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_photoAction("ANTES", Icons.photo_camera, _urlsAntes[idx], () => _capturarEvidenciaMulti("ANTES", idx)), _photoAction("DESPUÉS", Icons.check_circle, _urlsDespues[idx], () => _capturarEvidenciaMulti("DESPUÉS", idx)), _photoAction("FIRMA", Icons.draw, _urlsFirmas[idx], () => _capturarEvidenciaMulti("FIRMA", idx))]),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 30),
                _buildFinancialSummaryBox(),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                    onPressed: _isUploading ? null : _mostrarDialogoPago,
                    child: Text(_isUploading ? "PROCESANDO..." : "GUARDAR Y FINALIZAR", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
          if (_isUploading) Container(color: Colors.black45, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
        ],
      ),
    );
  }

  Widget _buildEmployeePaymentCard(Employee emp) {
    bool isFlat = _isFlatRateMap[emp.id] ?? false;
    double totalAPagar = _calcularPagoEmpleado(emp, emp.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            ListTile(
              leading: CircleAvatar(child: Text(emp.nombre[0])),
              title: Text(emp.nombre, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(isFlat ? "Pago Pactado" : "Pago por Horas"),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [const Text("Pactado?"), Switch(value: isFlat, onChanged: (val) => setState(() => _isFlatRateMap[emp.id] = val))]),
            ),
            Row(
              children: [
                Expanded(child: TextField(controller: isFlat ? _pactadoControllers[emp.id] : _hourControllers[emp.id], textAlign: TextAlign.center, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: isFlat ? "Monto (£)" : "Horas", prefixText: isFlat ? "£ " : "", border: const OutlineInputBorder()), onChanged: (_) => setState(() {}))),
                const SizedBox(width: 10),
                Column(children: [Text("Total: £${totalAPagar.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)), IconButton(icon: const Icon(Icons.picture_as_pdf, color: Colors.blue), onPressed: () => _descargarComprobante(emp, totalAPagar))])
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildFinancialSummaryBox() {
    double totalLaborCalculada = 0;
    List<Widget> employeeRows = [];

    double yaPagadoSemanas = 0;
    for (var p in widget.job.pagosSemanales) {
      yaPagadoSemanas += (p['monto'] ?? 0.0);
    }

    _isFlatRateMap.forEach((id, isFlat) {
      final emp = widget.assignedEmployees.firstWhere((e) => e.id == id);
      double pago = _calcularPagoEmpleado(emp, id);
      totalLaborCalculada += pago;
      if (pago > 0) employeeRows.add(_summaryRow("${emp.nombre}:", "£${pago.toStringAsFixed(2)}", isSmall: true));
    });

    double brutoTotal = _isFixedPrice ? (double.tryParse(_fixedPriceController.text.replaceAll(',', '.')) ?? 0.0) : widget.job.totalAmount;
    double montoNetoSinVat = brutoTotal / 1.20;
    double vatADescontar = brutoTotal - montoNetoSinVat;
    
    double totalMateriales = _getTotalMaterialCosts();
    double margenParaComision = montoNetoSinVat - totalMateriales;
    double comisionManager = margenParaComision > 0 ? margenParaComision * 0.10 : 0.0;
    
    double saldoPendienteHoy = totalLaborCalculada - yaPagadoSemanas;
    double gananciaPQ = margenParaComision - totalLaborCalculada - comisionManager;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: const Color(0xFF1A237E), borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Resumen de Labor (Técnicos):", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14)),
          ...employeeRows,
          _summaryRow("Total Sueldos Proyecto:", "£${totalLaborCalculada.toStringAsFixed(2)}", isBold: true),
          _summaryRow("Ya pagado los viernes:", "- £${yaPagadoSemanas.toStringAsFixed(2)}", color: Colors.orangeAccent),
          _summaryRow("SALDO A PAGAR HOY:", "£${saldoPendienteHoy.toStringAsFixed(2)}", isBold: true, color: Colors.greenAccent),
          const SizedBox(height: 10),
          
          _summaryRow("Gastos Materiales (Total):", "£${totalMateriales.toStringAsFixed(2)}"),
          if (_materialItems.any((m) => m['controller_price'].text.isNotEmpty))
            Container(
              margin: const EdgeInsets.only(top: 5, bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
              child: Column(
                children: _materialItems.where((m) => m['controller_price'].text.isNotEmpty).map((item) {
                  String desc = item['controller_desc'].text.isEmpty ? "Material" : item['controller_desc'].text;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("• $desc", style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        Text("£${item['controller_price'].text}", style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          const Divider(color: Colors.white24),
          _summaryRow("Cobro Cliente (Inc. VAT):", "£${brutoTotal.toStringAsFixed(2)}"),
          _summaryRow("VAT a descontar (20%):", "- £${vatADescontar.toStringAsFixed(2)}", color: Colors.redAccent),
          const Divider(color: Colors.white24),
          _summaryRow("Comisión Manager (10%):", "- £${comisionManager.toStringAsFixed(2)}", color: Colors.orangeAccent),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("GANANCIA PURPLE QUALITY:", style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                Text("£${gananciaPQ.toStringAsFixed(2)}", style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4A148C))));
  Widget _summaryRow(String label, String value, {bool isBold = false, bool isSmall = false, Color color = Colors.white}) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: TextStyle(color: color.withOpacity(0.8), fontSize: isSmall ? 12 : 14, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)), Text(value, style: TextStyle(color: color, fontSize: isSmall ? 12 : 14, fontWeight: FontWeight.bold))]));
  Widget _photoAction(String label, IconData icon, String? url, VoidCallback onTap) {
    bool hasPhoto = url != null && url.isNotEmpty;
    return Column(children: [CircleAvatar(radius: 25, backgroundColor: hasPhoto ? Colors.green[100] : Colors.purple[50], child: IconButton(icon: Icon(hasPhoto ? Icons.check : icon, color: hasPhoto ? Colors.green : Colors.purple[900]), onPressed: onTap)), Text(label, style: const TextStyle(fontSize: 10))]);
  }
  Widget _buildToggleCard({required String title, required String subtitle, required bool value, required Function(bool) onChanged}) => Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey[300]!)), child: SwitchListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)), subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)), value: value, activeThumbColor: const Color(0xFF4A148C), onChanged: onChanged));
}
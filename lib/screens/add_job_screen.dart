import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../models.dart'; 
import 'package:intl/intl.dart';

class AddJobScreen extends StatefulWidget {
  final Job? job;
  const AddJobScreen({super.key, this.job});

  @override
  State<AddJobScreen> createState() => _AddJobScreenState();
}

class _AddJobScreenState extends State<AddJobScreen> {
  final _formKey = GlobalKey<FormState>();
  
  final TextEditingController _clientController = TextEditingController();
  final TextEditingController _jobTitleController = TextEditingController(); // NUEVO: Título del Trabajo
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _mapsController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();
  final TextEditingController _netAmountController = TextEditingController();
  
  final List<Map<String, TextEditingController>> _locationControllers = [];
  List<Cliente> _clientesExistentes = []; // Lista para el autocompletado

  DateTime? _selectedStartDate;
  String _selectedStatus = 'pendiente';
  double _totalAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _cargarClientes(); // Cargar la lista de clientes al inicio

    if (widget.job != null) {
      _clientController.text = widget.job!.clientName;
      _jobTitleController.text = widget.job!.jobTitle; // Cargar título si edita
      _durationController.text = widget.job!.duration;
      _mapsController.text = widget.job!.mapsLink;
      _selectedStatus = widget.job!.status;
      _selectedStartDate = widget.job!.startDate;
      _netAmountController.text = widget.job!.totalAmount.toStringAsFixed(2);
      _totalAmount = widget.job!.totalAmount;
      
      _addLocationField(
        initialAddress: widget.job!.address,
        initialPostcode: widget.job!.postcode,
        initialBrief: widget.job!.brief,
      );
    } else {
      _addLocationField(); 
    }
  }

  // --- LÓGICA DE AUTOCOMPLETADO DE CLIENTES ---
  Future<void> _cargarClientes() async {
    final docs = await FirebaseFirestore.instance.collection('clientes').get();
    setState(() {
      _clientesExistentes = docs.docs.map((d) => Cliente.fromFirestore(d.data(), d.id)).toList();
    });
  }

  void _autocompletarDatosCliente(Cliente cliente) {
    setState(() {
      _contactController.text = cliente.telefono;
      if (_locationControllers.isNotEmpty) {
        _locationControllers[0]['address']!.text = cliente.direccion;
        _locationControllers[0]['postcode']!.text = cliente.postcode;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Datos del cliente cargados automáticamente"), backgroundColor: Colors.green)
    );
  }
  // ---------------------------------------------

  void _addLocationField({String? initialAddress, String? initialPostcode, String? initialBrief}) {
    if (_locationControllers.length < 3) {
      setState(() {
        _locationControllers.add({
          'address': TextEditingController(text: initialAddress ?? ""),
          'postcode': TextEditingController(text: initialPostcode ?? ""),
          'brief': TextEditingController(text: initialBrief ?? ""),
        });
      });
    }
  }

  void _removeLocationField(int index) {
    if (_locationControllers.length > 1) {
      setState(() {
        _locationControllers.removeAt(index);
      });
    }
  }

  void _verificarEmpleadosCerca(String nuevoPostcode) async {
    if (nuevoPostcode.length < 3) return;
    String sectorNuevo = nuevoPostcode.split(' ')[0].toUpperCase();
    final trabajosActivos = await FirebaseFirestore.instance
        .collection('trabajos')
        .where('estado', isNotEqualTo: 'finalizado')
        .get();

    List<String> empleadosCerca = [];
    for (var doc in trabajosActivos.docs) {
      String pc = doc.data()['codigo_postal'] ?? "";
      if (pc.toUpperCase().startsWith(sectorNuevo)) {
        List<dynamic> ids = doc.data()['empleados_ids'] ?? [];
        for (var id in ids) {
          var uDoc = await FirebaseFirestore.instance.collection('usuarios').doc(id.toString()).get();
          String nombre = uDoc.data()?['nombre'] ?? "Alguien";
          if (!empleadosCerca.contains(nombre)) empleadosCerca.add(nombre);
        }
      }
    }
    if (empleadosCerca.isNotEmpty && mounted) {
      _mostrarAlertaLogistica(empleadosCerca, sectorNuevo);
    }
  }

  void _mostrarAlertaLogistica(List<String> nombres, String sector) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.near_me, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text("LOGÍSTICA: ${nombres.join(', ')} están trabajando en $sector.")),
          ],
        ),
        backgroundColor: Colors.orange[800],
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: "OK", textColor: Colors.white, onPressed: () {}),
      ),
    );
  }

  void _calculateTotal(String value) {
    String sanitized = value.replaceAll(',', '.');
    setState(() {
      _totalAmount = double.tryParse(sanitized) ?? 0.0;
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedStartDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Color(0xFF4A148C))),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedStartDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    bool isEditing = widget.job != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? "Editar Proyecto" : "Nuevo Proyecto"),
        backgroundColor: const Color(0xFF4A148C),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle("Información Principal"),
              
              // --- BUSCADOR INTELIGENTE DE CLIENTES ---
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Autocomplete<Cliente>(
                  initialValue: TextEditingValue(text: _clientController.text),
                  optionsBuilder: (TextEditingValue textEditingValue) {
                    if (textEditingValue.text.isEmpty) return const Iterable<Cliente>.empty();
                    return _clientesExistentes.where((Cliente cliente) {
                      return cliente.nombre.toLowerCase().contains(textEditingValue.text.toLowerCase());
                    });
                  },
                  displayStringForOption: (Cliente option) => option.nombre,
                  onSelected: (Cliente selection) {
                    _clientController.text = selection.nombre;
                    _autocompletarDatosCliente(selection);
                  },
                  fieldViewBuilder: (BuildContext context, TextEditingController fieldTextEditingController, FocusNode fieldFocusNode, VoidCallback onFieldSubmitted) {
                    // Mantener sincronizado el controlador del campo con _clientController si no selecciona de la lista
                    fieldTextEditingController.addListener(() { _clientController.text = fieldTextEditingController.text; });
                    return TextFormField(
                      controller: fieldTextEditingController,
                      focusNode: fieldFocusNode,
                      decoration: const InputDecoration(
                        labelText: "Nombre del Cliente (Buscá o escribí nuevo)", 
                        prefixIcon: Icon(Icons.person_search, size: 20), 
                        border: OutlineInputBorder(),
                        helperText: "Empezá a escribir para ver sugerencias"
                      ),
                    );
                  },
                ),
              ),
              // ---------------------------------------------

              // NUEVO CAMPO: Título del Trabajo
              _buildTextField(_jobTitleController, "Título del Trabajo (Ej: Arreglo de Techo, Pintura)", Icons.label),
              _buildTextField(_contactController, "Teléfono / Contacto", Icons.phone, onlyNumbers: true),
              
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionTitle("Ubicaciones / Casas"),
                  if (_locationControllers.length < 3)
                    TextButton.icon(
                      onPressed: () => _addLocationField(),
                      icon: const Icon(Icons.add_location_alt, color: Colors.green),
                      label: const Text("Añadir Casa", style: TextStyle(color: Colors.green)),
                    ),
                ],
              ),

              ..._locationControllers.asMap().entries.map((entry) {
                int index = entry.key;
                var controllers = entry.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.purple.shade100)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Ubicación #${index + 1}", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4A148C))),
                            if (_locationControllers.length > 1)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _removeLocationField(index),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildTextField(controllers['address']!, "Dirección Casa ${index + 1}", Icons.home),
                        TextFormField(
                          controller: controllers['postcode']!,
                          decoration: const InputDecoration(labelText: "Postcode", prefixIcon: Icon(Icons.map), border: OutlineInputBorder()),
                          onChanged: (val) => _verificarEmpleadosCerca(val),
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(controllers['brief']!, "Brief específico para esta casa", Icons.edit_note, maxLines: 2),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 10),
              _buildTextField(_mapsController, "Link Google Maps Principal", Icons.public),
              _buildTextField(_durationController, "Duración estimada", Icons.timer),
              
              const Text("Fecha de Inicio", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _selectDate(context),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(4)),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 20, color: Color(0xFF4A148C)),
                      const SizedBox(width: 10),
                      Text(
                        _selectedStartDate == null ? "Click para elegir fecha" : DateFormat('dd/MM/yyyy').format(_selectedStartDate!),
                        style: TextStyle(color: _selectedStartDate == null ? Colors.grey[600] : Colors.black),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                initialValue: _selectedStatus,
                items: ['pendiente', 'en progreso', 'finalizado'].map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase()))).toList(),
                onChanged: (val) => setState(() => _selectedStatus = val!),
                decoration: const InputDecoration(labelText: "Estado Inicial", border: OutlineInputBorder()),
              ),
              
              const SizedBox(height: 20),
              _buildSectionTitle("Cotización del Trabajo"),
              TextFormField(
                controller: _netAmountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*'))],
                decoration: const InputDecoration(labelText: "Monto Total Proyecto (£)", prefixText: "£ ", border: OutlineInputBorder()),
                onChanged: _calculateTotal,
              ),
              
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A148C), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: _submitJob,
                  child: Text(isEditing ? "GUARDAR CAMBIOS" : "CREAR PROYECTO", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {int maxLines = 1, bool onlyNumbers = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: onlyNumbers ? TextInputType.number : TextInputType.text,
        inputFormatters: [if (onlyNumbers) FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20), border: const OutlineInputBorder()),
      ),
    );
  }

  void _submitJob() async {
    if (!_formKey.currentState!.validate()) return;

    String nombreFinal = _clientController.text.trim().isEmpty ? "Sin Nombre" : _clientController.text.trim();
    String tituloFinal = _jobTitleController.text.trim().isEmpty ? "Trabajo General" : _jobTitleController.text.trim(); // Validación de título
    
    List<Map<String, dynamic>> ubicacionesData = _locationControllers.map((c) => {
      'direccion': c['address']!.text.trim(),
      'codigo_postal': c['postcode']!.text.trim().toUpperCase(),
      'brief': c['brief']!.text.trim(),
      'foto_antes': "",
      'foto_despues': "",
      'firma': "",
    }).toList();

    final data = {
      'cliente_nombre': nombreFinal,
      'trabajo_titulo': tituloFinal, // NUEVO CAMPO A FIRESTORE
      'contacto': _contactController.text.trim(),
      'direccion': _locationControllers[0]['address']!.text.trim(),
      'codigo_postal': _locationControllers[0]['postcode']!.text.trim().toUpperCase(),
      'google_maps_link': _mapsController.text.trim(),
      'duracion_estimada': _durationController.text.trim(),
      'brief': _locationControllers[0]['brief']!.text.trim(),
      'estado': _selectedStatus,
      'monto_total': _totalAmount,
      'fecha_inicio': _selectedStartDate != null ? Timestamp.fromDate(_selectedStartDate!) : null,
      'ubicaciones': ubicacionesData,
      'es_multisitio': ubicacionesData.length > 1,
    };

    try {
      if (widget.job != null) {
        await FirebaseFirestore.instance.collection('trabajos').doc(widget.job!.id).update(data);
      } else {
        data['fecha'] = Timestamp.now();
        data['empleados_ids'] = [];
        await FirestoreService().addJob(data);
        
        // Verifica si el cliente ya existe antes de crearlo duplicado
        bool clienteExiste = _clientesExistentes.any((c) => c.nombre.toLowerCase() == nombreFinal.toLowerCase());
        if (!clienteExiste) {
          await FirestoreService().addClient({
            'nombre': nombreFinal,
            'telefono': _contactController.text.trim(),
            'direccion': _locationControllers[0]['address']!.text.trim(),
            'postcode': _locationControllers[0]['postcode']!.text.trim().toUpperCase(),
          });
        }
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8.0), child: Text(title, style: const TextStyle(color: Color(0xFF4A148C), fontWeight: FontWeight.bold, fontSize: 16)));
  }
}
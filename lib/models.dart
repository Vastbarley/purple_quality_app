import 'package:cloud_firestore/cloud_firestore.dart';

// ==========================================
// MODELO JOB (Gestión de Proyectos)
// ==========================================
class Job {
  final String id;
  final String clientName;
  final String jobTitle; // NUEVO: Título del trabajo
  final String status;
  final DateTime date;
  final String address;
  final String postcode;
  final String mapsLink;
  final String duration;       
  final double totalAmount;    
  final List<String> empleadosIds; 
  final String brief; 
  final DateTime? startDate;
  final Map<String, dynamic>? workOrderData;
  final String? completionNotes;
  final List<dynamic> pagosSemanales;
  final List<dynamic> desgloseMateriales; 
  final List<dynamic> registroHoras; 

  final String billingType;          
  final double materialCosts;       
  final Map<String, double> employeeHours; 

  final List<dynamic> gastosCliente; 
  final List<dynamic> gastosPQ;
  
  final List<String> fotosAntes;     
  final List<String> fotosDespues;
  final List<String> fotosEvidencia; 
  final List<String> videosEvidencia;
  final String timesheetImageUrl;   
  
  final String? briefArchivoUrl;
  final String? briefArchivoNombre;

  final List<dynamic> ubicaciones; 

  Job({
    required this.id, 
    required this.clientName, 
    this.jobTitle = 'Trabajo General', // Valor por defecto
    required this.status, 
    required this.date,
    required this.gastosCliente,
    required this.gastosPQ,
    required this.address, 
    required this.postcode,
    required this.completionNotes, 
    required this.mapsLink,
    required this.duration, 
    required this.totalAmount, 
    required this.empleadosIds,
    required this.brief, 
    required this.billingType,
    required this.materialCosts,
    required this.employeeHours,
    required this.fotosAntes,
    required this.fotosDespues,
    required this.fotosEvidencia,
    required this.videosEvidencia,
    required this.timesheetImageUrl,
    required this.workOrderData,
    required this.pagosSemanales,
    this.desgloseMateriales = const [],
    this.registroHoras = const [], 
    this.briefArchivoUrl,
    this.briefArchivoNombre,
    this.startDate, 
    this.ubicaciones = const [], 
  });

  // ==========================================
  // GETTERS (Control de Margen y Alertas)
  // ==========================================

  double get costeAcumulado {
    double totalPagos = 0.0;
    for (var pago in pagosSemanales) {
      totalPagos += (pago['monto'] ?? 0.0).toDouble();
    }
    double totalMateriales = 0.0;
    for (var mat in desgloseMateriales) {
      totalMateriales += (mat['precio'] ?? 0.0).toDouble();
    }
    return totalPagos + totalMateriales;
  }

  double get margenActualLibras => totalAmount - costeAcumulado;
  double get margenActualPorcentaje => totalAmount > 0 ? (margenActualLibras / totalAmount) * 100 : 0.0;

  double get horasEstimadas {
    final match = RegExp(r'\d+(\.\d+)?').firstMatch(duration);
    return match != null ? double.parse(match.group(0)!) : 0.0; 
  }
  
  double get horasUsadas {
    double total = 0.0;
    for (var reg in registroHoras) {
      total += (reg['horas'] ?? 0.0).toDouble();
    }
    return total;
  }
  
  double get porcentajeHorasConsumidas {
    return horasEstimadas > 0 ? (horasUsadas / horasEstimadas) * 100 : 0.0;
  }

  bool get tieneMargenBajo => margenActualPorcentaje < 30.0; 
  bool get excedeHoras => porcentajeHorasConsumidas >= 80.0; 
  bool get isEnRiesgo => tieneMargenBajo || excedeHoras;

  Job copyWith({
    String? jobTitle, // NUEVO
    double? totalAmount, 
    String? status, 
    String? brief, 
    List<dynamic>? pagosSemanales, 
    List<dynamic>? ubicaciones, 
    List<dynamic>? desgloseMateriales,
    List<dynamic>? registroHoras, 
  }) {
    return Job(
      id: id,
      clientName: clientName,
      jobTitle: jobTitle ?? this.jobTitle, // NUEVO
      status: status ?? this.status,
      date: date,
      address: address,
      postcode: postcode,
      gastosCliente: gastosCliente,
      gastosPQ: gastosPQ,
      completionNotes: completionNotes,
      mapsLink: mapsLink,
      duration: duration,
      totalAmount: totalAmount ?? this.totalAmount,
      empleadosIds: empleadosIds,
      brief: brief ?? this.brief,
      billingType: billingType,
      materialCosts: materialCosts,
      employeeHours: employeeHours,
      fotosAntes: fotosAntes,
      fotosDespues: fotosDespues,
      fotosEvidencia: fotosEvidencia,
      videosEvidencia: videosEvidencia,
      timesheetImageUrl: timesheetImageUrl,
      workOrderData: workOrderData,
      briefArchivoUrl: briefArchivoUrl,
      briefArchivoNombre: briefArchivoNombre,
      pagosSemanales: pagosSemanales ?? this.pagosSemanales,
      desgloseMateriales: desgloseMateriales ?? this.desgloseMateriales,
      registroHoras: registroHoras ?? this.registroHoras, 
      startDate: startDate,
      ubicaciones: ubicaciones ?? this.ubicaciones,
    );
  }

  factory Job.fromFirestore(Map<String, dynamic> data, String id) {
    return Job(
      id: id,
      clientName: data['cliente_nombre'] ?? 'Sin nombre',
      jobTitle: data['trabajo_titulo'] ?? 'Trabajo General', // NUEVO
      status: data['estado'] == 'completado' ? 'finalizado' : (data['estado'] ?? 'pendiente'),
      date: (data['fecha'] is Timestamp) ? (data['fecha'] as Timestamp).toDate() : DateTime.now(),
      address: data['direccion'] ?? '',
      pagosSemanales: data['pagos_semanales'] ?? [],
      desgloseMateriales: data['desglose_materiales'] ?? [],
      registroHoras: data['registro_horas'] ?? [], 
      workOrderData: data['work_order_data'] as Map<String, dynamic>?,
      postcode: data['codigo_postal'] ?? '',
      mapsLink: data['google_maps_link'] ?? '',
      gastosCliente: data['gastos_cliente'] ?? [],
      gastosPQ: data['gastos_pq'] ?? [],
      duration: data['duracion_estimada'] ?? 'No definida',
      totalAmount: (data['monto_total'] ?? 0.0).toDouble(),
      empleadosIds: List<String>.from(data['empleados_ids'] ?? []),
      brief: data['brief'] ?? 'Sin instrucciones específicas',
      billingType: data['tipo_cobro'] ?? 'cotizacion',
      completionNotes: data['notas_finalizacion'] ?? "",
      materialCosts: (data['costo_materiales'] ?? 0.0).toDouble(),
      employeeHours: Map<String, double>.from(data['horas_empleados'] ?? {}),
      fotosAntes: List<String>.from(data['fotos_antes'] ?? []),
      fotosDespues: List<String>.from(data['fotos_despues'] ?? []),
      fotosEvidencia: List<String>.from(data['fotos_evidencia'] ?? []),
      videosEvidencia: List<String>.from(data['videos_evidencia'] ?? []),
      timesheetImageUrl: data['foto_timesheet'] ?? '',
      briefArchivoUrl: data['brief_archivo_url'],
      briefArchivoNombre: data['brief_archivo_nombre'],
      startDate: data['fecha_inicio'] != null ? (data['fecha_inicio'] as Timestamp).toDate() : null,
      ubicaciones: data['ubicaciones'] ?? [], 
    );
  }
}

// ==========================================
// MODELO TODO (List to do)
// ==========================================
class TodoItem {
  final String id;
  final String task;
  final bool isDone;
  final DateTime createdAt;

  TodoItem({
    required this.id,
    required this.task,
    this.isDone = false,
    required this.createdAt,
  });

  factory TodoItem.fromFirestore(Map<String, dynamic> data, String id) {
    return TodoItem(
      id: id,
      task: data['task'] ?? '',
      isDone: data['isDone'] ?? false,
      createdAt: (data['createdAt'] is Timestamp) 
          ? (data['createdAt'] as Timestamp).toDate() 
          : DateTime.now(),
    );
  }
}

// ==========================================
// MODELO PROSPECTO (Sin confirmar)
// ==========================================
class Prospect {
  final String id;
  final String contactName;
  final String description;
  final String status; 
  final DateTime date;

  Prospect({
    required this.id,
    required this.contactName,
    required this.description,
    this.status = 'contactado',
    required this.date,
  });

  factory Prospect.fromFirestore(Map<String, dynamic> data, String id) {
    return Prospect(
      id: id,
      contactName: data['contactName'] ?? 'Sin nombre',
      description: data['description'] ?? '',
      status: data['status'] ?? 'contactado',
      date: (data['date'] is Timestamp) 
          ? (data['date'] as Timestamp).toDate() 
          : DateTime.now(),
    );
  }
}

// ==========================================
// MODELO EMPLOYEE
// ==========================================
class Employee {
  final String id;
  final String nombre;
  final String contacto; 
  final bool estaLibre;  
  final String especialidad;
  final double hourlyRate;
  final Map<String, dynamic> availability; 

  Employee({
    required this.id, 
    required this.nombre, 
    required this.contacto,
    required this.estaLibre, 
    required this.especialidad,
    required this.availability,
    required this.hourlyRate
  });

  factory Employee.fromFirestore(Map<String, dynamic> data, String id) {
    return Employee(
      id: id,
      nombre: data['nombre'] ?? 'Sin nombre',
      contacto: data['contacto'] ?? '', 
      estaLibre: data['esta_libre'] ?? false,
      hourlyRate: (data['tarifa_hora'] ?? 15.0).toDouble(),
      especialidad: data['especialidad'] ?? 'General',
      availability: Map<String, dynamic>.from(data['disponibilidad'] ?? {}),
    );
  }
}

// ==========================================
// MODELO FACTURA
// ==========================================
class Factura {
  final String id;
  final String facturaNro;
  final String clienteId; 
  final DateTime fechaEmision;
  final DateTime fechaVencimiento;
  final double montoTotal;
  final String estadoPago;
  final String paymentMethod;
  final bool isPaid;

  Factura({
    required this.id, 
    required this.facturaNro, 
    required this.clienteId, 
    required this.fechaEmision, 
    required this.fechaVencimiento, 
    required this.montoTotal, 
    required this.estadoPago, 
    required this.paymentMethod, 
    required this.isPaid
  });

  factory Factura.fromFirestore(Map<String, dynamic> data, String id) {
    return Factura(
      id: id,
      facturaNro: data['factura_nro'] ?? '',
      clienteId: data['cliente_id'] ?? '',
      fechaEmision: (data['fecha_emision'] is Timestamp) ? (data['fecha_emision'] as Timestamp).toDate() : DateTime.now(),
      fechaVencimiento: (data['fecha_vencimiento'] is Timestamp) ? (data['fecha_vencimiento'] as Timestamp).toDate() : DateTime.now(),
      montoTotal: (data['monto_total'] ?? 0.0).toDouble(),
      estadoPago: data['estado_pago'] ?? 'pendiente',
      paymentMethod: data['metodo_pago'] ?? 'transferencia',
      isPaid: data['is_paid'] ?? false,
    );
  }
}

// ==========================================
// MODELO CLIENTE
// ==========================================
class Cliente {
  final String id;
  final String nombre;
  final String telefono;
  final String email;
  final String direccion;
  final String postcode;

  Cliente({
    required this.id, 
    required this.nombre, 
    required this.telefono, 
    required this.email, 
    required this.direccion, 
    required this.postcode
  });

  factory Cliente.fromFirestore(Map<String, dynamic> data, String id) {
    return Cliente(
      id: id,
      nombre: data['nombre']?.toString() ?? 'Sin nombre',
      telefono: data['telefono']?.toString() ?? '',
      email: data['email']?.toString() ?? '',
      direccion: data['direccion']?.toString() ?? '',
      postcode: data['postcode']?.toString() ?? '',
    );
  }
}

// ==========================================
// MODELO REWORK
// ==========================================
class Rework {
  final String id;
  final String jobId;
  final String clientName;
  final String jobTitle;
  final String technicianName;
  final double technicianHours;
  final double materialCosts;
  final double reworkHours;
  final double budget;
  final String details;
  final DateTime date;

  Rework({
    required this.id,
    required this.jobId,
    required this.clientName,
    required this.jobTitle,
    required this.technicianName,
    required this.technicianHours,
    required this.materialCosts,
    required this.reworkHours,
    required this.budget,
    required this.details,
    required this.date,
  });

  factory Rework.fromFirestore(Map<String, dynamic> data, String id) {
    return Rework(
      id: id,
      jobId: data['job_id'] ?? '',
      clientName: data['cliente_nombre'] ?? '',
      jobTitle: data['trabajo_titulo'] ?? '',
      technicianName: data['tecnico_nombre'] ?? '',
      technicianHours: (data['horas_tecnico'] ?? 0.0).toDouble(),
      materialCosts: (data['costos_materiales'] ?? 0.0).toDouble(),
      reworkHours: (data['horas_retrabajo'] ?? 0.0).toDouble(),
      budget: (data['presupuesto'] ?? 0.0).toDouble(),
      details: data['detalles'] ?? '',
      date: (data['fecha'] as Timestamp).toDate(),
    );
  }
}
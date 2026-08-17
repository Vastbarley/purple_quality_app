import 'package:cloud_firestore/cloud_firestore.dart';
import '../models.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ==========================================
  // SECCIÓN: USUARIOS Y ROLES
  // ==========================================

  Future<void> createUserProfile(String uid, Map<String, dynamic> data) async {
    await _db.collection('usuarios').doc(uid).set(data);
  }

  Stream<String> getUserRole(String uid) {
    return _db.collection('usuarios').doc(uid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return doc.data()!['rol'] ?? 'empleado';
      }
      return 'empleado';
    });
  }

  /// Trae a TODOS los usuarios registrados (Admin, Empleados y Manuales)
  Stream<List<Map<String, dynamic>>> getRegisteredEmployees() {
    return _db.collection('usuarios')
        .snapshots() 
        .map((snap) => snap.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'nombre': data['nombre'] ?? 'Sin nombre',
            'email': data['email'] ?? '',
            'rol': data['rol'] ?? 'empleado',
            'tarifa_hora': data['tarifa_hora'] ?? 13.0,
          };
        }).toList());
  }

  // --- AGREGADO: Edición y Eliminación de Usuarios ---
  Future<void> updateUser(String id, Map<String, dynamic> data) async {
    await _db.collection('usuarios').doc(id).update(data);
  }

  Future<void> deleteUser(String id) async {
    await _db.collection('usuarios').doc(id).delete();
  }

  // ==========================================
  // SECCIÓN: TRABAJOS (Proyectos)
  // ==========================================

  Stream<List<Job>> getRecentJobs() {
    return _db.collection('trabajos')
      .orderBy('fecha', descending: true)
      .limit(20) 
      .snapshots()
      .map((snap) => snap.docs.map((doc) => Job.fromFirestore(doc.data(), doc.id)).toList());
  }

  Stream<List<Job>> getJobsByEmployee(String employeeUid) {
    return _db.collection('trabajos')
      .where('empleados_ids', arrayContains: employeeUid) 
      .orderBy('fecha', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map((doc) => Job.fromFirestore(doc.data(), doc.id)).toList());
  }

  Future<void> addJob(Map<String, dynamic> data) async => await _db.collection('trabajos').add(data);

  Future<void> deleteJob(String jobId) async {
    await _db.collection('trabajos').doc(jobId).delete();
  }

  Future<void> updateSingleField(String jobId, String fieldName, dynamic value) async {
    await _db.collection('trabajos').doc(jobId).update({fieldName: value});
  }

  Future<void> updateJobBriefFile(String jobId, String fileUrl, String fileName) async {
    await _db.collection('trabajos').doc(jobId).update({
      'brief_archivo_url': fileUrl,
      'brief_archivo_nombre': fileName,
      'brief': 'Archivo: $fileName', 
    });
  }

  /// TERMINADO: Finaliza el trabajo, guarda GASTOS PERSISTENTES y crea factura
  Future<void> finalizeJob({
    required String jobId, 
    required Map<String, double> hours, 
    required double materials,
    required List<dynamic> desgloseGastos, // NUEVO: Para que no se borren
    required List<String> employeeIds,
    required String fotoAntes,     
    required String fotoDespues,  
    required String fotoFirma,
    required double montoFinalFactura, 
    required String clienteNombre,     
    List<String> facturas = const [], 
    List<String> videosEvidencia = const [], 
    String completionNotes = "", 
  }) async {
    WriteBatch batch = _db.batch();

    // Lógica de comisión (10%)
    double montoSinVat = montoFinalFactura / 1.20;
    double margenNeto = montoSinVat - materials;
    double comisionValeria = margenNeto > 0 ? margenNeto * 0.10 : 0.0;

    // 1. Actualizar el estado del Trabajo con los GASTOS finales
    batch.update(_db.collection('trabajos').doc(jobId), {
      'estado': 'finalizado',
      'status': 'finalizado', // Sincronización de campos
      'horas_empleados': hours, 
      'costo_materiales': materials,
      'desglose_materiales': desgloseGastos, // GUARDADO DEFINITIVO
      'monto_final_iva_incluido': montoFinalFactura,
      'ganancia_valeria': double.parse(comisionValeria.toStringAsFixed(2)),
      'foto_antes': fotoAntes,     
      'foto_despues': fotoDespues, 
      'videos_evidencia': videosEvidencia, 
      'foto_timesheet': fotoFirma,
      'fotos_facturas': facturas, 
      'notas_finalizacion': completionNotes,
      'fecha_finalizacion': FieldValue.serverTimestamp(),
    });

    // 2. Crear/Actualizar Factura vinculada
    batch.set(_db.collection('facturas').doc(jobId), {
      'cliente_id': clienteNombre,
      'monto_total': montoFinalFactura,
      'fecha_emision': FieldValue.serverTimestamp(),
      'estado_pago': 'pendiente',
      'factura_nro': "INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}",
      'job_id': jobId,
      'is_paid': false,
    }, SetOptions(merge: true));

    // 3. Actualizar historial de empleados
    for (var id in employeeIds) {
      batch.set(_db.collection('empleados').doc(id), {
        'historial_trabajos': FieldValue.arrayUnion([jobId]), 
      }, SetOptions(merge: true));
    }
    
    await batch.commit();
  }

  Future<void> updateJobStatus(String jobId, String newStatus, List<String> employeeIds) async {
    WriteBatch batch = _db.batch();
    batch.update(_db.collection('trabajos').doc(jobId), {
      'estado': newStatus,
      'status': newStatus // Mantener consistencia
    });
    
    if (newStatus == 'finalizado') {
      for (var id in employeeIds) {
        batch.set(_db.collection('empleados').doc(id), {
          'historial_trabajos': FieldValue.arrayUnion([jobId]),
        }, SetOptions(merge: true));
      }
    }
    await batch.commit();
  }

  // ==========================================
  // SECCIÓN: FINANZAS
  // ==========================================

  Future<void> saveOrUpdateInvoice(String jobId, Map<String, dynamic> invoiceData) async {
    await _db.collection('facturas').doc(jobId).set({
      ...invoiceData,
      'job_id': jobId,
      'last_updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<List<Factura>> getInvoices() {
    return _db.collection('facturas')
      .orderBy('fecha_emision', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map((doc) => Factura.fromFirestore(doc.data(), doc.id)).toList());
  }

  Future<void> addFactura(Map<String, dynamic> data) async => await _db.collection('facturas').add(data);
  Future<void> updateFactura(String id, Map<String, dynamic> data) async => await _db.collection('facturas').doc(id).update(data);
  Future<void> deleteFactura(String id) async => await _db.collection('facturas').doc(id).delete();

  // ==========================================
  // SECCIÓN: CLIENTES Y PERSONAL
  // ==========================================

  Stream<List<Cliente>> getClients() {
    return _db.collection('clientes').orderBy('nombre').snapshots().map(
      (snap) => snap.docs.map((doc) => Cliente.fromFirestore(doc.data(), doc.id)).toList()
    );
  }

  Future<void> addClient(Map<String, dynamic> data) async => await _db.collection('clientes').add(data);
  Future<void> updateClient(String id, Map<String, dynamic> data) async => await _db.collection('clientes').doc(id).update(data);
  Future<void> deleteClient(String id) async => await _db.collection('clientes').doc(id).delete();

  Stream<List<Employee>> getEmployees() {
    return _db.collection('empleados').orderBy('nombre').snapshots().map(
      (snap) => snap.docs.map((doc) => Employee.fromFirestore(doc.data(), doc.id)).toList()
    );
  }

  Stream<List<Employee>> getAssignedEmployees(List<String> ids) {
    if (ids.isEmpty) return Stream.value([]);
    return _db.collection('usuarios').where(FieldPath.documentId, whereIn: ids).snapshots().map((snap) {
      return snap.docs.map((doc) {
        final data = doc.data();
        return Employee(
          id: doc.id,
          nombre: data['nombre'] ?? data['email']?.split('@')[0] ?? 'Sin nombre',
          contacto: data['contacto'] ?? '',
          estaLibre: true,
          especialidad: data['especialidad'] ?? 'General',
          hourlyRate: (data['tarifa_hora'] ?? 13.0).toDouble(),
          availability: {},
        );
      }).toList();
    });
  }

  // ==========================================
  // SECCIÓN: VISITAS, AGENDA Y CALENDARIO
  // ==========================================

  Stream<List<Map<String, dynamic>>> getVisitas() {
    return _db.collection('visitas').orderBy('fecha', descending: true).snapshots().map(
      (snap) => snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList()
    );
  }

  Future<void> addVisita(Map<String, dynamic> data) async {
    // Aseguramos que se guarde con el nombre de campo 'fecha' para consistencia con el calendario
    await _db.collection('visitas').add({
      ...data, 
      'fecha_creacion': FieldValue.serverTimestamp(), 
      'estado': data['estado'] ?? 'Pendiente'
    });
  }

  // --- ACTUALIZADO: CRUD Agenda ---
  Future<void> updateVisita(String id, Map<String, dynamic> data) async {
    await _db.collection('visitas').doc(id).update(data);
  }

  Future<void> deleteVisita(String id) async {
    await _db.collection('visitas').doc(id).delete();
  }

  Stream<Map<DateTime, List<dynamic>>> getCalendarEvents() {
    return _db.collection('trabajos').snapshots().map((snapshot) {
      Map<DateTime, List<dynamic>> data = {};
      for (var doc in snapshot.docs) {
        final job = doc.data();
        if (job['fecha'] != null) {
          DateTime date = (job['fecha'] as Timestamp).toDate();
          DateTime day = DateTime(date.year, date.month, date.day);
          if (data[day] == null) data[day] = [];
          data[day]!.add(job);
        }
      }
      return data;
    });
  }


 // SECCIÓN: RETRABAJO (REWORK)
Stream<List<Rework>> getReworks() {
  return _db.collection('retrabajos').orderBy('fecha', descending: true).snapshots().map(
    (snap) => snap.docs.map((doc) => Rework.fromFirestore(doc.data(), doc.id)).toList()
  );
}

Future<void> addRework(Map<String, dynamic> data) async => await _db.collection('retrabajos').add(data);
Future<void> updateRework(String id, Map<String, dynamic> data) async => await _db.collection('retrabajos').doc(id).update(data);
Future<void> deleteRework(String id) async => await _db.collection('retrabajos').doc(id).delete();

}
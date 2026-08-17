import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  // ==========================================
  // 1. SUBIDA DE FOTOS Y VIDEOS (CÁMARA/GALERÍA)
  // ==========================================

  /// Permite capturar o seleccionar múltiples medios y los sube a una carpeta por Proyecto.
  Future<List<String>> uploadMultipleMedia({
    required String jobId, 
    required bool fromCamera, 
    required bool isVideo
  }) async {
    List<String> downloadUrls = [];
    List<XFile> pickedFiles = [];

    try {
      if (isVideo) {
        // Captura o selección de video
        final XFile? video = await _picker.pickVideo(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
          maxDuration: const Duration(minutes: 3), // Límite sugerido para optimizar carga
        );
        if (video != null) pickedFiles.add(video);
      } else {
        // Captura de foto simple o selección múltiple de galería
        if (fromCamera) {
          final XFile? photo = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
          if (photo != null) pickedFiles.add(photo);
        } else {
          pickedFiles = await _picker.pickMultiImage(imageQuality: 85);
        }
      }

      // Proceso de subida a Firebase Storage
      for (var file in pickedFiles) {
        String fileName = '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
        // Carpeta organizada por ID de trabajo
        Reference ref = _storage.ref().child('trabajos/$jobId/$fileName');
        
        UploadTask uploadTask = ref.putFile(File(file.path));
        TaskSnapshot snapshot = await uploadTask;
        String url = await snapshot.ref.getDownloadURL();
        downloadUrls.add(url);
      }
    } catch (e) {
      print("Error en uploadMedia: $e");
    }
    return downloadUrls;
  }

  // ==========================================
  // 2. SUBIDA DE DOCUMENTOS (WORD / PDF)
  // ==========================================

  /// Permite seleccionar un archivo del dispositivo para el Brief.
  Future<Map<String, String>?> uploadBriefFile(String jobId) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'], // Restringido a documentos
      );

      if (result != null && result.files.single.path != null) {
        File file = File(result.files.single.path!);
        String fileName = result.files.single.name;
        
        Reference ref = _storage.ref().child('briefs/$jobId/$fileName');
        await ref.putFile(file);
        String url = await ref.getDownloadURL();

        return {
          "url": url,
          "name": fileName,
        };
      }
    } catch (e) {
      print("Error subiendo archivo de brief: $e");
    }
    return null;
  }

  // ==========================================
  // 3. SUBIDA DE FIRMA (BYTES)
  // ==========================================

  /// Específicamente para la firma del cliente al finalizar.
  Future<String?> uploadSignature(String jobId, dynamic signatureBytes) async {
    try {
      Reference ref = _storage.ref().child('firmas/$jobId.png');
      UploadTask uploadTask = ref.putData(signatureBytes); // putData para bytes directos
      TaskSnapshot snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      print("Error subiendo firma: $e");
      return null;
    }
  }
}
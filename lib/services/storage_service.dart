import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  /// Sube múltiples medios detectando automáticamente si es PC o Teléfono
  Future<List<String>> uploadMultipleMedia({
    required String jobId, 
    required bool isVideo
  }) async {
    List<String> downloadUrls = [];
    List<XFile> pickedFiles = [];

    // Detectamos si es una plataforma móvil (Android/iOS) para habilitar cámara
    bool isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);

    try {
      if (isMobile) {
        // LÓGICA TELÉFONO: Permite usar la cámara directamente
        if (isVideo) {
          final XFile? video = await _picker.pickVideo(source: ImageSource.camera);
          if (video != null) pickedFiles.add(video);
        } else {
          // Permite seleccionar varias fotos de la galería
          pickedFiles = await _picker.pickMultiImage(imageQuality: 85);
        }
      } else {
        // LÓGICA PC: Abre el explorador de archivos del sistema
        FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: isVideo ? FileType.video : FileType.image,
          allowMultiple: true,
        );
        if (result != null) {
          pickedFiles = result.paths.map((path) => XFile(path!)).toList();
        }
      }

      // Proceso de subida a Firebase Storage
      for (var file in pickedFiles) {
        String ext = isVideo ? 'mp4' : 'jpg';
        String fileName = '${isVideo ? "video" : "foto"}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        Reference ref = _storage.ref().child('trabajos/$jobId/$fileName');
        
        await ref.putFile(File(file.path));
        downloadUrls.add(await ref.getDownloadURL());
      }
    } catch (e) {
      print("Error en StorageService: $e");
    }
    return downloadUrls;
  }

  /// Método para subir PDF/Word del Brief con confirmación de nombre
  Future<Map<String, String>?> uploadBriefFile(String jobId) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
      );

      if (result != null && result.files.single.path != null) {
        File file = File(result.files.single.path!);
        String fileName = result.files.single.name;
        
        Reference ref = _storage.ref().child('briefs/$jobId/$fileName');
        await ref.putFile(file);
        String url = await ref.getDownloadURL();

        return {
          "url": url, 
          "name": fileName
        };
      }
    } catch (e) {
      print("Error subiendo brief: $e");
    }
    return null;
  }
}
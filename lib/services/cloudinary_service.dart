import 'dart:io';

import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:path/path.dart' as p;

import '../config/app_constants.dart';
import '../widgets/selector_imagen.dart';

/// Compresión de imágenes en el cliente y subida a Cloudinary (RF04, RNF02)
class CloudinaryService {
  static const String _cloudName = 'ltg6anp0';
  static const String _uploadPreset = 'favores_preset';

  late final CloudinaryPublic _cloudinary;

  CloudinaryService() {
    _cloudinary = CloudinaryPublic(_cloudName, _uploadPreset, cache: false);
  }

  /// Comprime a JPG antes de subir (RNF02).
  Future<File> comprimirImagen(File file) async {
    try {
      final tempDir = await path_provider.getTemporaryDirectory();
      final targetPath = p.join(
        tempDir.path,
        'compressed_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      final XFile? comprimida = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        quality: 70,
        minWidth: 1024,
        minHeight: 1024,
        format: CompressFormat.jpeg,
      );
      return comprimida != null ? File(comprimida.path) : file;
    } catch (e) {
      debugPrint('Error comprimiendo imagen: $e');
      return file;
    }
  }

  Future<String> _subirArchivo(File archivo, String folder) async {
    final bytes = await archivo.length();
    if (bytes <= 0) throw Exception('La imagen está vacía.');
    final comprimida = await comprimirImagen(archivo);
    if (await comprimida.length() > AppConstants.maxFotoSizeMB * 1024 * 1024) {
      throw Exception(
        'La foto pesa más de ${AppConstants.maxFotoSizeMB} MB. Elige otra.',
      );
    }
    try {
      final r = await _cloudinary.uploadFile(
        CloudinaryFile.fromFile(
          comprimida.path,
          resourceType: CloudinaryResourceType.Image,
          folder: folder,
        ),
      );
      if (r.secureUrl.isEmpty) throw Exception('URL vacía');
      return r.secureUrl;
    } catch (e) {
      debugPrint('Error subiendo imagen a Cloudinary ($folder): $e');
      throw Exception(
        'No se pudo subir la foto. Revisa tu conexión e intenta de nuevo.',
      );
    }
  }

  /// Devuelve la URL a guardar: `lib:clave` para la biblioteca o la URL
  /// segura de Cloudinary para archivos del celular.
  Future<String> subirSeleccion(
    ImagenSeleccionada imagen, {
    String folder = 'favores_fotos',
  }) async {
    if (imagen.esBiblioteca) return imagen.lib!;
    return _subirArchivo(imagen.archivo!, folder);
  }

  /// RF04: hasta 3 imágenes por favor.
  Future<List<String>> subirImagenesFavores(
    List<ImagenSeleccionada> imagenes,
  ) async {
    if (imagenes.length > AppConstants.maxFotosFavor) {
      throw Exception('Solo se permiten máximo 3 fotos por favor.');
    }
    final urls = <String>[];
    for (final img in imagenes) {
      urls.add(await subirSeleccion(img, folder: 'favores_fotos'));
    }
    return urls;
  }

  /// Compatibilidad: sube un archivo y devuelve null si falla.
  Future<String?> subirImagenObjeto(
    File imagen, {
    String folder = 'objetos_fotos',
  }) async {
    try {
      return await _subirArchivo(imagen, folder);
    } catch (_) {
      return null;
    }
  }
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/favor_model.dart';
import '../widgets/selector_imagen.dart';
import 'cloudinary_service.dart';

/// Lectura del perfil y persistencia de la foto de usuario.
class PerfilService {
  PerfilService({
    FirebaseFirestore? firestore,
    CloudinaryService? cloudinaryService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _cloudinaryService = cloudinaryService ?? CloudinaryService();

  final FirebaseFirestore _firestore;
  final CloudinaryService _cloudinaryService;

  DocumentReference<Map<String, dynamic>> _perfilRef(String uid) =>
      _firestore.collection('usuarios').doc(uid);

  /// RF15: los contadores y el promedio se leen ya calculados.
  Stream<Map<String, dynamic>?> observarPerfil(String uid) {
    return _perfilRef(uid).snapshots().map((s) => s.data());
  }

  Future<String> guardarFotoPerfil({
    required String uid,
    required ImagenSeleccionada imagen,
  }) async {
    final url = await _cloudinaryService.subirSeleccion(
      imagen,
      folder: 'usuarios_fotos',
    );
    await _perfilRef(uid).update({'fotoPerfil': url});
    return url;
  }

  Future<void> actualizarDatosPersonales({
    required String uid,
    required String programa,
    required int semestre,
    required String telefono,
  }) async {
    final programaLimpio = programa.trim();
    final telefonoLimpio = telefono.trim();

    if (programaLimpio.isEmpty || programaLimpio.length > 120) {
      throw ArgumentError('Escribe un programa válido.');
    }
    if (semestre < 1 || semestre > 20) {
      throw ArgumentError('Selecciona un semestre válido.');
    }
    if (telefonoLimpio.length > 30) {
      throw ArgumentError('El teléfono no puede superar 30 caracteres.');
    }

    await _perfilRef(uid).update({
      'programa': programaLimpio,
      'semestre': semestre,
      'telefono': telefonoLimpio,
      'phone_number': telefonoLimpio,
    });
  }

  Future<List<FavorModel>> cargarFavores(String uid) async {
    final resultados = await Future.wait([
      _firestore.collection('favores').where('idAutor', isEqualTo: uid).get(),
      _firestore
          .collection('favores')
          .where('idAyudante', isEqualTo: uid)
          .get(),
    ]);

    final documentos = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final resultado in resultados) {
      for (final documento in resultado.docs) {
        documentos[documento.id] = documento;
      }
    }

    final favores =
        documentos.values
            .map(
              (documento) => FavorModel.fromMap(documento.data(), documento.id),
            )
            .toList()
          ..sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));

    return favores;
  }
}

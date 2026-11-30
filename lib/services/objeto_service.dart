import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/app_constants.dart';
import '../models/objeto_model.dart';
import '../widgets/selector_imagen.dart';
import 'chat_service.dart';
import 'cloudinary_service.dart';
import 'estadisticas.dart';
import 'notificacion_service.dart';

/// Ciclo de vida de objetos perdidos/encontrados (RF07, RF10–RF13).
class ObjetoService {
  ObjetoService({
    FirebaseFirestore? firestore,
    CloudinaryService? cloudinaryService,
    String? Function()? usuarioActualId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _cloudinaryService = cloudinaryService ?? CloudinaryService(),
       _usuarioActualId =
           usuarioActualId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  final FirebaseFirestore _firestore;
  final CloudinaryService _cloudinaryService;
  final String? Function() _usuarioActualId;
  late final ChatService _chatService = ChatService(firestore: _firestore);
  final _notif = NotificacionService.instancia;

  CollectionReference<Map<String, dynamic>> get _objetosCol =>
      _firestore.collection('objetos');
  CollectionReference<Map<String, dynamic>> get _usuariosCol =>
      _firestore.collection('usuarios');

  String _uidActual() {
    final uid = _usuarioActualId();
    if (uid == null || uid.isEmpty) throw Exception('Debes iniciar sesión.');
    return uid;
  }

  /// RF10: publicar objeto. "Encontrado" exige imagen; "perdido" la tiene opcional.
  Future<ObjetoModel> publicarObjeto({
    required String idDueno,
    required String nombreDueno,
    required String titulo,
    required String descripcion,
    required String tipo,
    String etiquetaColor = '',
    required String lugarCampus,
    String dondeQuedo = '',
    File? imagenArchivo,
    ImagenSeleccionada? imagen,
  }) async {
    if (idDueno.isEmpty || _usuarioActualId() != idDueno) {
      throw Exception('Debes iniciar sesión para publicar un reporte.');
    }
    final tipoN = tipo.toLowerCase().trim();
    final seleccion =
        imagen ?? (imagenArchivo != null ? ImagenSeleccionada.archivo(imagenArchivo) : null);
    if (tipoN == 'encontrado' && seleccion == null) {
      throw ArgumentError('Agrega una foto del objeto que encontraste.');
    }
    var urlFoto = '';
    if (seleccion != null) {
      urlFoto = await _cloudinaryService.subirSeleccion(
        seleccion,
        folder: 'objetos_fotos',
      );
    }

    final docRef = _objetosCol.doc();
    final objeto = ObjetoModel(
      id: docRef.id,
      idDueno: idDueno,
      nombreDueno: nombreDueno,
      titulo: titulo.trim(),
      descripcion: descripcion.trim(),
      tipo: tipoN,
      // RF10: etiqueta roja si es perdido, verde si es encontrado.
      etiquetaColor: tipoN == 'perdido' ? 'rojo' : 'verde',
      lugarCampus: lugarCampus,
      dondeQuedo: dondeQuedo,
      urlFoto: urlFoto,
      estadoActual: EstadoObjeto.publicado.valor,
      fechaReporte: DateTime.now(),
      soloLectura: false,
    );
    await docRef.set({
      ...objeto.toMap(),
      'fechaReporte': FieldValue.serverTimestamp(),
    });
    try {
      await _usuariosCol.doc(idDueno).update({
        'puntos': FieldValue.increment(AppConstants.puntosPublicar),
      });
    } catch (_) {}
    return objeto;
  }

  Stream<List<ObjetoModel>> obtenerObjetosStream() {
    return _objetosCol
        .orderBy('fechaReporte', descending: true)
        .snapshots()
        .map(
          (s) => s.docs
              .map((d) => ObjetoModel.fromMap(d.data(), d.id))
              // Registros incompletos no se muestran: sin dueño no se pueden
              // reclamar ni confirmar.
              .where((o) => o.titulo.trim().isNotEmpty && o.idDueno.isNotEmpty)
              .toList(),
        );
  }

  Stream<ObjetoModel?> observarObjeto(String id) {
    return _objetosCol.doc(id).snapshots().map(
      (d) => d.data() == null ? null : ObjetoModel.fromMap(d.data()!, d.id),
    );
  }

  Future<void> eliminarObjeto(String idObjeto) async {
    final uid = _uidActual();
    final documento = _objetosCol.doc(idObjeto);
    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(documento);
      final datos = snapshot.data();
      if (datos == null) return;
      final objeto = ObjetoModel.fromMap(datos, snapshot.id);
      if (!objeto.puedeEliminar(uid)) {
        throw Exception('Solo puedes borrar tus reportes publicados.');
      }
      // Borrar el reporte descuenta los puntos que dio publicarlo.
      final perfilRef = _usuariosCol.doc(uid);
      final perfil = await tx.get(perfilRef);
      if (perfil.data() != null) {
        tx.update(perfilRef, revertirPublicacion(perfil.data()!, esFavor: false));
      }
      tx.delete(documento);
    });
  }

  Future<ObjetoModel?> obtenerObjetoPorId(String id) async {
    final doc = await _objetosCol.doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return ObjetoModel.fromMap(doc.data()!, doc.id);
  }

  /// RF11: "Yo tengo el objeto" / "Es mío" con foto de prueba obligatoria.
  /// Pasa a Pendiente (bloquea a otros) y envía mensaje automático con la foto.
  /// Devuelve el id de la sala de chat creada.
  Future<String> reclamarObjeto({
    required String idObjeto,
    required String idReclamante,
    required String nombreReclamante,
    File? fotoPrueba,
    ImagenSeleccionada? prueba,
    String? mensajeAdicional,
  }) async {
    if (_uidActual() != idReclamante) {
      throw Exception('Debes iniciar sesión con tu cuenta.');
    }
    final seleccion =
        prueba ?? (fotoPrueba != null ? ImagenSeleccionada.archivo(fotoPrueba) : null);
    if (seleccion == null) {
      throw Exception('Adjunta una foto como prueba para continuar.');
    }
    final urlPrueba = await _cloudinaryService.subirSeleccion(
      seleccion,
      folder: 'objetos_pruebas',
    );

    late ObjetoModel objeto;
    await _firestore.runTransaction((tx) async {
      final docRef = _objetosCol.doc(idObjeto);
      final snapshot = await tx.get(docRef);
      if (!snapshot.exists || snapshot.data() == null) {
        throw Exception('El reporte ya no existe.');
      }
      objeto = ObjetoModel.fromMap(snapshot.data()!, snapshot.id);
      if (objeto.idDueno == idReclamante) {
        throw Exception('No puedes reclamar tu propia publicación.');
      }
      if (!objeto.esPublicado) {
        throw Exception(
          'Alguien más ya está en proceso con este objeto (${objeto.estadoActual}).',
        );
      }
      tx.update(docRef, {
        'estadoActual': EstadoObjeto.pendiente.valor,
        'idReclamante': idReclamante,
        'nombreReclamante': nombreReclamante,
        'fotoPruebaUrl': urlPrueba,
        'fechaActualizacion': FieldValue.serverTimestamp(),
      });
    });

    final chat = await _chatService.obtenerOCrearChat1a1(
      idReferencia: idObjeto,
      tipoReferencia: 'objeto',
      tituloReferencia: objeto.titulo,
      usuarioAId: objeto.idDueno,
      usuarioANombre: objeto.nombreDueno,
      usuarioBId: idReclamante,
      usuarioBNombre: nombreReclamante,
      origen: 'reclamo',
    );
    final accion = objeto.esPerdido ? 'dice que encontró' : 'dice que es dueño de';
    final extra = (mensajeAdicional ?? '').trim();
    await _chatService.enviarMensaje(
      chatId: chat.id,
      idEmisor: idReclamante,
      nombreEmisor: nombreReclamante,
      texto: '📸 $nombreReclamante $accion «${objeto.titulo}».'
          '${extra.isEmpty ? '' : '\n«$extra»'}\nRevisa la foto de prueba y confirma si coincide.',
      urlFoto: urlPrueba,
      esSistema: true,
      notificar: false,
    );
    await _notif.enviar(
      idDestinatario: objeto.idDueno,
      titulo: objeto.esPerdido
          ? '🔎 ¡Alguien encontró tu objeto!'
          : '🙋 Alguien dice que es dueño del objeto',
      mensaje: '$nombreReclamante envió una foto de prueba de «${objeto.titulo}». Confírmala.',
      tipo: 'objeto',
      idReferencia: idObjeto,
    );
    return chat.id;
  }

  /// RF12: el autor del reporte confirma (esMio) o rechaza la coincidencia.
  Future<void> confirmarCoincidencia(String idObjeto, {required bool coincide}) async {
    final uid = _uidActual();
    late ObjetoModel objeto;
    await _firestore.runTransaction((tx) async {
      final ref = _objetosCol.doc(idObjeto);
      final snap = await tx.get(ref);
      if (snap.data() == null) throw Exception('El reporte ya no existe.');
      objeto = ObjetoModel.fromMap(snap.data()!, snap.id);
      if (objeto.idDueno != uid) {
        throw Exception('Solo quien publicó el reporte puede confirmar.');
      }
      final nuevo = coincide ? EstadoObjeto.confirmado : EstadoObjeto.publicado;
      if (!objeto.validarCambioEstado(nuevo.valor, esRechazo: !coincide)) {
        throw Exception('No se puede pasar de ${objeto.estadoActual} a ${nuevo.valor}.');
      }
      tx.update(ref, {
        'estadoActual': nuevo.valor,
        'fechaActualizacion': FieldValue.serverTimestamp(),
        if (!coincide) ...{
          'idReclamante': null,
          'nombreReclamante': null,
          'fotoPruebaUrl': null,
        },
      });
    });
    final reclamante = objeto.idReclamante ?? '';
    if (!coincide) {
      // Solo se cierra la conversación con quien reclamó, no las demás.
      await _chatService.cerrarChatDeReferencia(
        idReferencia: idObjeto,
        tipoReferencia: 'objeto',
        conUsuario: reclamante,
      );
    }
    await _notif.enviar(
      idDestinatario: reclamante,
      titulo: coincide ? '✅ ¡Coincidencia confirmada!' : '❌ La foto no coincidió',
      mensaje: coincide
          ? 'Coordinen la entrega de «${objeto.titulo}» por el chat.'
          : 'El reporte «${objeto.titulo}» volvió a estar publicado.',
      tipo: 'objeto',
      idReferencia: idObjeto,
    );
  }

  /// RF12: "Me entregaron el objeto" (Entregado) o "No entregado" (Publicado).
  Future<void> registrarEntrega(String idObjeto, {required bool entregado}) async {
    final uid = _uidActual();
    late ObjetoModel objeto;
    final cambios = <String, CambioEstadisticas>{};
    await _firestore.runTransaction((tx) async {
      final ref = _objetosCol.doc(idObjeto);
      final snap = await tx.get(ref);
      if (snap.data() == null) throw Exception('El reporte ya no existe.');
      objeto = ObjetoModel.fromMap(snap.data()!, snap.id);
      if (objeto.idDueno != uid) {
        throw Exception('Solo quien publicó el reporte puede registrar la entrega.');
      }
      final nuevo = entregado ? EstadoObjeto.entregado : EstadoObjeto.publicado;
      if (!objeto.validarCambioEstado(nuevo.valor, esRechazo: !entregado)) {
        throw Exception('Primero confirma la coincidencia del objeto.');
      }
      // RF14: quien devolvió el objeto suma objetosDevueltos.
      final devolvio = objeto.esPerdido ? (objeto.idReclamante ?? '') : objeto.idDueno;
      DocumentSnapshot<Map<String, dynamic>>? perfil;
      if (entregado && devolvio.isNotEmpty) {
        perfil = await tx.get(_usuariosCol.doc(devolvio));
      }
      tx.update(ref, {
        'estadoActual': nuevo.valor,
        'fechaActualizacion': FieldValue.serverTimestamp(),
        'soloLectura': entregado,
        if (!entregado) ...{
          'idReclamante': null,
          'nombreReclamante': null,
          'fotoPruebaUrl': null,
        },
      });
      if (perfil != null && perfil.data() != null) {
        final c = calcularEstadisticas(
          perfil.data()!,
          objetosDevueltos: 1,
          puntos: AppConstants.puntosObjetoDevuelto,
        );
        cambios[devolvio] = c;
        tx.update(perfil.reference, c.actualizacion);
      }
    });
    final reclamante = objeto.idReclamante ?? '';
    // Entregado: el caso termina y se cierran todas sus salas.
    // No entregado: solo se cierra la sala con quien reclamó.
    await _chatService.cerrarChatDeReferencia(
      idReferencia: idObjeto,
      tipoReferencia: 'objeto',
      conUsuario: entregado ? null : reclamante,
    );
    await _notif.enviar(
      idDestinatario: reclamante,
      titulo: entregado ? '🎉 Entrega completada' : 'Entrega cancelada',
      mensaje: entregado
          ? '«${objeto.titulo}» quedó entregado. ¡Gracias por ayudar a la comunidad!'
          : 'La entrega de «${objeto.titulo}» no se realizó y el reporte se reabrió.',
      tipo: 'objeto',
      idReferencia: idObjeto,
    );
    for (final e in cambios.entries) {
      await _notif.enviar(
        idDestinatario: e.key,
        titulo: '⭐ +${AppConstants.puntosObjetoDevuelto} puntos',
        mensaje: 'Sumaste un objeto devuelto.',
        tipo: 'insignia',
        idReferencia: e.key,
      );
      await _notif.enviarInsignias(e.key, e.value.insigniasNuevas);
    }
  }

  /// Compatibilidad con la pantalla de chat anterior.
  Future<void> cambiarEstadoObjeto({
    required String idObjeto,
    required String nuevoEstadoStr,
    required String idUsuarioAccion,
    bool esRechazo = false,
  }) async {
    final actual = await obtenerObjetoPorId(idObjeto);
    if (actual == null) throw Exception('El objeto especificado no existe.');
    if (nuevoEstadoStr == 'Confirmado') {
      return confirmarCoincidencia(idObjeto, coincide: true);
    }
    if (nuevoEstadoStr == 'Entregado') {
      return registrarEntrega(idObjeto, entregado: true);
    }
    if (nuevoEstadoStr == 'Publicado' && esRechazo) {
      return actual.esPendiente
          ? confirmarCoincidencia(idObjeto, coincide: false)
          : registrarEntrega(idObjeto, entregado: false);
    }
    throw StateError(
      'No se puede cambiar el reporte de "${actual.estadoActual}" a "$nuevoEstadoStr".',
    );
  }
}

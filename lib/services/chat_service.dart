import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/chat_model.dart';
import '../models/mensaje_model.dart';
import 'notificacion_service.dart';

/// Chat en tiempo real 1-a-1 (RF07) y solicitudes de chat.
class ChatService {
  ChatService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  final _notif = NotificacionService.instancia;

  CollectionReference<Map<String, dynamic>> get _chatsCol =>
      _firestore.collection('chats');
  CollectionReference<Map<String, dynamic>> get _solicitudesCol =>
      _firestore.collection('solicitudesChat');

  String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw Exception('Debes iniciar sesión.');
    return uid;
  }

  Future<String> miNombre() async {
    final uid = _uid;
    try {
      final d = await _firestore.collection('usuarios').doc(uid).get();
      final n = (d.data()?['nombre'] ?? d.data()?['display_name']) as String?;
      if (n != null && n.trim().isNotEmpty) return n.trim();
    } catch (_) {}
    final u = FirebaseAuth.instance.currentUser;
    return u?.displayName ?? u?.email?.split('@').first ?? 'Estudiante USC';
  }

  /// Busca una sala abierta para la misma referencia y los mismos dos
  /// participantes; si no existe, la crea.
  Future<ChatModel> obtenerOCrearChat1a1({
    required String idReferencia,
    required String tipoReferencia,
    required String tituloReferencia,
    required String usuarioAId,
    required String usuarioANombre,
    required String usuarioBId,
    required String usuarioBNombre,
    String origen = 'solicitud',
    bool reutilizarCerrada = false,
  }) async {
    final uid = _uid;
    if (![usuarioAId, usuarioBId].contains(uid)) {
      throw Exception('Debes participar en el chat para abrirlo.');
    }
    if (usuarioAId == usuarioBId) {
      throw Exception('No puedes chatear contigo mismo.');
    }
    final query = await _chatsCol
        .where('participantes', arrayContains: uid)
        .get();
    for (final doc in query.docs) {
      final chat = ChatModel.fromMap(doc.data(), doc.id);
      if (chat.idReferencia == idReferencia &&
          chat.tipoReferencia == tipoReferencia &&
          chat.participantes.contains(usuarioAId) &&
          chat.participantes.contains(usuarioBId) &&
          (reutilizarCerrada || !chat.soloLectura)) {
        if (chat.soloLectura && !reutilizarCerrada) continue;
        return chat;
      }
    }

    final nuevoDoc = _chatsCol.doc();
    final chat = ChatModel(
      id: nuevoDoc.id,
      idReferencia: idReferencia,
      tituloReferencia: tituloReferencia,
      participantes: [usuarioAId, usuarioBId],
      nombresParticipantes: {
        usuarioAId: usuarioANombre,
        usuarioBId: usuarioBNombre,
      },
      soloLectura: false,
      tipoReferencia: tipoReferencia,
      ultimoMensaje: 'Chat iniciado',
      noLeidos: {usuarioAId: 0, usuarioBId: 0},
      origen: origen,
    );
    await nuevoDoc.set(chat.toMap());
    return chat;
  }

  /// Sala más reciente (abierta o cerrada) de una referencia con otra persona.
  Future<String?> salaDeReferencia({
    required String idReferencia,
    required String otroUid,
    String? origen,
  }) async {
    final uid = _uid;
    final query = await _chatsCol.where('participantes', arrayContains: uid).get();
    ChatModel? mejor;
    for (final doc in query.docs) {
      final c = ChatModel.fromMap(doc.data(), doc.id);
      if (c.idReferencia != idReferencia) continue;
      if (otroUid.isNotEmpty && !c.participantes.contains(otroUid)) continue;
      if (origen != null && c.origen != origen) continue;
      if (mejor == null ||
          (c.fechaUltimoMensaje ?? DateTime(2000)).isAfter(
            mejor.fechaUltimoMensaje ?? DateTime(2000),
          )) {
        mejor = c;
      }
    }
    return mejor?.id;
  }

  Stream<List<MensajeModel>> obtenerMensajesStream(String chatId) {
    return _chatsCol
        .doc(chatId)
        .collection('mensajes')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => MensajeModel.fromMap(d.data(), d.id)).toList(),
        );
  }

  Stream<ChatModel?> obtenerChatStream(String chatId) {
    return _chatsCol.doc(chatId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return ChatModel.fromMap(doc.data()!, doc.id);
    });
  }

  /// Todas las salas del usuario, la más reciente primero.
  Stream<List<ChatModel>> misChats(String uid) {
    return _chatsCol.where('participantes', arrayContains: uid).snapshots().map(
      (s) {
        final lista = s.docs.map((d) => ChatModel.fromMap(d.data(), d.id)).toList()
          ..sort(
            (a, b) => (b.fechaUltimoMensaje ?? DateTime(2000)).compareTo(
              a.fechaUltimoMensaje ?? DateTime(2000),
            ),
          );
        return lista;
      },
    );
  }

  Future<void> enviarMensaje({
    required String chatId,
    required String idEmisor,
    required String nombreEmisor,
    required String texto,
    String? urlFoto,
    bool esSistema = false,
    bool notificar = true,
  }) async {
    if (idEmisor != _uid) {
      throw Exception('Solo puedes enviar mensajes desde tu propia cuenta.');
    }
    final chatDoc = await _chatsCol.doc(chatId).get();
    if (!chatDoc.exists || chatDoc.data() == null) {
      throw Exception('La sala de chat no existe.');
    }
    final chat = ChatModel.fromMap(chatDoc.data()!, chatDoc.id);
    if (!chat.participantes.contains(idEmisor)) {
      throw Exception('Solo los participantes pueden escribir en este chat.');
    }
    if (chat.soloLectura) {
      throw Exception('El caso se cerró y el chat está en modo solo lectura.');
    }
    final otro = chat.otro(idEmisor);
    final limpio = texto.trim();
    final msgRef = _chatsCol.doc(chatId).collection('mensajes').doc();
    final batch = _firestore.batch();
    batch.set(msgRef, {
      'chatId': chatId,
      'idEmisor': idEmisor,
      'nombreEmisor': nombreEmisor,
      'texto': limpio,
      'urlFoto': urlFoto,
      'timestamp': FieldValue.serverTimestamp(),
      'esSistema': esSistema,
      'leido': false,
    });
    final resumen = urlFoto != null && urlFoto.isNotEmpty
        ? (limpio.isEmpty ? '📷 Foto' : '📷 $limpio')
        : limpio;
    batch.update(_chatsCol.doc(chatId), {
      'ultimoMensaje': resumen,
      'fechaUltimoMensaje': FieldValue.serverTimestamp(),
      if (otro.isNotEmpty) 'noLeidos.$otro': FieldValue.increment(1),
    });
    await batch.commit();

    if (notificar && otro.isNotEmpty) {
      await _notif.enviar(
        idDestinatario: otro,
        titulo: '💬 $nombreEmisor',
        mensaje: resumen.isEmpty ? 'Te envió un mensaje' : resumen,
        tipo: 'chat',
        idReferencia: chatId,
      );
    }
  }

  Future<void> marcarLeido(String chatId, String uid) async {
    try {
      await _chatsCol.doc(chatId).update({'noLeidos.$uid': 0});
    } catch (e) {
      debugPrint('No se pudo marcar el chat como leído: $e');
    }
  }

  /// Cierra (solo lectura) todas las salas de una referencia (RF07).
  Future<void> cerrarChatDeReferencia({
    required String idReferencia,
    required String tipoReferencia,
    String? conUsuario,
  }) async {
    try {
      final uid = _uid;
      final query = await _chatsCol
          .where('participantes', arrayContains: uid)
          .get();
      for (final doc in query.docs) {
        final d = doc.data();
        if (d['idReferencia'] == idReferencia &&
            d['tipoReferencia'] == tipoReferencia &&
            d['soloLectura'] != true &&
            (conUsuario == null ||
                conUsuario.isEmpty ||
                (d['participantes'] as List? ?? const []).contains(conUsuario))) {
          await doc.reference.update({'soloLectura': true});
        }
      }
    } catch (e) {
      debugPrint('Error cerrando chats de referencia: $e');
    }
  }

  // ======================= SOLICITUDES DE CHAT =======================

  Future<void> enviarSolicitud({
    required String tipoReferencia,
    required String idReferencia,
    required String tituloReferencia,
    required String idDestinatario,
    required String nombreDestinatario,
    required String mensaje,
  }) async {
    final uid = _uid;
    if (idDestinatario.isEmpty || idDestinatario == uid) {
      throw Exception('No puedes enviarte una solicitud a ti mismo.');
    }
    if (mensaje.trim().isEmpty) {
      throw Exception('Escribe un mensaje para tu solicitud.');
    }
    // Evitar solicitudes duplicadas pendientes.
    final previas = await _solicitudesCol
        .where('idSolicitante', isEqualTo: uid)
        .get();
    for (final d in previas.docs) {
      final s = SolicitudChatModel.fromMap(d.data(), d.id);
      if (s.idReferencia == idReferencia && s.idDestinatario == idDestinatario) {
        if (s.pendiente) {
          throw Exception('Ya enviaste una solicitud. Espera la respuesta.');
        }
        if (s.estado == 'Aceptada' && s.idChat.isNotEmpty) {
          throw Exception('Ya tienes un chat abierto con esta persona. Búscalo en Chats.');
        }
      }
    }
    final nombre = await miNombre();
    await _solicitudesCol.add({
      'idSolicitante': uid,
      'nombreSolicitante': nombre,
      'idDestinatario': idDestinatario,
      'nombreDestinatario': nombreDestinatario,
      'tipoReferencia': tipoReferencia,
      'idReferencia': idReferencia,
      'tituloReferencia': tituloReferencia,
      'mensaje': mensaje.trim(),
      'estado': 'Pendiente',
      'idChat': '',
      'fecha': FieldValue.serverTimestamp(),
    });
    await _notif.enviar(
      idDestinatario: idDestinatario,
      titulo: '✉️ Solicitud de chat de $nombre',
      mensaje: '«$tituloReferencia»: ${mensaje.trim()}',
      tipo: 'solicitud',
      idReferencia: idReferencia,
    );
  }

  Stream<List<SolicitudChatModel>> solicitudesRecibidas(String uid) =>
      _solicitudesCol.where('idDestinatario', isEqualTo: uid).snapshots().map(
        (s) => s.docs.map((d) => SolicitudChatModel.fromMap(d.data(), d.id)).toList()
          ..sort((a, b) => b.fecha.compareTo(a.fecha)),
      );

  Stream<List<SolicitudChatModel>> solicitudesEnviadas(String uid) =>
      _solicitudesCol.where('idSolicitante', isEqualTo: uid).snapshots().map(
        (s) => s.docs.map((d) => SolicitudChatModel.fromMap(d.data(), d.id)).toList()
          ..sort((a, b) => b.fecha.compareTo(a.fecha)),
      );

  /// Acepta o rechaza. Al aceptar crea la sala y devuelve su id.
  Future<String?> responderSolicitud(
    SolicitudChatModel s, {
    required bool aceptar,
  }) async {
    final uid = _uid;
    if (s.idDestinatario != uid) {
      throw Exception('Solo quien recibió la solicitud puede responderla.');
    }
    final nombre = await miNombre();
    if (!aceptar) {
      await _solicitudesCol.doc(s.id).update({'estado': 'Rechazada'});
      await _notif.enviar(
        idDestinatario: s.idSolicitante,
        titulo: 'Solicitud de chat rechazada',
        mensaje: '$nombre no aceptó chatear sobre «${s.tituloReferencia}».',
        tipo: 'solicitud',
        idReferencia: s.idReferencia,
      );
      return null;
    }
    final chat = await obtenerOCrearChat1a1(
      idReferencia: s.idReferencia,
      tipoReferencia: s.tipoReferencia,
      tituloReferencia: s.tituloReferencia,
      usuarioAId: uid,
      usuarioANombre: nombre,
      usuarioBId: s.idSolicitante,
      usuarioBNombre: s.nombreSolicitante,
      origen: 'solicitud',
    );
    await _solicitudesCol.doc(s.id).update({
      'estado': 'Aceptada',
      'idChat': chat.id,
    });
    await enviarMensaje(
      chatId: chat.id,
      idEmisor: uid,
      nombreEmisor: nombre,
      texto: '${s.nombreSolicitante} escribió: «${s.mensaje}»\n$nombre aceptó la solicitud. ¡Ya pueden chatear!',
      esSistema: true,
      notificar: false,
    );
    await _notif.enviar(
      idDestinatario: s.idSolicitante,
      titulo: '✅ $nombre aceptó tu solicitud',
      mensaje: 'Ya pueden chatear sobre «${s.tituloReferencia}».',
      tipo: 'chat',
      idReferencia: chat.id,
    );
    return chat.id;
  }
}

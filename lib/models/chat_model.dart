import 'package:cloud_firestore/cloud_firestore.dart';

/// Sala de chat 1-a-1 vinculada a un favor u objeto (RF07)
class ChatModel {
  const ChatModel({
    required this.id,
    required this.idReferencia,
    this.tituloReferencia = '',
    required this.participantes,
    this.nombresParticipantes = const {},
    this.soloLectura = false,
    required this.tipoReferencia,
    this.ultimoMensaje = '',
    this.fechaUltimoMensaje,
    this.noLeidos = const {},
    this.origen = '',
  });

  final String id;
  final String idReferencia;
  final String tituloReferencia;
  final List<String> participantes;
  final Map<String, String> nombresParticipantes;
  final bool soloLectura;
  final String tipoReferencia; // 'objeto' | 'favor'
  final String ultimoMensaje;
  final DateTime? fechaUltimoMensaje;
  final Map<String, int> noLeidos;
  final String origen; // 'favor' | 'reclamo' | 'solicitud'

  String otro(String uid) =>
      participantes.firstWhere((p) => p != uid, orElse: () => '');

  String nombreDe(String uid) {
    final n = nombresParticipantes[uid]?.trim() ?? '';
    return n.isEmpty ? 'Estudiante USC' : n;
  }

  int noLeidosDe(String uid) => noLeidos[uid] ?? 0;

  Map<String, dynamic> toMap() {
    return {
      'idReferencia': idReferencia,
      'tituloReferencia': tituloReferencia,
      'participantes': participantes,
      'nombresParticipantes': nombresParticipantes,
      'soloLectura': soloLectura,
      'tipoReferencia': tipoReferencia,
      'ultimoMensaje': ultimoMensaje,
      'fechaUltimoMensaje': fechaUltimoMensaje != null
          ? Timestamp.fromDate(fechaUltimoMensaje!)
          : FieldValue.serverTimestamp(),
      'noLeidos': noLeidos,
      'origen': origen,
    };
  }

  factory ChatModel.fromMap(Map<String, dynamic> map, String id) {
    final participantes = <String>[];
    final raw = map['participantes'];
    if (raw is List) {
      for (final p in raw) {
        if (p is DocumentReference) {
          participantes.add(p.id);
        } else if (p is String) {
          participantes.add(p.split('/').last);
        }
      }
    }
    final nombres = <String, String>{};
    if (map['nombresParticipantes'] is Map) {
      (map['nombresParticipantes'] as Map).forEach(
        (k, v) => nombres[k.toString()] = v.toString(),
      );
    }
    final noLeidos = <String, int>{};
    if (map['noLeidos'] is Map) {
      (map['noLeidos'] as Map).forEach(
        (k, v) => noLeidos[k.toString()] = (v as num?)?.toInt() ?? 0,
      );
    }
    final f = map['fechaUltimoMensaje'];
    return ChatModel(
      id: id,
      idReferencia: map['idReferencia'] as String? ?? '',
      tituloReferencia: map['tituloReferencia'] as String? ?? '',
      participantes: participantes,
      nombresParticipantes: nombres,
      soloLectura: map['soloLectura'] as bool? ?? false,
      tipoReferencia: map['tipoReferencia'] as String? ?? 'objeto',
      ultimoMensaje: map['ultimoMensaje'] as String? ?? '',
      fechaUltimoMensaje: f is Timestamp ? f.toDate() : null,
      noLeidos: noLeidos,
      origen: map['origen'] as String? ?? '',
    );
  }
}

/// Solicitud para empezar un chat con el autor de una publicación.
class SolicitudChatModel {
  const SolicitudChatModel({
    required this.id,
    required this.idSolicitante,
    required this.nombreSolicitante,
    required this.idDestinatario,
    required this.nombreDestinatario,
    required this.tipoReferencia,
    required this.idReferencia,
    required this.tituloReferencia,
    required this.mensaje,
    required this.estado,
    required this.fecha,
    this.idChat = '',
  });

  final String id;
  final String idSolicitante;
  final String nombreSolicitante;
  final String idDestinatario;
  final String nombreDestinatario;
  final String tipoReferencia;
  final String idReferencia;
  final String tituloReferencia;
  final String mensaje;
  final String estado; // Pendiente | Aceptada | Rechazada
  final DateTime fecha;
  final String idChat;

  bool get pendiente => estado == 'Pendiente';

  factory SolicitudChatModel.fromMap(Map<String, dynamic> m, String id) {
    final f = m['fecha'];
    return SolicitudChatModel(
      id: id,
      idSolicitante: m['idSolicitante'] as String? ?? '',
      nombreSolicitante: m['nombreSolicitante'] as String? ?? '',
      idDestinatario: m['idDestinatario'] as String? ?? '',
      nombreDestinatario: m['nombreDestinatario'] as String? ?? '',
      tipoReferencia: m['tipoReferencia'] as String? ?? 'objeto',
      idReferencia: m['idReferencia'] as String? ?? '',
      tituloReferencia: m['tituloReferencia'] as String? ?? '',
      mensaje: m['mensaje'] as String? ?? '',
      estado: m['estado'] as String? ?? 'Pendiente',
      fecha: f is Timestamp ? f.toDate() : DateTime.now(),
      idChat: m['idChat'] as String? ?? '',
    );
  }
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'gamificacion_service.dart';

/// Notificación dentro de la app (RF06, RF11, RF14, RF16).
class NotificacionModel {
  NotificacionModel({
    required this.id,
    required this.idDestinatario,
    required this.titulo,
    required this.mensaje,
    required this.tipo,
    required this.idReferencia,
    required this.leida,
    required this.fecha,
  });

  final String id;
  final String idDestinatario;
  final String titulo;
  final String mensaje;

  /// favor | objeto | chat | solicitud | insignia
  final String tipo;
  final String idReferencia;
  final bool leida;
  final DateTime fecha;

  factory NotificacionModel.fromMap(Map<String, dynamic> m, String id) {
    final f = m['fecha'];
    return NotificacionModel(
      id: id,
      idDestinatario: m['idDestinatario'] as String? ?? '',
      titulo: m['titulo'] as String? ?? '',
      mensaje: m['mensaje'] as String? ?? '',
      tipo: m['tipo'] as String? ?? 'favor',
      idReferencia: m['idReferencia'] as String? ?? '',
      leida: m['leida'] as bool? ?? false,
      fecha: f is Timestamp ? f.toDate() : DateTime.now(),
    );
  }
}

class NotificacionService {
  NotificacionService._();
  static final NotificacionService instancia = NotificacionService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final _local = FlutterLocalNotificationsPlugin();
  bool _localLista = false;

  /// Callback para abrir la pantalla correspondiente al tocar una notificación.
  void Function(String tipo, String idReferencia)? alTocar;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('notificaciones');

  Future<void> inicializarLocal() async {
    if (_localLista) return;
    try {
      const android = AndroidInitializationSettings('@drawable/ic_notificacion');
      const ios = DarwinInitializationSettings();
      await _local.initialize(
        const InitializationSettings(android: android, iOS: ios),
        onDidReceiveNotificationResponse: (r) {
          final p = r.payload ?? '';
          final partes = p.split('|');
          if (partes.length == 2) alTocar?.call(partes[0], partes[1]);
        },
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      _localLista = true;
    } catch (e) {
      debugPrint('No se pudieron iniciar las notificaciones locales: $e');
    }
  }

  Future<void> mostrarLocal(NotificacionModel n) async {
    if (!_localLista) return;
    try {
      await _local.show(
        n.id.hashCode & 0x7fffffff,
        n.titulo,
        n.mensaje,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'favores_usc',
            'Favores USC',
            channelDescription: 'Favores, objetos, chats y premios',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: '${n.tipo}|${n.idReferencia}',
      );
    } catch (e) {
      debugPrint('No se pudo mostrar la notificación: $e');
    }
  }

  /// Envía una notificación a otro usuario. Nunca rompe el flujo principal.
  Future<void> enviar({
    required String idDestinatario,
    required String titulo,
    required String mensaje,
    required String tipo,
    required String idReferencia,
  }) async {
    if (idDestinatario.isEmpty) return;
    try {
      final yo = FirebaseAuth.instance.currentUser?.uid;
      await _col.add({
        'idDestinatario': idDestinatario,
        'idEmisor': yo ?? '',
        'titulo': titulo,
        'mensaje': mensaje,
        'tipo': tipo,
        'idReferencia': idReferencia,
        'leida': false,
        'fecha': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('No se pudo enviar la notificación: $e');
    }
  }

  Future<void> enviarInsignias(String uid, List<String> codigos) async {
    for (final c in codigos) {
      final i = Gamificacion.insignia(c);
      if (i == null) continue;
      await enviar(
        idDestinatario: uid,
        titulo: '🏅 ¡Nueva insignia: ${i.nombre}!',
        mensaje: i.descripcion,
        tipo: 'insignia',
        idReferencia: uid,
      );
    }
  }

  Stream<List<NotificacionModel>> misNotificaciones(String uid) {
    return _col
        .where('idDestinatario', isEqualTo: uid)
        .limit(100)
        .snapshots()
        .map((s) {
          final lista = s.docs
              .map((d) => NotificacionModel.fromMap(d.data(), d.id))
              .toList()
            ..sort((a, b) => b.fecha.compareTo(a.fecha));
          return lista;
        });
  }

  Future<void> marcarLeida(String id) =>
      _col.doc(id).update({'leida': true}).catchError((_) {});

  Future<void> marcarTodasLeidas(String uid) async {
    final s = await _col
        .where('idDestinatario', isEqualTo: uid)
        .where('leida', isEqualTo: false)
        .get();
    final batch = _db.batch();
    for (final d in s.docs) {
      batch.update(d.reference, {'leida': true});
    }
    await batch.commit();
  }

  // ---- Escucha global para avisos en el sistema mientras la app vive ----
  StreamSubscription? _sub;
  final Set<String> _vistas = {};
  bool _primeraCarga = true;

  void escuchar(String uid) {
    _sub?.cancel();
    _vistas.clear();
    _primeraCarga = true;
    _sub = misNotificaciones(uid).listen((lista) {
      for (final n in lista) {
        if (_vistas.contains(n.id)) continue;
        _vistas.add(n.id);
        // En la primera carga solo avisamos las no leídas de los últimos 2 min.
        final reciente =
            DateTime.now().difference(n.fecha) < const Duration(minutes: 2);
        if (!n.leida && (!_primeraCarga || reciente)) mostrarLocal(n);
      }
      _primeraCarga = false;
    }, onError: (e) => debugPrint('Error notificaciones: $e'));
  }

  void detener() {
    _sub?.cancel();
    _sub = null;
  }
}

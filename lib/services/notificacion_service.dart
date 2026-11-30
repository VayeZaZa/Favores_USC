import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'gamificacion_service.dart';
import 'push_service.dart';
import '../utils/filtro_avisos.dart';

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

class NotificacionService with WidgetsBindingObserver {
  NotificacionService._();
  static final NotificacionService instancia = NotificacionService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final _local = FlutterLocalNotificationsPlugin();
  bool _localLista = false;

  /// Callback para abrir la pantalla correspondiente al tocar una notificación.
  void Function(String tipo, String idReferencia)? _alTocar;
  DestinoPush? _aperturaPendiente;
  final _filtro = FiltroAvisos(DateTime.now());
  String? _uid;

  set alTocar(void Function(String tipo, String idReferencia)? callback) {
    _alTocar = callback;
    final pendiente = _aperturaPendiente;
    if (callback != null && pendiente != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => abrirPush(pendiente));
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sin envío por servidor, este listener es quien avisa en segundo plano.
    if (!PushService.servidorActivo) return;
    _filtro.cambiarVisibilidad(
      state == AppLifecycleState.resumed,
      DateTime.now(),
    );
  }

  void abrirPush(DestinoPush destino) {
    if (FirebaseAuth.instance.currentUser?.uid != destino.uid) return;
    if (_alTocar == null) {
      _aperturaPendiente = destino;
      return;
    }
    _aperturaPendiente = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (FirebaseAuth.instance.currentUser?.uid == destino.uid) {
        _alTocar?.call(destino.tipo, destino.referencia);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void recibirPush(RemoteMessage mensaje) {
    final destino = DestinoPush.leer(mensaje.data);
    if (destino == null ||
        destino.uid != _uid ||
        !_filtro.aceptar(destino.id, mensaje.sentTime ?? DateTime.now())) {
      return;
    }
    mostrarLocal(
      NotificacionModel(
        id: destino.id,
        idDestinatario: destino.uid,
        titulo: mensaje.notification?.title ?? 'Favores USC',
        mensaje: mensaje.notification?.body ?? '',
        tipo: destino.tipo,
        idReferencia: destino.referencia,
        leida: false,
        fecha: DateTime.now(),
      ),
    );
  }

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('notificaciones');

  Future<void> inicializarLocal() async {
    if (_localLista || kIsWeb) return;
    try {
      const android = AndroidInitializationSettings(
        '@drawable/ic_notificacion',
      );
      const ios = DarwinInitializationSettings();
      await _local.initialize(
        const InitializationSettings(android: android, iOS: ios),
        onDidReceiveNotificationResponse: (r) {
          final p = r.payload ?? '';
          final partes = p.split('|');
          if (partes.length == 2) _alTocar?.call(partes[0], partes[1]);
        },
      );
      WidgetsBinding.instance.addObserver(this);
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              'favores_usc',
              'Favores USC',
              description: 'Favores, objetos, chats y premios',
              importance: Importance.high,
            ),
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
    if (!_localLista || _uid != n.idDestinatario) return;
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
      final doc = await _col.add({
        'idDestinatario': idDestinatario,
        'idEmisor': yo ?? '',
        'titulo': titulo,
        'mensaje': mensaje,
        'tipo': tipo,
        'idReferencia': idReferencia,
        'leida': false,
        'fecha': FieldValue.serverTimestamp(),
      });
      // El servidor envía el push para que llegue aunque la app esté cerrada.
      unawaited(PushService.instancia.pedirEnvio(doc.id));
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
          final lista =
              s.docs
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

  void escuchar(String uid) {
    _uid = uid;
    PushService.instancia.activarSesion(uid);
    _sub?.cancel();
    _filtro.limpiar();
    _sub = misNotificaciones(uid).listen((lista) {
      for (final n in lista) {
        if (_uid != uid) continue;
        // El sistema presenta los push en segundo plano. No repetir al regresar
        // los documentos acumulados mientras Android suspendió el listener.
        if (_filtro.aceptar(n.id, n.fecha, leida: n.leida)) {
          mostrarLocal(n);
        }
      }
    }, onError: (e) => debugPrint('Error notificaciones: $e'));
  }

  void detener() {
    _uid = null;
    _alTocar = null;
    _aperturaPendiente = null;
    _filtro.limpiar();
    if (_localLista) _local.cancelAll();
    _sub?.cancel();
    _sub = null;
  }
}

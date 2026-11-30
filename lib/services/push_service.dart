import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../firebase_options.dart';

/// Android muestra el payload `notification` sin depender del listener Firestore.
/// No mostrar otra notificación aquí: duplicaría la que presenta el sistema.
@pragma('vm:entry-point')
Future<void> recibirPushEnSegundoPlano(RemoteMessage mensaje) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class DestinoPush {
  const DestinoPush(this.id, this.uid, this.tipo, this.referencia);
  final String id, uid, tipo, referencia;

  static DestinoPush? leer(Map<String, dynamic> datos) {
    final id = datos['idNotificacion'];
    final uid = datos['idDestinatario'];
    final tipo = datos['tipo'];
    final ref = datos['idReferencia'];
    if (id is! String ||
        id.isEmpty ||
        uid is! String ||
        uid.isEmpty ||
        ref is! String ||
        ref.isEmpty ||
        ref.contains('/') ||
        !['favor', 'objeto', 'chat', 'solicitud', 'insignia'].contains(tipo)) {
      return null;
    }
    return DestinoPush(id, uid, tipo as String, ref);
  }
}

class PushService {
  PushService._();
  static final instancia = PushService._();
  static bool get disponible =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool _iniciado = false;
  bool _cerrando = false;
  Future<void> _cola = Future.value();
  DocumentReference<Map<String, dynamic>>? _registro;

  Future<void> iniciar({
    required void Function(RemoteMessage) enPrimerPlano,
    required void Function(DestinoPush) alAbrir,
  }) async {
    if (!disponible || _iniciado) return;
    _iniciado = true;
    final messaging = FirebaseMessaging.instance;
    FirebaseMessaging.onMessage.listen(enPrimerPlano);
    FirebaseMessaging.onMessageOpenedApp.listen((mensaje) {
      final destino = DestinoPush.leer(mensaje.data);
      if (destino != null) alAbrir(destino);
    });
    messaging.onTokenRefresh.listen((_) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) _encolarRegistro(uid);
    });
    try {
      final inicial = await messaging.getInitialMessage();
      final destino = inicial == null ? null : DestinoPush.leer(inicial.data);
      if (destino != null) alAbrir(destino);
    } catch (_) {
      debugPrint('No se pudo recuperar la apertura desde una notificación.');
    }
  }

  void activarSesion(String uid) {
    if (!disponible) return;
    _cerrando = false;
    _encolarRegistro(uid);
  }

  void _encolarRegistro(String uid) {
    _cola = _cola.then((_) => _registrar(uid)).catchError((Object _) {
      // Nunca registrar tokens ni datos privados en los logs.
      debugPrint(
        'No se pudo registrar este dispositivo para notificaciones push.',
      );
    });
  }

  Future<void> _registrar(String uid) async {
    if (_cerrando || FirebaseAuth.instance.currentUser?.uid != uid) return;
    final messaging = FirebaseMessaging.instance;
    final permiso = await messaging.requestPermission();
    if (permiso.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await messaging.getToken();
    if (token == null ||
        _cerrando ||
        FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }
    final id = const Uuid().v5(Namespace.url.value, token);
    final registro = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .collection('dispositivosPush')
        .doc(id);
    await registro.set({
      'token': token,
      'plataforma': 'android',
      'actualizado': FieldValue.serverTimestamp(),
    });
    final anterior = _registro;
    _registro = registro;
    if (anterior != null && anterior.path != registro.path) {
      await anterior.delete();
    }
  }

  /// Se ejecuta antes del signOut, cuando aún se puede eliminar el registro propio.
  Future<void> cerrarSesion() async {
    if (!disponible) return;
    _cerrando = true;
    await _cola;
    final token = await FirebaseMessaging.instance.getToken();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    await FirebaseMessaging.instance.deleteToken();
    if (uid != null && token != null) {
      final id = const Uuid().v5(Namespace.url.value, token);
      try {
        await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(uid)
            .collection('dispositivosPush')
            .doc(id)
            .delete();
      } catch (_) {
        // El token ya está revocado; el servidor limpiará el registro inválido.
        debugPrint('Pendiente limpiar el registro de notificaciones revocado.');
      }
    }
    _registro = null;
  }
}

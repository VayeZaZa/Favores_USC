import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

  /// Servidor de envío (backend/push-worker, Cloudflare Workers).
  static const urlServidor = String.fromEnvironment(
    'PUSH_URL',
    defaultValue: 'https://favores-usc-push.favores-usc.workers.dev',
  );

  /// Con el servidor activo, los avisos en segundo plano llegan por push y el
  /// listener solo avisa con la app abierta (sin duplicados).
  static const servidorActivo = bool.fromEnvironment(
    'PUSH_SERVIDOR',
    defaultValue: true,
  );
  static const _espera = Duration(seconds: 4);

  /// Pide al servidor que envíe el push de una notificación recién creada.
  /// Nunca rompe el flujo: si falla, el aviso sigue visible dentro de la app.
  Future<void> pedirEnvio(String idNotificacion) async {
    if (!disponible || !servidorActivo) return;
    final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) return;
      final peticion = await cliente.postUrl(
        Uri.parse('$urlServidor/notificar'),
      );
      peticion.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $idToken')
        ..contentType = ContentType.json;
      peticion.write(jsonEncode({'id': idNotificacion}));
      final r = await peticion.close().timeout(const Duration(seconds: 15));
      await r.drain<void>();
      if (r.statusCode != 200) {
        debugPrint('El servidor de notificaciones respondió ${r.statusCode}.');
      }
    } catch (_) {
      debugPrint('No se pudo pedir el envío de la notificación push.');
    } finally {
      cliente.close();
    }
  }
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
    _registro = null;
    // Cerrar sesión nunca debe fallar ni quedarse esperando por falta de
    // internet: cada paso tiene tiempo límite y sus errores se ignoran.
    try {
      await _cola.timeout(_espera);
    } catch (_) {}
    final uid = FirebaseAuth.instance.currentUser?.uid;
    String? token;
    try {
      token = await FirebaseMessaging.instance.getToken().timeout(_espera);
      await FirebaseMessaging.instance.deleteToken().timeout(_espera);
    } catch (_) {
      debugPrint('No se pudo revocar el token de notificaciones.');
    }
    if (uid != null && token != null) {
      final id = const Uuid().v5(Namespace.url.value, token);
      try {
        await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(uid)
            .collection('dispositivosPush')
            .doc(id)
            .delete()
            .timeout(_espera);
      } catch (_) {
        // El token ya está revocado; el servidor limpiará el registro inválido.
        debugPrint('Pendiente limpiar el registro de notificaciones revocado.');
      }
    }
  }
}

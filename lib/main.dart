import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'config/app_theme.dart';
import 'firebase_options.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/home/home_shell.dart';
import 'services/auth_service.dart';
import 'services/notificacion_service.dart';
import 'services/push_service.dart';
import 'services/sesion_recordada.dart';

/// Llave global para navegar desde notificaciones.
final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (PushService.disponible) {
      FirebaseMessaging.onBackgroundMessage(recibirPushEnSegundoPlano);
    }
  } catch (e) {
    debugPrint('Error inicializando Firebase: $e');
  }
  timeago.setLocaleMessages('es', timeago.EsMessages());
  try {
    await initializeDateFormatting('es_CO');
  } catch (_) {}
  // «Recordarme» desmarcado: la sesión anterior se cierra al abrir la app.
  try {
    if (FirebaseAuth.instance.currentUser != null &&
        !await SesionRecordada.recordar()) {
      await AuthService().cerrarSesion();
    }
  } catch (e) {
    debugPrint('No se pudo cerrar la sesión no recordada: $e');
  }
  runApp(const ProviderScope(child: FavoresUscApp()));
  // El permiso de notificaciones se pide sin bloquear el arranque.
  final notificaciones = NotificacionService.instancia;
  await notificaciones.inicializarLocal();
  await PushService.instancia.iniciar(
    enPrimerPlano: notificaciones.recibirPush,
    alAbrir: notificaciones.abrirPush,
  );
}

class FavoresUscApp extends StatelessWidget {
  const FavoresUscApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Favores USC',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Si ya hay sesión iniciada se entra directo a la app.
      home: FirebaseAuth.instance.currentUser != null
          ? const HomeShell()
          : const WelcomeScreen(),
    );
  }
}

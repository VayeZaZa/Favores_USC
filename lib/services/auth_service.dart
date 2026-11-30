import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/app_constants.dart';
import '../models/usuario_model.dart';
import '../utils/validators.dart';
import 'push_service.dart';
import 'notificacion_service.dart';

/// Autenticación de FAVORES USC (RF01, RF02, RN07).
/// El registro está abierto (sin verificación de correo) para que los
/// compañeros puedan crear su cuenta y entrar de inmediato.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usuariosRef =>
      _firestore.collection('usuarios');
  CollectionReference<Map<String, dynamic>> get _intentosRef =>
      _firestore.collection('intentosLogin');

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// RF01: crea la cuenta y el perfil. Al terminar se cierra la sesión para
  /// que el usuario pase al inicio de sesión con su nueva cuenta.
  Future<void> registrarUsuario({
    required String nombre,
    required String correo,
    required String password,
    required String programa,
    required int semestre,
    required String telefono,
  }) async {
    final emailError = Validators.validateEmail(correo);
    if (emailError != null) throw Exception(emailError);
    final email = correo.trim().toLowerCase();

    UserCredential credencial;
    try {
      credencial = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw Exception(_mensajeAuth(e));
    }
    final user = credencial.user;
    if (user == null) throw Exception('No se pudo crear la cuenta.');

    try {
      await user.updateDisplayName(nombre.trim());
    } catch (_) {}

    final nuevo = UsuarioModel(
      uid: user.uid,
      nombre: nombre.trim(),
      correo: email,
      programa: programa,
      semestre: semestre,
      telefono: telefono.trim(),
      verificado: true,
      insignias: const ['novato_solidario'],
    );
    try {
      await _usuariosRef.doc(user.uid).set(nuevo.toMap());
    } finally {
      await _auth.signOut();
    }
  }

  /// RF02: inicio de sesión con correo y contraseña + bloqueo temporal.
  Future<UsuarioModel> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    final email = correo.trim().toLowerCase();
    final emailError = Validators.validateEmail(email);
    if (emailError != null) throw Exception(emailError);

    final intentoRef = _intentosRef.doc(email);
    await _verificarBloqueo(intentoRef);

    UserCredential credencial;
    try {
      credencial = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' ||
          e.code == 'invalid-credential' ||
          e.code == 'user-not-found' ||
          e.code == 'invalid-login-credentials') {
        final restantes = await _registrarFallo(intentoRef);
        if (restantes <= 0) {
          throw Exception(
            'Demasiados intentos fallidos. Tu acceso quedó bloqueado '
            '${AppConstants.minutosBloqueo} minutos.',
          );
        }
        throw Exception(
          'Correo o contraseña incorrectos. Te quedan $restantes intento(s).',
        );
      }
      throw Exception(_mensajeAuth(e));
    }

    final user = credencial.user!;
    // Inicio exitoso: intentosFallidos vuelve a 0.
    try {
      await intentoRef.delete();
    } catch (_) {}

    final snap = await _usuariosRef.doc(user.uid).get();
    UsuarioModel usuario;
    if (!snap.exists || snap.data() == null) {
      // Perfil incompleto (registro interrumpido): se crea uno básico.
      usuario = UsuarioModel(
        uid: user.uid,
        nombre: user.displayName ?? email.split('@').first,
        correo: email,
        programa: 'Sin programa',
        semestre: 1,
        telefono: '',
      );
      await _usuariosRef.doc(user.uid).set(usuario.toMap());
    } else {
      usuario = UsuarioModel.fromMap(snap.data()!, user.uid);
      await _usuariosRef.doc(user.uid).update({
        'intentosFallidos': 0,
        'bloqueadoHasta': null,
        'verificado': true,
        // Asegura que perfiles antiguos aparezcan en el ranking.
        'puntos': FieldValue.increment(0),
      });
    }
    return usuario;
  }

  Future<void> _verificarBloqueo(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final snap = await ref.get();
      final hasta = snap.data()?['bloqueadoHasta'];
      if (hasta is Timestamp && hasta.toDate().isAfter(DateTime.now())) {
        final min = hasta.toDate().difference(DateTime.now()).inMinutes + 1;
        throw Exception(
          'Cuenta bloqueada por múltiples intentos fallidos. '
          'Intenta de nuevo en $min minuto(s).',
        );
      }
    } on FirebaseException catch (_) {
      // Si no se puede consultar, se continúa con el inicio normal.
    }
  }

  /// Suma un intento fallido y devuelve los intentos restantes.
  Future<int> _registrarFallo(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await _firestore.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final actuales =
            (snap.data()?['intentosFallidos'] as num?)?.toInt() ?? 0;
        final nuevos = actuales + 1;
        if (nuevos >= AppConstants.maxIntentosFallidos) {
          tx.set(ref, {
            'intentosFallidos': 0,
            'bloqueadoHasta': Timestamp.fromDate(
              DateTime.now().add(
                const Duration(minutes: AppConstants.minutosBloqueo),
              ),
            ),
          });
          return 0;
        }
        tx.set(ref, {'intentosFallidos': nuevos, 'bloqueadoHasta': null});
        return AppConstants.maxIntentosFallidos - nuevos;
      });
    } catch (_) {
      return AppConstants.maxIntentosFallidos;
    }
  }

  String _mensajeAuth(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Ya existe una cuenta con este correo. Inicia sesión.';
      case 'weak-password':
        return 'La contraseña es muy débil (mínimo 6 caracteres).';
      case 'invalid-email':
        return 'El correo no es válido.';
      case 'network-request-failed':
        return 'Sin conexión a internet. Revisa tu red e intenta de nuevo.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera unos minutos.';
      case 'user-disabled':
        return 'Esta cuenta fue deshabilitada.';
      default:
        return e.message ?? 'Ocurrió un error con la cuenta.';
    }
  }

  Future<void> cerrarSesion() async {
    await PushService.instancia.cerrarSesion();
    NotificacionService.instancia.detener();
    await _auth.signOut();
  }
}

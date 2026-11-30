import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opción «Recordarme» del inicio de sesión (RF02).
/// Marcada: la sesión sigue abierta y, si se cierra sesión, el correo y la
/// contraseña quedan escritos para entrar con un toque.
/// Desmarcada: no se guarda nada y al volver a abrir la app se pide entrar.
class SesionRecordada {
  SesionRecordada._();

  static const _claveRecordar = 'recordarme';
  static const _claveCorreo = 'correoRecordado';
  static const _claveContrasena = 'contrasenaRecordada';

  /// La contraseña va cifrada con el almacén seguro de Android (Keystore),
  /// nunca en texto plano.
  static const _seguro = FlutterSecureStorage();

  /// Sin preferencia guardada (instalaciones anteriores) se mantiene la sesión.
  static Future<bool> recordar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_claveRecordar) ?? true;
    } catch (e) {
      debugPrint('No se pudo leer «Recordarme»: $e');
      return true;
    }
  }

  static Future<String?> correo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_claveCorreo);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> contrasena() async {
    try {
      return await _seguro.read(key: _claveContrasena);
    } catch (_) {
      return null;
    }
  }

  static Future<void> guardar({
    required bool recordar,
    required String correo,
    required String contrasena,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_claveRecordar, recordar);
      if (recordar) {
        await prefs.setString(_claveCorreo, correo.trim());
        await _seguro.write(key: _claveContrasena, value: contrasena);
      } else {
        await prefs.remove(_claveCorreo);
        await _seguro.delete(key: _claveContrasena);
      }
    } catch (e) {
      debugPrint('No se pudo guardar «Recordarme»: $e');
    }
  }
}

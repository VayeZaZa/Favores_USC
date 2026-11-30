import '../config/app_constants.dart';
import 'gamificacion_service.dart';

/// Resultado de recalcular las estadísticas de un usuario.
class CambioEstadisticas {
  CambioEstadisticas(this.actualizacion, this.insigniasNuevas);
  final Map<String, dynamic> actualizacion;
  final List<String> insigniasNuevas;
}

/// Calcula (sin escribir) la actualización de contadores, promedio, puntos e
/// insignias de un perfil. Se usa dentro de transacciones de Firestore, que
/// ya leyeron el documento del usuario.
CambioEstadisticas calcularEstadisticas(
  Map<String, dynamic> perfil, {
  int favoresCompletados = 0,
  int favoresPedidos = 0,
  int objetosDevueltos = 0,
  int puntos = 0,
  int? estrellas,
}) {
  int n(String k) => (perfil[k] as num?)?.toInt() ?? 0;

  final stats = <String, dynamic>{
    'favoresCompletados': n('favoresCompletados') + favoresCompletados,
    'favoresPedidos': n('favoresPedidos') + favoresPedidos,
    'objetosDevueltos': n('objetosDevueltos') + objetosDevueltos,
    'puntos': n('puntos') + puntos,
  };

  var total = n('totalCalificaciones');
  var suma = n('sumaEstrellas');
  if (total == 0 && suma == 0) {
    // Perfiles antiguos sin acumulados: partir del promedio guardado.
    final previo = (perfil['promedio'] as num?)?.toDouble() ?? 0;
    if (previo > 0) {
      total = 1;
      suma = previo.round();
    }
  }
  if (estrellas != null) {
    total += 1;
    suma += estrellas;
  }
  final promedio = total == 0 ? 0.0 : double.parse((suma / total).toStringAsFixed(2));
  stats['totalCalificaciones'] = total;
  stats['sumaEstrellas'] = suma;
  stats['promedio'] = promedio;
  stats['promedioCalificacion'] = promedio;

  final antes = (perfil['insignias'] is List)
      ? List<String>.from((perfil['insignias'] as List).whereType<String>())
      : <String>['novato_solidario'];
  final despues = Gamificacion.calcularInsignias(stats, antes);
  stats['insignias'] = despues;

  return CambioEstadisticas(stats, Gamificacion.nuevas(antes, despues));
}

/// Deshace lo que sumó publicar (puntos y, si es un favor, favoresPedidos)
/// cuando la publicación se retira, se cancela o se borra sin haberse
/// completado. Así publicar y borrar no regala puntos. Nunca baja de 0.
Map<String, dynamic> revertirPublicacion(
  Map<String, dynamic> perfil, {
  bool esFavor = true,
}) {
  int n(String k) => (perfil[k] as num?)?.toInt() ?? 0;
  int menos(int valor, int resta) => valor - resta < 0 ? 0 : valor - resta;
  return {
    'puntos': menos(n('puntos'), AppConstants.puntosPublicar),
    if (esFavor) 'favoresPedidos': menos(n('favoresPedidos'), 1),
  };
}

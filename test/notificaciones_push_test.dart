import 'package:flutter_test/flutter_test.dart';
import 'package:favores_usc/services/push_service.dart';
import 'package:favores_usc/utils/filtro_avisos.dart';

void main() {
  final inicio = DateTime(2026, 11, 30, 10);
  test('Firestore y FCM no muestran dos veces el mismo aviso', () {
    final filtro = FiltroAvisos(inicio);
    expect(filtro.aceptar('n1', inicio), true);
    expect(filtro.aceptar('n1', inicio), false);
    expect(filtro.aceptar('n2', inicio), true);
  });
  test('al minimizar no muestra avisos locales ni repite al regresar', () {
    final filtro = FiltroAvisos(inicio);
    filtro.cambiarVisibilidad(false, inicio);
    final despues = inicio.add(const Duration(seconds: 30));
    expect(filtro.aceptar('n1', despues), false);
    filtro.cambiarVisibilidad(true, despues);
    expect(filtro.aceptar('n1', despues), false);
    expect(filtro.aceptar('n2', inicio), false);
    expect(filtro.aceptar('n3', despues), true);
  });
  test('ignora avisos leídos y permite limpiar al cambiar de cuenta', () {
    final filtro = FiltroAvisos(inicio);
    expect(filtro.aceptar('n1', inicio, leida: true), false);
    filtro.limpiar();
    expect(filtro.aceptar('n1', inicio), true);
  });
  test('interpreta los destinos permitidos del payload del servidor', () {
    for (final tipo in ['favor', 'objeto', 'chat', 'solicitud', 'insignia']) {
      final destino = DestinoPush.leer({
        'idNotificacion': 'n1',
        'idDestinatario': 'u1',
        'tipo': tipo,
        'idReferencia': 'f1',
      });
      expect(destino?.uid, 'u1');
      expect(destino?.tipo, tipo);
      expect(destino?.referencia, 'f1');
    }
  });
  test('rechaza destinos incompletos o desconocidos', () {
    expect(DestinoPush.leer({}), isNull);
    for (final cambio in [
      {'tipo': 'url'},
      {'idReferencia': '../x'},
      {'idDestinatario': ''},
      {'idNotificacion': 12},
    ]) {
      expect(
        DestinoPush.leer({
          'idNotificacion': 'n1',
          'idDestinatario': 'u1',
          'tipo': 'favor',
          'idReferencia': 'f1',
          ...cambio,
        }),
        isNull,
      );
    }
  });
}

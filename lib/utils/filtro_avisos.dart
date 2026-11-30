/// Comparte deduplicación entre el stream Firestore y FCM en primer plano.
class FiltroAvisos {
  FiltroAvisos(DateTime ahora) : visibleDesde = ahora;
  DateTime visibleDesde;
  bool visible = true;
  final _vistos = <String>{};

  void cambiarVisibilidad(bool valor, DateTime ahora) {
    if (valor && !visible) visibleDesde = ahora;
    visible = valor;
  }

  bool aceptar(String id, DateTime fecha, {bool leida = false}) {
    if (!_vistos.add(id)) return false;
    return visible && !leida && !fecha.isBefore(visibleDesde);
  }

  void limpiar() => _vistos.clear();
}

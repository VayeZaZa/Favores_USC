import 'package:flutter/material.dart';

import '../screens/chat/chat_room_screen.dart';
import '../screens/chat/chats_screen.dart';
import '../screens/favores/favor_detail_screen.dart';
import '../screens/objetos/objeto_detalle_screen.dart';
import '../screens/perfil/premios_screen.dart';

/// Abre la pantalla a la que apunta una notificación.
Future<void> abrirReferencia(
  BuildContext context,
  String tipo,
  String idReferencia,
) async {
  if (idReferencia.isEmpty) return;
  Widget? destino;
  switch (tipo) {
    case 'favor':
      destino = FavorDetailScreen(favorId: idReferencia);
    case 'objeto':
      destino = ObjetoDetalleScreen(idObjeto: idReferencia);
    case 'chat':
      destino = ChatRoomScreen(salaId: idReferencia);
    case 'solicitud':
      destino = const SolicitudesScreen();
    case 'insignia':
      destino = const PremiosScreen();
  }
  if (destino == null) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => destino!));
}

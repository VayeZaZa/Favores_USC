import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/calificacion_model.dart';
import '../models/chat_model.dart';
import '../models/usuario_model.dart';
import '../services/notificacion_service.dart';
import 'chat_provider.dart';

final authUidProvider = StreamProvider<String?>((ref) {
  return FirebaseAuth.instance.authStateChanges().map((u) => u?.uid);
});

Stream<UsuarioModel?> _observarPerfil(String uid) {
  if (uid.isEmpty) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('usuarios')
      .doc(uid)
      .snapshots()
      .map((d) => d.data() == null ? null : UsuarioModel.fromMap(d.data()!, d.id));
}

/// Perfil público de cualquier usuario (estadísticas visibles para todos).
final perfilUsuarioProvider = StreamProvider.autoDispose
    .family<UsuarioModel?, String>((ref, uid) => _observarPerfil(uid));

final miPerfilProvider = StreamProvider.autoDispose<UsuarioModel?>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (uid == null) return Stream.value(null);
  return _observarPerfil(uid);
});

final misChatsProvider = StreamProvider.autoDispose<List<ChatModel>>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (uid == null) return Stream.value(const []);
  return ref.watch(chatServiceProvider).misChats(uid);
});

final solicitudesRecibidasProvider =
    StreamProvider.autoDispose<List<SolicitudChatModel>>((ref) {
      final uid = ref.watch(authUidProvider).valueOrNull;
      if (uid == null) return Stream.value(const []);
      return ref.watch(chatServiceProvider).solicitudesRecibidas(uid);
    });

final solicitudesEnviadasProvider =
    StreamProvider.autoDispose<List<SolicitudChatModel>>((ref) {
      final uid = ref.watch(authUidProvider).valueOrNull;
      if (uid == null) return Stream.value(const []);
      return ref.watch(chatServiceProvider).solicitudesEnviadas(uid);
    });

final notificacionesProvider =
    StreamProvider.autoDispose<List<NotificacionModel>>((ref) {
      final uid = ref.watch(authUidProvider).valueOrNull;
      if (uid == null) return Stream.value(const []);
      return NotificacionService.instancia.misNotificaciones(uid);
    });

final notificacionesNoLeidasProvider = Provider.autoDispose<int>((ref) {
  final lista = ref.watch(notificacionesProvider).valueOrNull ?? const [];
  return lista.where((n) => !n.leida).length;
});

final chatsNoLeidosProvider = Provider.autoDispose<int>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull ?? '';
  final chats = ref.watch(misChatsProvider).valueOrNull ?? const [];
  final solicitudes =
      ref.watch(solicitudesRecibidasProvider).valueOrNull ?? const [];
  return chats.fold<int>(0, (s, c) => s + (c.noLeidosDe(uid) > 0 ? 1 : 0)) +
      solicitudes.where((s) => s.pendiente).length;
});

/// Ranking de la comunidad por puntos.
final rankingProvider = StreamProvider.autoDispose<List<UsuarioModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('usuarios')
      .limit(300)
      .snapshots()
      .map((s) {
        // Se ordena en la app para incluir perfiles antiguos sin campo puntos.
        final lista = s.docs.map((d) => UsuarioModel.fromMap(d.data(), d.id)).toList()
          ..sort((a, b) {
            final p = b.puntos.compareTo(a.puntos);
            if (p != 0) return p;
            final c = b.favoresCompletados.compareTo(a.favoresCompletados);
            return c != 0 ? c : b.promedio.compareTo(a.promedio);
          });
        return lista.take(50).toList();
      });
});

/// Calificaciones (reseñas) recibidas por un usuario.
final resenasUsuarioProvider = StreamProvider.autoDispose
    .family<List<CalificacionModel>, String>((ref, uid) {
      return FirebaseFirestore.instance
          .collection('calificaciones')
          .where('idDestinatario', isEqualTo: uid)
          .snapshots()
          .map((s) {
            final l = s.docs
                .map((d) => CalificacionModel.fromMap(d.data(), d.id))
                .toList()
              ..sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));
            return l;
          });
    });

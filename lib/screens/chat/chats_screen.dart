import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_theme.dart';
import '../../models/chat_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_provider.dart';
import '../favores/widgets/favor_presentacion.dart';
import 'chat_room_screen.dart';

/// Lista de conversaciones del usuario (RF07) y solicitudes de chat.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authUidProvider).valueOrNull ?? '';
    final chatsAsync = ref.watch(misChatsProvider);
    final pendientes =
        (ref.watch(solicitudesRecibidasProvider).valueOrNull ?? const [])
            .where((s) => s.pendiente)
            .toList();

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        title: const Text(
          'Chats',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const SolicitudesScreen(),
              ),
            ),
            icon: Badge(
              isLabelVisible: pendientes.isNotEmpty,
              label: Text('${pendientes.length}'),
              child: const Icon(Icons.mark_email_unread_outlined),
            ),
            label: const Text('Solicitudes'),
            style: TextButton.styleFrom(foregroundColor: AppTheme.primaryColor),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: chatsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(misChatsProvider),
            child: const Text('No se pudieron cargar los chats. Reintentar'),
          ),
        ),
        data: (chats) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            for (final s in pendientes) _SolicitudCard(solicitud: s),
            if (chats.isEmpty && pendientes.isEmpty)
              const _Vacio(
                icono: Icons.forum_outlined,
                texto: 'Aún no tienes conversaciones.\nAcepta un favor, reclama un objeto o envía una solicitud de chat desde una publicación.',
              ),
            for (final c in chats) _ChatTile(chat: c, uid: uid),
          ],
        ),
      ),
    );
  }
}

class _ChatTile extends ConsumerWidget {
  const _ChatTile({required this.chat, required this.uid});

  final ChatModel chat;
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final otro = chat.otro(uid);
    final perfil = ref.watch(perfilUsuarioProvider(otro)).valueOrNull;
    final nombre = perfil?.nombre.isNotEmpty == true
        ? perfil!.nombre
        : chat.nombreDe(otro);
    final noLeidos = chat.noLeidosDe(uid);
    final esObjeto = chat.tipoReferencia == 'objeto';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ChatRoomScreen(salaId: chat.id),
            ),
          ),
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              FavorAvatar(foto: perfil?.fotoPerfil ?? '', radius: 24, nombre: nombre),
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: esObjeto
                        ? AppTheme.doradoSuave
                        : AppTheme.primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    esObjeto
                        ? Icons.inventory_2_rounded
                        : Icons.volunteer_activism_rounded,
                    size: 11,
                    color: esObjeto ? AppTheme.primaryColor : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: noLeidos > 0
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ),
              if (chat.fechaUltimoMensaje != null)
                Text(
                  timeago.format(chat.fechaUltimoMensaje!, locale: 'es'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                  ),
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chat.tituloReferencia,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  children: [
                    if (chat.soloLectura)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.lock_outline,
                          size: 13,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        chat.ultimoMensaje.isEmpty
                            ? 'Chat iniciado'
                            : chat.ultimoMensaje,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: noLeidos > 0
                              ? const Color(0xFF1E293B)
                              : const Color(0xFF64748B),
                          fontWeight: noLeidos > 0
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (noLeidos > 0)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$noLeidos',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SolicitudCard extends ConsumerStatefulWidget {
  const _SolicitudCard({required this.solicitud});
  final SolicitudChatModel solicitud;

  @override
  ConsumerState<_SolicitudCard> createState() => _SolicitudCardState();
}

class _SolicitudCardState extends ConsumerState<_SolicitudCard> {
  bool _procesando = false;

  Future<void> _responder(bool aceptar) async {
    setState(() => _procesando = true);
    // La tarjeta desaparece en cuanto la solicitud deja de estar pendiente,
    // así que se guardan antes el navegador y los avisos.
    final navegador = Navigator.of(context);
    final mensajes = ScaffoldMessenger.of(context);
    try {
      final chatId = await ref
          .read(chatServiceProvider)
          .responderSolicitud(widget.solicitud, aceptar: aceptar);
      if (chatId != null) {
        navegador.push(
          MaterialPageRoute<void>(
            builder: (_) => ChatRoomScreen(salaId: chatId),
          ),
        );
      } else {
        mensajes.showSnackBar(
          const SnackBar(content: Text('Solicitud rechazada.')),
        );
      }
    } catch (e) {
      mensajes.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.solicitud;
    final perfil = ref
        .watch(perfilUsuarioProvider(s.idSolicitante))
        .valueOrNull;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.doradoClaro,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FavorAvatar(foto: perfil?.fotoPerfil ?? '', radius: 18, nombre: s.nombreSolicitante),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.nombreSolicitante} quiere chatear contigo',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    Text(
                      'Sobre «${s.tituloReferencia}»',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('«${s.mensaje}»'),
          ),
          const SizedBox(height: 10),
          _procesando
              ? const Center(child: CircularProgressIndicator())
              : Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _responder(false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                          side: BorderSide.none,
                          backgroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Rechazar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _responder(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Aceptar y chatear'),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.icono, required this.texto});
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
    child: Column(
      children: [
        Icon(icono, size: 64, color: Colors.grey.shade400),
        const SizedBox(height: 12),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
      ],
    ),
  );
}

/// Solicitudes de chat recibidas y enviadas.
class SolicitudesScreen extends ConsumerWidget {
  const SolicitudesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recibidas =
        ref.watch(solicitudesRecibidasProvider).valueOrNull ?? const [];
    final enviadas =
        ref.watch(solicitudesEnviadasProvider).valueOrNull ?? const [];
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppTheme.surfaceColor,
        appBar: AppBar(
          title: const Text('Solicitudes de chat'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: AppTheme.accentColor,
            tabs: [
              Tab(text: 'Recibidas'),
              Tab(text: 'Enviadas'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (recibidas.isEmpty)
                  const _Vacio(
                    icono: Icons.inbox_outlined,
                    texto: 'No has recibido solicitudes.',
                  ),
                for (final s in recibidas)
                  s.pendiente
                      ? _SolicitudCard(solicitud: s)
                      : _SolicitudResumen(solicitud: s, recibida: true),
              ],
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (enviadas.isEmpty)
                  const _Vacio(
                    icono: Icons.outbox_outlined,
                    texto: 'No has enviado solicitudes.',
                  ),
                for (final s in enviadas)
                  _SolicitudResumen(solicitud: s, recibida: false),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SolicitudResumen extends StatelessWidget {
  const _SolicitudResumen({required this.solicitud, required this.recibida});
  final SolicitudChatModel solicitud;
  final bool recibida;

  @override
  Widget build(BuildContext context) {
    final s = solicitud;
    final color = switch (s.estado) {
      'Aceptada' => AppTheme.successColor,
      'Rechazada' => AppTheme.errorColor,
      _ => const Color(0xFFD97706),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: s.idChat.isEmpty
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ChatRoomScreen(salaId: s.idChat),
                  ),
                ),
          title: Text(
            recibida
                ? s.nombreSolicitante
                : 'Para: ${s.nombreDestinatario.isEmpty ? 'autor' : s.nombreDestinatario}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '«${s.tituloReferencia}» · ${s.mensaje}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Chip(
            label: Text(
              s.estado,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            backgroundColor: color.withValues(alpha: 0.1),
            side: BorderSide.none,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../services/notificacion_service.dart';
import '../../utils/navegacion.dart';

/// Centro de notificaciones (RF06, RF11, RF14, RF16).
class NotificacionesScreen extends ConsumerWidget {
  const NotificacionesScreen({super.key});

  IconData _icono(String tipo) => switch (tipo) {
    'objeto' => Icons.inventory_2_rounded,
    'chat' => Icons.chat_bubble_rounded,
    'solicitud' => Icons.mark_email_unread_rounded,
    'insignia' => Icons.workspace_premium_rounded,
    _ => Icons.volunteer_activism_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(notificacionesProvider);
    final uid = ref.watch(authUidProvider).valueOrNull ?? '';
    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          TextButton(
            onPressed: uid.isEmpty
                ? null
                : () => NotificacionService.instancia.marcarTodasLeidas(uid),
            child: const Text(
              'Marcar leídas',
              style: TextStyle(color: AppTheme.accentColor),
            ),
          ),
        ],
      ),
      body: lista.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text('No se pudieron cargar las notificaciones.'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No tienes notificaciones.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final n = items[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: n.leida ? Colors.white : AppTheme.doradoClaro,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: AppTheme.sombraSuave,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    onTap: () {
                      NotificacionService.instancia.marcarLeida(n.id);
                      abrirReferencia(context, n.tipo, n.idReferencia);
                    },
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.primaryColor,
                      child: Icon(
                        _icono(n.tipo),
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      n.titulo,
                      style: TextStyle(
                        fontWeight: n.leida ? FontWeight.w600 : FontWeight.w800,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.mensaje),
                        const SizedBox(height: 2),
                        Text(
                          timeago.format(n.fecha, locale: 'es'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

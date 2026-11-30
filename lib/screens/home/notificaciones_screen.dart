import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../services/notificacion_service.dart';
import '../../services/push_service.dart';
import '../../utils/navegacion.dart';

/// Centro de notificaciones (RF06, RF11, RF14, RF16).
class NotificacionesScreen extends ConsumerWidget {
  const NotificacionesScreen({super.key});

  Future<void> _tokenPrueba(BuildContext context) async {
    try {
      final permiso = await FirebaseMessaging.instance.requestPermission();
      if (permiso.authorizationStatus == AuthorizationStatus.denied) {
        throw StateError('Permiso denegado');
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (!context.mounted) return;
      if (token == null) throw StateError('Token no disponible');
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Prueba de notificaciones'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Copia este token en «Enviar mensaje de prueba» de Firebase Console. Minimiza la app antes de enviar. No lo publiques en el repositorio.',
                ),
                const SizedBox(height: 16),
                SelectableText(token),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: token));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Copiar token'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo obtener el token. Revisa internet y el permiso de notificaciones.',
            ),
          ),
        );
      }
    }
  }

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
          if (const bool.fromEnvironment('PRUEBA_PUSH') &&
              PushService.disponible)
            IconButton(
              tooltip: 'Probar notificaciones',
              icon: const Icon(Icons.science_outlined),
              onPressed: () => _tokenPrueba(context),
            ),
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

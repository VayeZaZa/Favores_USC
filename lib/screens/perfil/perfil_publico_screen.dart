import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../services/auth_service.dart';
import '../../services/gamificacion_service.dart';
import '../favores/widgets/favor_presentacion.dart';
import 'perfil_widgets.dart';

/// Perfil público de otro estudiante: estadísticas, nivel, insignias y reseñas.
class PerfilPublicoScreen extends ConsumerWidget {
  const PerfilPublicoScreen({super.key, required this.uid});

  final String uid;

  Future<void> _reportar(BuildContext context, String nombre) async {
    var motivo = 'Conducta inadecuada';
    var detalle = '';
    final enviar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Reportar a $nombre'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: motivo,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Motivo'),
              items: const ['Conducta inadecuada', 'Incumplimiento', 'Fraude', 'Spam', 'Otro']
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => motivo = v ?? motivo,
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (valor) => detalle = valor,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Detalles'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enviar reporte')),
        ],
      ),
    );
    final texto = detalle.trim();
    if (enviar != true) return;
    final yo = AuthService().currentUser?.uid ?? '';
    try {
      final ref = FirebaseFirestore.instance.collection('reportes').doc();
      await ref.set({
        'id': ref.id,
        'idFavor': '',
        'idReportante': yo,
        'idReportado': uid,
        'motivo': motivo,
        'descripcion': texto,
        'estado': 'Pendiente',
        'fechaCreacion': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reporte enviado a administración.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo enviar el reporte.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfilAsync = ref.watch(perfilUsuarioProvider(uid));
    final resenas = ref.watch(resenasUsuarioProvider(uid)).valueOrNull ?? const [];
    final esYo = AuthService().currentUser?.uid == uid;

    return Scaffold(
      backgroundColor: PerfilColores.navy,
      appBar: AppBar(
        backgroundColor: PerfilColores.navy,
        foregroundColor: Colors.white,
        title: const Text('Perfil'),
        actions: [
          if (!esYo && perfilAsync.valueOrNull != null)
            IconButton(
              tooltip: 'Reportar usuario',
              icon: const Icon(Icons.outlined_flag),
              onPressed: () => _reportar(context, perfilAsync.value!.nombre),
            ),
        ],
      ),
      body: perfilAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: PerfilColores.gold)),
        error: (_, _) => const Center(
          child: Text('No se pudo cargar el perfil.', style: TextStyle(color: Colors.white)),
        ),
        data: (u) {
          if (u == null) {
            return const Center(
              child: Text('Esta cuenta ya no está disponible.', style: TextStyle(color: Colors.white)),
            );
          }
          final nivel = Gamificacion.nivel(u.puntos);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF28365F), Color(0xFF1A2852)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: nivel.color),
                      child: FavorAvatar(foto: u.fotoPerfil, radius: 50, nombre: u.nombre),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      u.nombre.isEmpty ? 'Estudiante USC' : u.nombre,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${u.programa} · Semestre ${u.semestre}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: PerfilColores.softBlue, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              NivelPuntos(puntos: u.puntos),
              const SizedBox(height: 16),
              TarjetaPerfil(
                titulo: 'Estadísticas',
                icono: Icons.insights_rounded,
                child: EstadisticasUsuario(usuario: u),
              ),
              const SizedBox(height: 16),
              TarjetaPerfil(
                titulo: 'Insignias (${u.insignias.length})',
                icono: Icons.workspace_premium_outlined,
                child: Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [for (final c in u.insignias) InsigniaChip(codigo: c)],
                ),
              ),
              const SizedBox(height: 16),
              TarjetaPerfil(
                titulo: 'Reseñas (${resenas.length})',
                icono: Icons.reviews_outlined,
                child: resenas.isEmpty
                    ? const Text('Aún no tiene reseñas.', style: TextStyle(color: PerfilColores.softBlue))
                    : Column(
                        children: [
                          for (final r in resenas.take(20))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RatingBarIndicator(
                                    rating: r.estrellas.toDouble(),
                                    itemSize: 15,
                                    itemBuilder: (_, _) => const Icon(Icons.star_rounded, color: AppTheme.accentColor),
                                    unratedColor: Colors.white24,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (r.comentario.isNotEmpty)
                                          Text(r.comentario, style: const TextStyle(color: Colors.white, fontSize: 13)),
                                        Text(
                                          timeago.format(r.fechaCreacion, locale: 'es'),
                                          style: const TextStyle(color: PerfilColores.softBlue, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

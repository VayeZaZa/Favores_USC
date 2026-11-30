import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_constants.dart';
import '../../models/usuario_model.dart';
import '../../providers/app_providers.dart';
import '../../services/gamificacion_service.dart';
import '../favores/widgets/favor_presentacion.dart';
import 'perfil_publico_screen.dart';
import 'perfil_widgets.dart';

/// Premios (niveles por puntos), insignias y ranking. Diseño lineless.
class PremiosScreen extends ConsumerWidget {
  const PremiosScreen({super.key, this.tabInicial = 0});
  final int tabInicial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      initialIndex: tabInicial,
      child: Scaffold(
        backgroundColor: PerfilColores.navy,
        appBar: AppBar(
          backgroundColor: PerfilColores.navy,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Premios'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Container(
              margin: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PerfilColores.gold, PerfilColores.amber],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: PerfilColores.navy,
                unselectedLabelColor: PerfilColores.softBlue,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                splashBorderRadius: BorderRadius.circular(14),
                tabs: const [
                  Tab(height: 40, text: 'Mi progreso'),
                  Tab(height: 40, text: 'Ranking'),
                ],
              ),
            ),
          ),
        ),
        body: const TabBarView(children: [_MiProgreso(), _Ranking()]),
      ),
    );
  }
}

// ============================ MI PROGRESO ============================

class _MiProgreso extends ConsumerWidget {
  const _MiProgreso();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(miPerfilProvider).valueOrNull;
    if (u == null) {
      return const Center(child: CircularProgressIndicator(color: PerfilColores.gold));
    }
    final ganadas = Gamificacion.insignias.where((i) => u.insignias.contains(i.codigo)).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        NivelPuntos(puntos: u.puntos),
        const SizedBox(height: 26),
        const _Titulo('Niveles', 'Desbloquea premios sumando puntos'),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: Gamificacion.premios.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _TarjetaNivel(
              premio: Gamificacion.premios[i],
              puntos: u.puntos,
            ),
          ),
        ),
        const SizedBox(height: 26),
        _Titulo('Insignias', '$ganadas de ${Gamificacion.insignias.length} desbloqueadas'),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: Gamificacion.insignias.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
          ),
          itemBuilder: (context, i) {
            final ins = Gamificacion.insignias[i];
            return _TarjetaInsignia(
              insignia: ins,
              ganada: u.insignias.contains(ins.codigo),
            );
          },
        ),
        const SizedBox(height: 26),
        const _Titulo('¿Cómo ganar puntos?', 'Tus puntos suben con lo que haces por los demás'),
        const SizedBox(height: 12),
        const _Regla(Icons.volunteer_activism_rounded, 'Completar un favor', AppConstants.puntosFavorCompletado),
        const _Regla(Icons.inventory_2_rounded, 'Devolver un objeto perdido', AppConstants.puntosObjetoDevuelto),
        const _Regla(Icons.star_rounded, 'Cada estrella que te dan', AppConstants.puntosPorEstrella),
        const _Regla(Icons.task_alt_rounded, 'Te entregan un favor que pediste', AppConstants.puntosFavorRecibido),
        const _Regla(Icons.campaign_rounded, 'Publicar un favor u objeto (se descuenta si lo retiras o borras)', AppConstants.puntosPublicar),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.titulo, this.subtitulo);
  final String titulo;
  final String subtitulo;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        titulo,
        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 2),
      Text(subtitulo, style: const TextStyle(color: PerfilColores.softBlue, fontSize: 12.5)),
    ],
  );
}

class _TarjetaNivel extends StatelessWidget {
  const _TarjetaNivel({required this.premio, required this.puntos});
  final Premio premio;
  final int puntos;

  @override
  Widget build(BuildContext context) {
    final desbloqueado = puntos >= premio.puntos;
    final actual = Gamificacion.nivel(puntos).nombre == premio.nombre;
    return Container(
      width: 128,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: actual
            ? const LinearGradient(
                colors: [PerfilColores.goldSuave, PerfilColores.gold],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: actual ? null : Colors.white.withValues(alpha: desbloqueado ? 0.07 : 0.035),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: actual
                  ? PerfilColores.navy
                  : desbloqueado
                  ? premio.color.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.06),
            ),
            child: Icon(
              desbloqueado ? premio.icono : Icons.lock_rounded,
              color: actual ? PerfilColores.gold : (desbloqueado ? Colors.white : Colors.white30),
              size: 20,
            ),
          ),
          const Spacer(),
          Text(
            premio.nombre,
            style: TextStyle(
              color: actual ? PerfilColores.navy : (desbloqueado ? Colors.white : Colors.white54),
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          Text(
            actual ? 'Tu nivel actual' : '${premio.puntos} pts',
            style: TextStyle(
              color: actual ? PerfilColores.navy.withValues(alpha: 0.7) : PerfilColores.softBlue,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            premio.descripcion,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: actual ? PerfilColores.navy.withValues(alpha: 0.75) : Colors.white38,
              fontSize: 10.5,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaInsignia extends StatelessWidget {
  const _TarjetaInsignia({required this.insignia, required this.ganada});
  final Insignia insignia;
  final bool ganada;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: insignia.descripcion,
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: ganada
              ? PerfilColores.gold.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.035),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: ganada
                    ? const LinearGradient(
                        colors: [PerfilColores.goldSuave, PerfilColores.amber],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: ganada ? null : Colors.white.withValues(alpha: 0.05),
                boxShadow: ganada
                    ? [
                        BoxShadow(
                          color: PerfilColores.amber.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                ganada ? insignia.icono : Icons.lock_rounded,
                color: ganada ? PerfilColores.navy : Colors.white24,
                size: 24,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              insignia.nombre,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ganada ? Colors.white : Colors.white38,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Regla extends StatelessWidget {
  const _Regla(this.icono, this.texto, this.puntos);
  final IconData icono;
  final String texto;
  final int puntos;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.045),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(icono, color: PerfilColores.softBlue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(texto, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: PerfilColores.gold.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '+$puntos',
            style: const TextStyle(color: PerfilColores.gold, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
}

// ============================== RANKING ==============================

class _Ranking extends ConsumerWidget {
  const _Ranking();

  void _abrir(BuildContext context, String uid) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => PerfilPublicoScreen(uid: uid)),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranking = ref.watch(rankingProvider);
    final miUid = ref.watch(authUidProvider).valueOrNull;
    return ranking.when(
      loading: () => const Center(child: CircularProgressIndicator(color: PerfilColores.gold)),
      error: (_, _) => const Center(
        child: Text('No se pudo cargar el ranking.', style: TextStyle(color: Colors.white)),
      ),
      data: (usuarios) {
        if (usuarios.isEmpty) {
          return const Center(
            child: Text('Aún no hay estudiantes en el ranking.',
                style: TextStyle(color: PerfilColores.softBlue)),
          );
        }
        final miPos = usuarios.indexWhere((u) => u.uid == miUid);
        final podio = usuarios.take(3).toList();
        final resto = usuarios.skip(3).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
          children: [
            if (miPos >= 0) _MiPosicion(posicion: miPos + 1, usuario: usuarios[miPos]),
            const SizedBox(height: 18),
            _Podio(usuarios: podio, miUid: miUid, onTap: (uid) => _abrir(context, uid)),
            const SizedBox(height: 18),
            for (var i = 0; i < resto.length; i++)
              _FilaRanking(
                posicion: i + 4,
                usuario: resto[i],
                soyYo: resto[i].uid == miUid,
                onTap: () => _abrir(context, resto[i].uid),
              ),
          ],
        );
      },
    );
  }
}

class _MiPosicion extends StatelessWidget {
  const _MiPosicion({required this.posicion, required this.usuario});
  final int posicion;
  final UsuarioModel usuario;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [PerfilColores.goldSuave, PerfilColores.gold],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Text(
            '#$posicion',
            style: const TextStyle(
              color: PerfilColores.navy,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tu posición',
                  style: TextStyle(color: PerfilColores.navy, fontWeight: FontWeight.w800, fontSize: 15),
                ),
                Text(
                  'Ayuda a más compañeros para subir',
                  style: TextStyle(color: Color(0xFF5B5130), fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '${usuario.puntos} pts',
            style: const TextStyle(color: PerfilColores.navy, fontWeight: FontWeight.w900, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _Podio extends StatelessWidget {
  const _Podio({required this.usuarios, required this.miUid, required this.onTap});
  final List<UsuarioModel> usuarios;
  final String? miUid;
  final void Function(String uid) onTap;

  static const _colores = [Color(0xFFF5B301), Color(0xFFC9D2E3), Color(0xFFE0A06A)];
  static const _alturas = [120.0, 92.0, 74.0];

  @override
  Widget build(BuildContext context) {
    // Orden visual: 2º · 1º · 3º
    final orden = [1, 0, 2].where((i) => i < usuarios.length).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in orden)
          Expanded(
            child: GestureDetector(
              onTap: () => onTap(usuarios[i].uid),
              child: Column(
                children: [
                  if (i == 0)
                    const Icon(Icons.emoji_events_rounded, color: PerfilColores.amber, size: 26),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [_colores[i], _colores[i].withValues(alpha: 0.5)],
                      ),
                    ),
                    child: FavorAvatar(foto: usuarios[i].fotoPerfil, radius: i == 0 ? 34 : 27, nombre: usuarios[i].nombre),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    usuarios[i].uid == miUid ? 'Tú' : usuarios[i].primerNombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  Text(
                    '${usuarios[i].puntos} pts',
                    style: const TextStyle(color: PerfilColores.gold, fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: _alturas[i],
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                      gradient: LinearGradient(
                        colors: [_colores[i].withValues(alpha: 0.38), _colores[i].withValues(alpha: 0.06)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: _colores[i],
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FilaRanking extends StatelessWidget {
  const _FilaRanking({
    required this.posicion,
    required this.usuario,
    required this.soyYo,
    required this.onTap,
  });

  final int posicion;
  final UsuarioModel usuario;
  final bool soyYo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nivel = Gamificacion.nivel(usuario.puntos);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: soyYo
            ? PerfilColores.gold.withValues(alpha: 0.13)
            : Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '$posicion',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: PerfilColores.softBlue,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FavorAvatar(foto: usuario.fotoPerfil, radius: 20, nombre: usuario.nombre),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        soyYo ? '${usuario.nombre} (tú)' : usuario.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(nivel.icono, size: 13, color: nivel.color),
                          const SizedBox(width: 4),
                          Text(
                            '${nivel.nombre} · ⭐ ${usuario.promedio.toStringAsFixed(1)}',
                            style: const TextStyle(color: PerfilColores.softBlue, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  '${usuario.puntos}',
                  style: const TextStyle(color: PerfilColores.gold, fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const Text(' pts', style: TextStyle(color: PerfilColores.softBlue, fontSize: 11.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/usuario_model.dart';
import '../../services/gamificacion_service.dart';

/// Paleta del perfil: azul noche, dorado suave y amarillo cálido. Sin bordes.
class PerfilColores {
  static const navy = Color(0xFF111B43);
  static const panel = Color(0xFF1E2A55);
  static const panelClaro = Color(0xFF28365F);
  static const softBlue = Color(0xFFA9BDE9);
  static const gold = Color(0xFFFFD981);
  static const goldSuave = Color(0xFFF7E8C4);
  static const amber = Color(0xFFF5B301);
}

/// Superficie lineless: solo color y una sombra muy suave.
class TarjetaPerfil extends StatelessWidget {
  const TarjetaPerfil({
    super.key,
    required this.titulo,
    required this.icono,
    required this.child,
    this.accion,
  });

  final String titulo;
  final IconData icono;
  final Widget child;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: PerfilColores.panel,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: PerfilColores.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icono, color: PerfilColores.gold, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?accion,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class EstadisticaPerfil extends StatelessWidget {
  const EstadisticaPerfil({
    super.key,
    required this.icono,
    required this.valor,
    required this.etiqueta,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icono, color: PerfilColores.gold, size: 20),
          const SizedBox(height: 6),
          Text(
            valor,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(color: PerfilColores.softBlue, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class EstadisticasUsuario extends StatelessWidget {
  const EstadisticasUsuario({super.key, required this.usuario});
  final UsuarioModel usuario;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: EstadisticaPerfil(
                icono: Icons.volunteer_activism_rounded,
                valor: '${usuario.favoresCompletados}',
                etiqueta: 'Favores hechos',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EstadisticaPerfil(
                icono: Icons.campaign_rounded,
                valor: '${usuario.favoresPedidos}',
                etiqueta: 'Favores pedidos',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: EstadisticaPerfil(
                icono: Icons.inventory_2_rounded,
                valor: '${usuario.objetosDevueltos}',
                etiqueta: 'Objetos devueltos',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EstadisticaPerfil(
                icono: Icons.star_rounded,
                valor: usuario.promedio.toStringAsFixed(1),
                etiqueta: '${usuario.totalCalificaciones} calificación(es)',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Anillo de progreso suave (sin trazos de borde, solo el arco).
class AnilloProgreso extends StatelessWidget {
  const AnilloProgreso({
    super.key,
    required this.progreso,
    required this.child,
    this.tamano = 74,
    this.grosor = 7,
    this.color = PerfilColores.gold,
  });

  final double progreso;
  final Widget child;
  final double tamano;
  final double grosor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progreso.clamp(0, 1)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, valor, _) => SizedBox.square(
        dimension: tamano,
        child: CustomPaint(
          painter: _ArcoPainter(valor, grosor, color),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _ArcoPainter extends CustomPainter {
  _ArcoPainter(this.valor, this.grosor, this.color);
  final double valor;
  final double grosor;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final area = rect.deflate(grosor / 2);
    final fondo = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(area, 0, math.pi * 2, false, fondo);
    final arco = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [PerfilColores.goldSuave, color, PerfilColores.amber],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(area, -math.pi / 2, math.pi * 2 * valor, false, arco);
  }

  @override
  bool shouldRepaint(_ArcoPainter old) => old.valor != valor || old.color != color;
}

/// Tarjeta de nivel: anillo dorado + puntos + siguiente premio. Sin bordes.
class NivelPuntos extends StatelessWidget {
  const NivelPuntos({super.key, required this.puntos, this.onTap});
  final int puntos;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nivel = Gamificacion.nivel(puntos);
    final siguiente = Gamificacion.siguienteNivel(puntos);
    final progreso = siguiente == null
        ? 1.0
        : ((puntos - nivel.puntos) / (siguiente.puntos - nivel.puntos)).clamp(0.0, 1.0);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              colors: [Color(0xFF2A3A6E), PerfilColores.panel],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              AnilloProgreso(
                progreso: progreso,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [nivel.color.withValues(alpha: 0.95), nivel.color.withValues(alpha: 0.6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(nivel.icono, color: Colors.white, size: 26),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivel ${nivel.nombre}',
                      style: const TextStyle(
                        color: PerfilColores.softBlue,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$puntos',
                          style: const TextStyle(
                            color: PerfilColores.gold,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'puntos',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: PerfilColores.gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        siguiente == null
                            ? '¡Nivel máximo alcanzado!'
                            : 'Faltan ${siguiente.puntos - puntos} para ${siguiente.nombre}',
                        style: const TextStyle(
                          color: PerfilColores.goldSuave,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: PerfilColores.softBlue),
            ],
          ),
        ),
      ),
    );
  }
}

/// Insignia en forma de píldora suave, sin bordes.
class InsigniaChip extends StatelessWidget {
  const InsigniaChip({super.key, required this.codigo, this.bloqueada = false});
  final String codigo;
  final bool bloqueada;

  @override
  Widget build(BuildContext context) {
    final i = Gamificacion.insignia(codigo);
    final nombre = i?.nombre ?? codigo.replaceAll('_', ' ');
    return Tooltip(
      message: i?.descripcion ?? nombre,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
        decoration: BoxDecoration(
          color: bloqueada
              ? Colors.white.withValues(alpha: 0.04)
              : PerfilColores.gold.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: bloqueada
                    ? null
                    : const LinearGradient(colors: [PerfilColores.gold, PerfilColores.amber]),
                color: bloqueada ? Colors.white.withValues(alpha: 0.06) : null,
              ),
              child: Icon(
                bloqueada ? Icons.lock_rounded : (i?.icono ?? Icons.workspace_premium_rounded),
                size: 14,
                color: bloqueada ? Colors.white30 : PerfilColores.navy,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              nombre,
              style: TextStyle(
                color: bloqueada ? Colors.white38 : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Insignia que se gana automáticamente al cumplir una meta (RF14).
class Insignia {
  const Insignia({
    required this.codigo,
    required this.nombre,
    required this.descripcion,
    required this.icono,
    required this.color,
    required this.cumple,
  });

  final String codigo;
  final String nombre;
  final String descripcion;
  final IconData icono;
  final Color color;
  final bool Function(Map<String, dynamic> stats) cumple;
}

/// Nivel / premio que se desbloquea por puntos.
class Premio {
  const Premio({
    required this.nombre,
    required this.puntos,
    required this.descripcion,
    required this.icono,
    required this.color,
  });

  final String nombre;
  final int puntos;
  final String descripcion;
  final IconData icono;
  final Color color;
}

int _n(Map<String, dynamic> s, String k) => (s[k] as num?)?.toInt() ?? 0;
double _d(Map<String, dynamic> s, String k) => (s[k] as num?)?.toDouble() ?? 0;

class Gamificacion {
  static final List<Insignia> insignias = [
    Insignia(
      codigo: 'novato_solidario',
      nombre: 'Novato solidario',
      descripcion: 'Te uniste a la comunidad Favores USC.',
      icono: Icons.emoji_people_rounded,
      color: const Color(0xFF64748B),
      cumple: (_) => true,
    ),
    Insignia(
      codigo: 'primer_favor',
      nombre: 'Primer favor',
      descripcion: 'Completaste tu primer favor.',
      icono: Icons.volunteer_activism_rounded,
      color: const Color(0xFF2563EB),
      cumple: (s) => _n(s, 'favoresCompletados') >= 1,
    ),
    Insignia(
      codigo: 'mano_amiga',
      nombre: 'Mano amiga',
      descripcion: 'Completaste 5 favores.',
      icono: Icons.handshake_rounded,
      color: const Color(0xFF7C3AED),
      cumple: (s) => _n(s, 'favoresCompletados') >= 5,
    ),
    Insignia(
      codigo: 'heroe_usc',
      nombre: 'Héroe USC',
      descripcion: 'Completaste 10 favores.',
      icono: Icons.shield_rounded,
      color: const Color(0xFFDC2626),
      cumple: (s) => _n(s, 'favoresCompletados') >= 10,
    ),
    Insignia(
      codigo: 'buen_samaritano',
      nombre: 'Buen samaritano',
      descripcion: 'Devolviste tu primer objeto perdido.',
      icono: Icons.inventory_2_rounded,
      color: const Color(0xFF059669),
      cumple: (s) => _n(s, 'objetosDevueltos') >= 1,
    ),
    Insignia(
      codigo: 'detective',
      nombre: 'Detective del campus',
      descripcion: 'Devolviste 5 objetos perdidos.',
      icono: Icons.search_rounded,
      color: const Color(0xFF0D9488),
      cumple: (s) => _n(s, 'objetosDevueltos') >= 5,
    ),
    Insignia(
      codigo: 'cinco_estrellas',
      nombre: 'Cinco estrellas',
      descripcion: 'Promedio de 4.5 o más con al menos 3 calificaciones.',
      icono: Icons.star_rounded,
      color: const Color(0xFFF59E0B),
      cumple: (s) =>
          _n(s, 'totalCalificaciones') >= 3 && _d(s, 'promedio') >= 4.5,
    ),
    Insignia(
      codigo: 'comunidad_activa',
      nombre: 'Comunidad activa',
      descripcion: 'Publicaste 5 favores.',
      icono: Icons.campaign_rounded,
      color: const Color(0xFFEA580C),
      cumple: (s) => _n(s, 'favoresPedidos') >= 5,
    ),
    Insignia(
      codigo: 'leyenda',
      nombre: 'Leyenda USC',
      descripcion: 'Alcanzaste 500 puntos.',
      icono: Icons.workspace_premium_rounded,
      color: const Color(0xFFB45309),
      cumple: (s) => _n(s, 'puntos') >= 500,
    ),
  ];

  static const List<Premio> premios = [
    Premio(
      nombre: 'Bronce',
      puntos: 0,
      descripcion: 'Nivel inicial de la comunidad.',
      icono: Icons.military_tech_outlined,
      color: Color(0xFFB87333),
    ),
    Premio(
      nombre: 'Plata',
      puntos: 50,
      descripcion: 'Marco plateado en tu perfil público.',
      icono: Icons.military_tech_rounded,
      color: Color(0xFF94A3B8),
    ),
    Premio(
      nombre: 'Oro',
      puntos: 150,
      descripcion: 'Marco dorado en tu perfil público.',
      icono: Icons.emoji_events_rounded,
      color: Color(0xFFF5B301),
    ),
    Premio(
      nombre: 'Platino',
      puntos: 300,
      descripcion: 'Marco celeste y diamante en el ranking.',
      icono: Icons.diamond_outlined,
      color: Color(0xFF38BDF8),
    ),
    Premio(
      nombre: 'Diamante',
      puntos: 600,
      descripcion: 'Máximo reconocimiento de Favores USC.',
      icono: Icons.diamond_rounded,
      color: Color(0xFF8B5CF6),
    ),
  ];

  static Insignia? insignia(String codigo) {
    for (final i in insignias) {
      if (i.codigo == codigo) return i;
    }
    return null;
  }

  static Premio nivel(int puntos) {
    var actual = premios.first;
    for (final p in premios) {
      if (puntos >= p.puntos) actual = p;
    }
    return actual;
  }

  static Premio? siguienteNivel(int puntos) {
    for (final p in premios) {
      if (puntos < p.puntos) return p;
    }
    return null;
  }

  /// Devuelve la lista de insignias que corresponde según las estadísticas,
  /// conservando las que ya tenía (cada insignia se da una sola vez).
  static List<String> calcularInsignias(
    Map<String, dynamic> stats,
    List<String> actuales,
  ) {
    final resultado = [...actuales];
    for (final i in insignias) {
      if (!resultado.contains(i.codigo) && i.cumple(stats)) {
        resultado.add(i.codigo);
      }
    }
    return resultado;
  }

  /// Insignias nuevas ganadas tras un cambio.
  static List<String> nuevas(List<String> antes, List<String> despues) =>
      despues.where((c) => !antes.contains(c)).toList();
}

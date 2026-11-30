import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../models/favor_model.dart';
import '../../../widgets/app_image.dart';

/// Avatar de usuario: foto (Cloudinary o biblioteca) o, si no tiene,
/// sus iniciales sobre un círculo con los colores de la app.
class FavorAvatar extends StatelessWidget {
  const FavorAvatar({super.key, required this.foto, this.radius = 16, this.nombre = ''});

  final String foto;
  final double radius;
  final String nombre;

  static const _fondos = [
    [Color(0xFF111B43), Color(0xFF28365F)],
    [Color(0xFFE9CB8B), Color(0xFFF5B301)],
    [Color(0xFF28365F), Color(0xFF4A5C93)],
    [Color(0xFFF7E8C4), Color(0xFFE9CB8B)],
  ];

  String get _iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return '';
    final primera = partes.first.characters.first;
    final segunda = partes.length > 1 ? partes[1].characters.first : '';
    return (primera + segunda).toUpperCase();
  }

  Widget _respaldo() {
    final ini = _iniciales;
    final paleta = _fondos[nombre.trim().toLowerCase().hashCode.abs() % _fondos.length];
    final claro = paleta.first.computeLuminance() > 0.4;
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: paleta,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: ini.isEmpty
          ? Icon(Icons.person_rounded, size: radius, color: claro ? AppTheme.primaryColor : AppTheme.accentColor)
          : Text(
              ini,
              style: TextStyle(
                color: claro ? AppTheme.primaryColor : AppTheme.accentColor,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.72,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = foto.trim();
    Widget contenido;
    if (url.isEmpty) {
      contenido = _respaldo();
    } else if (url.startsWith('lib:')) {
      contenido = AppImage(url, width: radius * 2, height: radius * 2, mostrarNombre: false);
    } else {
      contenido = CachedNetworkImage(
        imageUrl: url,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        placeholder: (_, _) => _respaldo(),
        errorWidget: (_, _, _) => _respaldo(),
      );
    }
    return SizedBox.square(dimension: radius * 2, child: ClipOval(child: contenido));
  }
}

class FavorProgreso extends StatelessWidget {
  const FavorProgreso({super.key, required this.favor});

  final FavorModel favor;

  @override
  Widget build(BuildContext context) {
    if (favor.esCancelado) return const Text('Favor cancelado');
    final paso = favor.esEntregado ? 2 : (favor.esAceptado ? 1 : 0);
    const etiquetas = ['Publicado', 'Aceptado', 'Entregado'];
    const iconos = [
      Icons.assignment_outlined,
      Icons.handshake_outlined,
      Icons.task_alt,
    ];
    const duracion = Duration(milliseconds: 250);

    return Semantics(
      label: 'Estado del favor: ${etiquetas[paso]}',
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, limites) => Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: limites.maxWidth * 2 / 3,
                  child: TweenAnimationBuilder<double>(
                    duration: duracion,
                    tween: Tween(begin: 0, end: paso / 2),
                    builder: (_, valor, _) => LinearProgressIndicator(
                      value: valor,
                      color: AppTheme.primaryColor,
                      backgroundColor: AppTheme.doradoSuave,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < iconos.length; i++)
                      Expanded(
                        child: Center(
                          child: AnimatedContainer(
                            duration: duracion,
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i <= paso
                                  ? AppTheme.primaryColor
                                  : AppTheme.doradoSuave,
                            ),
                            child: Icon(
                              iconos[i],
                              size: 18,
                              color: i <= paso
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < etiquetas.length; i++)
                Expanded(
                  child: Text(
                    etiquetas[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: i == paso
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/app_theme.dart';
import 'app_image.dart';

/// Imagen elegida por el usuario: archivo del celular o imagen de la
/// biblioteca integrada (`lib:clave`).
class ImagenSeleccionada {
  const ImagenSeleccionada.archivo(File this.archivo) : lib = null;
  const ImagenSeleccionada.biblioteca(String this.lib) : archivo = null;

  final File? archivo;
  final String? lib;

  bool get esBiblioteca => lib != null;
}

/// Muestra la hoja para elegir el origen: cámara, galería o biblioteca.
Future<ImagenSeleccionada?> elegirImagen(
  BuildContext context, {
  String titulo = 'Agregar imagen',
  String? categoriaInicial,
}) async {
  final origen = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _OpcionOrigen(
                  icono: Icons.photo_camera_rounded,
                  texto: 'Cámara',
                  onTap: () => Navigator.pop(ctx, 'camara'),
                ),
                const SizedBox(width: 10),
                _OpcionOrigen(
                  icono: Icons.photo_library_rounded,
                  texto: 'Galería',
                  onTap: () => Navigator.pop(ctx, 'galeria'),
                ),
                const SizedBox(width: 10),
                _OpcionOrigen(
                  icono: Icons.collections_rounded,
                  texto: 'Biblioteca\nde la app',
                  dorado: true,
                  onTap: () => Navigator.pop(ctx, 'biblioteca'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (origen == null || !context.mounted) return null;

  if (origen == 'biblioteca') {
    final clave = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _BibliotecaSheet(categoriaInicial: categoriaInicial),
    );
    return clave == null ? null : ImagenSeleccionada.biblioteca(clave);
  }

  try {
    final picked = await ImagePicker().pickImage(
      source: origen == 'camara' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null) return null;
    // Cualquier formato se comprime luego a JPG; aquí solo validamos el peso.
    final bytes = await picked.length();
    final error = bytes <= 0 || bytes > 15 * 1024 * 1024
        ? 'La imagen está vacía o es demasiado pesada.'
        : null;
    if (error != null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      }
      return null;
    }
    return ImagenSeleccionada.archivo(File(picked.path));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir la imagen. Revisa los permisos.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
    return null;
  }
}

class _OpcionOrigen extends StatelessWidget {
  const _OpcionOrigen({
    required this.icono,
    required this.texto,
    required this.onTap,
    this.dorado = false,
  });

  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  final bool dorado;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        height: 104,
        decoration: BoxDecoration(
          color: dorado ? AppTheme.doradoClaro : AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: AppTheme.primaryColor, size: 30),
            const SizedBox(height: 8),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: AppTheme.primaryColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BibliotecaSheet extends StatefulWidget {
  const _BibliotecaSheet({this.categoriaInicial});
  final String? categoriaInicial;

  @override
  State<_BibliotecaSheet> createState() => _BibliotecaSheetState();
}

class _BibliotecaSheetState extends State<_BibliotecaSheet> {
  late String _categoria = widget.categoriaInicial ?? 'Todas';

  @override
  Widget build(BuildContext context) {
    final categorias = ['Todas', ...BibliotecaImagenes.categorias];
    final imagenes = BibliotecaImagenes.todas
        .where((i) => _categoria == 'Todas' || i.categoria == _categoria)
        .toList();
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Biblioteca de imágenes',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 2, 20, 10),
            child: Text(
              'Elige una imagen para tu publicación, sin gastar datos.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in categorias)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c),
                      selected: c == _categoria,
                      selectedColor: AppTheme.primaryColor,
                      labelStyle: TextStyle(
                        color: c == _categoria ? Colors.white : AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                      showCheckmark: false,
                      side: BorderSide.none,
                      backgroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      onSelected: (_) => setState(() => _categoria = c),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: imagenes.length,
              itemBuilder: (context, i) {
                final img = imagenes[i];
                return InkWell(
                  onTap: () => Navigator.pop(context, img.url),
                  borderRadius: BorderRadius.circular(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        TarjetaBiblioteca(imagen: img),
                        if (img.asset != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              color: Colors.black45,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                img.nombre,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Vista previa de una imagen seleccionada (archivo o biblioteca).
class VistaImagenSeleccionada extends StatelessWidget {
  const VistaImagenSeleccionada({
    super.key,
    required this.imagen,
    this.width,
    this.height,
  });

  final ImagenSeleccionada imagen;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (imagen.esBiblioteca) {
      return AppImage(imagen.lib!, width: width, height: height);
    }
    return Image.file(
      imagen.archivo!,
      width: width,
      height: height,
      fit: BoxFit.cover,
    );
  }
}

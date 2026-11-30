import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Imagen de la biblioteca integrada en la app (RF04: "biblioteca ofrecida").
/// Se guarda en Firestore como `lib:<clave>` y se dibuja localmente, sin
/// necesidad de subirla, así carga al instante en cualquier celular.
class ImagenBiblioteca {
  const ImagenBiblioteca({
    required this.clave,
    required this.nombre,
    required this.categoria,
    this.icono,
    this.asset,
    required this.colores,
  });

  final String clave;
  final String nombre;
  final String categoria;
  final IconData? icono;
  final String? asset;
  final List<Color> colores;

  String get url => 'lib:$clave';
}

class BibliotecaImagenes {
  static const _azul = [Color(0xFF111B43), Color(0xFF28365F)];
  static const _dorado = [Color(0xFFF7E8C4), Color(0xFFE9CB8B)];
  static const _verde = [Color(0xFF065F46), Color(0xFF10B981)];
  static const _rojo = [Color(0xFF9F1239), Color(0xFFF43F5E)];
  static const _morado = [Color(0xFF4C1D95), Color(0xFF8B5CF6)];
  static const _naranja = [Color(0xFF9A3412), Color(0xFFFB923C)];
  static const _cian = [Color(0xFF155E75), Color(0xFF22D3EE)];

  static const List<ImagenBiblioteca> todas = [
    // Fotos reales
    ImagenBiblioteca(clave: 'foto_llaves', nombre: 'Llaves', categoria: 'Objetos', asset: 'assets/images/objetos_llaves_demo.png', colores: _dorado),
    ImagenBiblioteca(clave: 'foto_cartera', nombre: 'Cartera', categoria: 'Objetos', asset: 'assets/images/objetos_cartera_demo.png', colores: _rojo),
    // Académico
    ImagenBiblioteca(clave: 'apuntes', nombre: 'Apuntes', categoria: 'Académico', icono: Icons.description_rounded, colores: _azul),
    ImagenBiblioteca(clave: 'libro', nombre: 'Libro', categoria: 'Académico', icono: Icons.menu_book_rounded, colores: _morado),
    ImagenBiblioteca(clave: 'calculadora', nombre: 'Calculadora', categoria: 'Académico', icono: Icons.calculate_rounded, colores: _cian),
    ImagenBiblioteca(clave: 'fotocopias', nombre: 'Fotocopias', categoria: 'Académico', icono: Icons.print_rounded, colores: _azul),
    ImagenBiblioteca(clave: 'tutoria', nombre: 'Tutoría', categoria: 'Académico', icono: Icons.school_rounded, colores: _dorado),
    ImagenBiblioteca(clave: 'laptop', nombre: 'Portátil', categoria: 'Académico', icono: Icons.laptop_mac_rounded, colores: _azul),
    ImagenBiblioteca(clave: 'materiales', nombre: 'Materiales', categoria: 'Académico', icono: Icons.architecture_rounded, colores: _naranja),
    // Servicios
    ImagenBiblioteca(clave: 'domicilio', nombre: 'Domicilio', categoria: 'Servicios', icono: Icons.delivery_dining_rounded, colores: _naranja),
    ImagenBiblioteca(clave: 'comida', nombre: 'Comida', categoria: 'Servicios', icono: Icons.lunch_dining_rounded, colores: _rojo),
    ImagenBiblioteca(clave: 'cafe', nombre: 'Café', categoria: 'Servicios', icono: Icons.local_cafe_rounded, colores: _dorado),
    ImagenBiblioteca(clave: 'fila', nombre: 'Cuidar puesto', categoria: 'Servicios', icono: Icons.groups_rounded, colores: _morado),
    ImagenBiblioteca(clave: 'transporte', nombre: 'Transporte', categoria: 'Servicios', icono: Icons.directions_car_rounded, colores: _cian),
    ImagenBiblioteca(clave: 'acompanar', nombre: 'Acompañamiento', categoria: 'Servicios', icono: Icons.directions_walk_rounded, colores: _verde),
    // Objetos
    ImagenBiblioteca(clave: 'celular', nombre: 'Celular', categoria: 'Objetos', icono: Icons.smartphone_rounded, colores: _azul),
    ImagenBiblioteca(clave: 'audifonos', nombre: 'Audífonos', categoria: 'Objetos', icono: Icons.headphones_rounded, colores: _morado),
    ImagenBiblioteca(clave: 'cargador', nombre: 'Cargador', categoria: 'Objetos', icono: Icons.cable_rounded, colores: _cian),
    ImagenBiblioteca(clave: 'mochila', nombre: 'Mochila', categoria: 'Objetos', icono: Icons.backpack_rounded, colores: _naranja),
    ImagenBiblioteca(clave: 'carnet', nombre: 'Carnet', categoria: 'Objetos', icono: Icons.badge_rounded, colores: _verde),
    ImagenBiblioteca(clave: 'billetera', nombre: 'Billetera', categoria: 'Objetos', icono: Icons.account_balance_wallet_rounded, colores: _dorado),
    ImagenBiblioteca(clave: 'botella', nombre: 'Termo / botella', categoria: 'Objetos', icono: Icons.water_drop_rounded, colores: _cian),
    ImagenBiblioteca(clave: 'paraguas', nombre: 'Sombrilla', categoria: 'Objetos', icono: Icons.umbrella_rounded, colores: _morado),
    ImagenBiblioteca(clave: 'gafas', nombre: 'Gafas', categoria: 'Objetos', icono: Icons.visibility_rounded, colores: _azul),
    ImagenBiblioteca(clave: 'reloj', nombre: 'Reloj', categoria: 'Objetos', icono: Icons.watch_rounded, colores: _rojo),
    ImagenBiblioteca(clave: 'ropa', nombre: 'Chaqueta / ropa', categoria: 'Objetos', icono: Icons.checkroom_rounded, colores: _verde),
    ImagenBiblioteca(clave: 'llaves', nombre: 'Llaves (ícono)', categoria: 'Objetos', icono: Icons.key_rounded, colores: _dorado),
    ImagenBiblioteca(clave: 'usb', nombre: 'Memoria USB', categoria: 'Objetos', icono: Icons.usb_rounded, colores: _naranja),
    ImagenBiblioteca(clave: 'otro', nombre: 'Otro', categoria: 'Objetos', icono: Icons.category_rounded, colores: _azul),
  ];

  static ImagenBiblioteca? buscar(String url) {
    if (!url.startsWith('lib:')) return null;
    final clave = url.substring(4);
    for (final i in todas) {
      if (i.clave == clave) return i;
    }
    return null;
  }

  static List<String> get categorias =>
      todas.map((e) => e.categoria).toSet().toList();
}

/// Muestra cualquier imagen de la app: URL de Cloudinary o `lib:` de la
/// biblioteca integrada.
class AppImage extends StatelessWidget {
  const AppImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.mostrarNombre = true,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;
  final bool mostrarNombre;

  @override
  Widget build(BuildContext context) {
    final lib = BibliotecaImagenes.buscar(url);
    if (lib != null) {
      return SizedBox(
        width: width,
        height: height,
        child: TarjetaBiblioteca(imagen: lib, fit: fit, mostrarNombre: mostrarNombre),
      );
    }
    final vacio = placeholder ??
        Container(
          width: width,
          height: height,
          color: const Color(0xFFE2E8F0),
          child: const Icon(Icons.image_outlined, color: Color(0xFF94A3B8)),
        );
    if (url.trim().isEmpty) return vacio;
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      placeholder: (_, _) => Container(
        width: width,
        height: height,
        color: const Color(0xFFF1F5F9),
        child: const Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      errorWidget: (_, _, _) => vacio,
    );
  }
}

class TarjetaBiblioteca extends StatelessWidget {
  const TarjetaBiblioteca({
    super.key,
    required this.imagen,
    this.fit = BoxFit.cover,
    this.mostrarNombre = true,
  });

  final ImagenBiblioteca imagen;
  final BoxFit fit;
  final bool mostrarNombre;

  @override
  Widget build(BuildContext context) {
    if (imagen.asset != null) {
      return Image.asset(imagen.asset!, fit: fit);
    }
    final claro = imagen.colores.last.computeLuminance() > 0.5;
    final frente = claro ? const Color(0xFF111B43) : Colors.white;
    return LayoutBuilder(
      builder: (context, c) {
        final lado = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 120.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: imagen.colores,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -lado * 0.15,
                bottom: -lado * 0.15,
                child: Icon(
                  imagen.icono,
                  size: lado * 0.9,
                  color: frente.withValues(alpha: 0.10),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(imagen.icono, size: lado * 0.38, color: frente),
                    if (mostrarNombre && lado > 70) ...[
                      SizedBox(height: lado * 0.04),
                      Text(
                        imagen.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: frente,
                          fontWeight: FontWeight.w800,
                          fontSize: (lado * 0.10).clamp(10, 18),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_theme.dart';
import '../../models/objeto_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/objeto_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_image.dart';
import 'objeto_detalle_screen.dart';
import 'reportar_objeto_screen.dart';

/// Pantalla Principal de Artículos Perdidos y Encontrados (RF10, RF11, RF12, RF13)
/// Ajustada al Mockup visual (image12.png) y especificaciones:
/// - Pestañas limpias "Perdidos" / "Encontrados"
/// - Se removió el cuadro redundante de "perdido & encontrado"
/// - Botón "+ Reportar Objeto" CENTRADO en la parte inferior
class ArticulosScreen extends ConsumerStatefulWidget {
  const ArticulosScreen({super.key});

  @override
  ConsumerState<ArticulosScreen> createState() => _ArticulosScreenState();
}

class _ArticulosScreenState extends ConsumerState<ArticulosScreen> {
  String _tabActiva = 'perdido'; // 'perdido' | 'encontrado' | 'todos'
  bool _buscando = false;
  String _consulta = '';

  String _normalizar(String valor) => valor.toLowerCase()
      .replaceAll('á', 'a').replaceAll('é', 'e').replaceAll('í', 'i')
      .replaceAll('ó', 'o').replaceAll('ú', 'u');

  Widget _listaObjetos(List<ObjetoModel> objetos, String miUid) {
    final objetosConMuestras = objetos;
    final palabras = _normalizar(_consulta).split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final objetosFiltrados = objetosConMuestras.where((objeto) {
      if (_tabActiva != 'todos' && objeto.tipo.toLowerCase() != _tabActiva) return false;
      final texto = _normalizar([
        objeto.titulo, objeto.descripcion, objeto.lugarCampus, objeto.dondeQuedo,
      ].join(' '));
      return palabras.every(texto.contains);
    }).toList();

    if (objetosFiltrados.isEmpty) {
      if (palabras.isNotEmpty) {
        return const Center(child: Text('No hay coincidencias en esta sección.'));
      }
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _tabActiva == 'perdido'
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              _tabActiva == 'perdido'
                  ? 'No hay objetos perdidos reportados.'
                  : 'No hay objetos encontrados reportados.',
              style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      key: ValueKey(_tabActiva),
      primary: false,
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 84),
      itemCount: objetosFiltrados.length,
      itemBuilder: (context, index) =>
          _buildObjetoCard(objetosFiltrados[index], miUid),
    );
  }

  @override
  Widget build(BuildContext context) {
    final objetosAsync = ref.watch(objetosStreamProvider);
    final user = AuthService().currentUser;
    final miUid = user?.uid ?? '';

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        centerTitle: true,
        // Depende de esta ruta: como pestaña no lleva flecha aunque haya
        // otra pantalla abierta encima.
        leading: (ModalRoute.of(context)?.canPop ?? false)
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: Color(0xFF1E293B),
                  size: 20,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: _buscando ? TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Objeto o lugar'),
          onChanged: (texto) => setState(() => _consulta = texto),
        ) : const Text(
          'Artículos',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: _buscando ? 'Cerrar búsqueda' : 'Buscar objeto',
            icon: Icon(_buscando ? Icons.close : Icons.search, color: const Color(0xFF1E293B)),
            onPressed: () {
              setState(() {
                _buscando = !_buscando;
                _consulta = '';
              });
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),

          // 1. Selector de Pestañas Perdidos vs Encontrados (image12.png)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 52,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF2F7),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildTabButton(
                      titulo: 'Perdidos',
                      icono: Icons.search_off_rounded,
                      colorActivo: const Color(0xFFEF4444),
                      esActivo: _tabActiva == 'perdido',
                      onTap: () {
                        setState(() => _tabActiva = 'perdido');
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _buildTabButton(
                      titulo: 'Encontrados',
                      icono: Icons.check_circle_outline_rounded,
                      colorActivo: const Color(0xFF10B981),
                      esActivo: _tabActiva == 'encontrado',
                      onTap: () {
                        setState(() => _tabActiva = 'encontrado');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // 2. Encabezado "Reportes Recientes"
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Reportes Recientes',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _tabActiva = 'todos');
                  },
                  child: const Text(
                    'Ver todo',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // 3. Lista de Tarjetas de Objetos (image12.png)
          if (objetosAsync.hasError)
            Center(
              child: TextButton(
                onPressed: () => ref.invalidate(objetosStreamProvider),
                child: const Text('Reintentar cargar reportes'),
              ),
            )
          else if (objetosAsync.isLoading)
            const LinearProgressIndicator(),
          Expanded(
            child: _listaObjetos(objetosAsync.valueOrNull ?? const [], miUid),
          ),
        ],
      ),
      // 4. Botón Reportar Objeto CENTRADO EN LA PARTE INFERIOR (Especificación del documento)
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ElevatedButton.icon(
          onPressed: () {
            Navigator.push<bool>(
              context,
              MaterialPageRoute<bool>(
                builder: (_) => const ReportarObjetoScreen(),
              ),
            ).then((publicado) {
              if (publicado == true && mounted) {
                setState(() => _tabActiva = 'todos');
              }
            });
          },
          icon: const Icon(Icons.add, color: Colors.white, size: 22),
          label: const Text(
            'Reportar Objeto',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            elevation: 5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            minimumSize: const Size(0, 52),
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String titulo,
    required IconData icono,
    required Color colorActivo,
    required bool esActivo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: esActivo ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: esActivo
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icono,
              size: 18,
              color: esActivo ? colorActivo : const Color(0xFF64748B),
            ),
            const SizedBox(width: 8),
            Text(
              titulo,
              style: TextStyle(
                fontSize: 14,
                fontWeight: esActivo ? FontWeight.bold : FontWeight.w500,
                color: esActivo
                    ? const Color(0xFF1E293B)
                    : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _autorVisible(ObjetoModel objeto) {
    final nombre = objeto.nombreDueno.trim();
    const nombresGenericos = {'', 'estudiante', 'estudiante usc'};
    return nombresGenericos.contains(nombre.toLowerCase()) ? null : nombre;
  }

  Widget _fotoObjeto(ObjetoModel objeto, {BoxFit fit = BoxFit.cover}) {
    final url = objeto.urlFoto.trim();
    return url.isEmpty
        ? _buildPlaceholderFoto(objeto)
        : AppImage(url, fit: fit, mostrarNombre: false, placeholder: _buildPlaceholderFoto(objeto));
  }

  void _mostrarDetalle(ObjetoModel objeto, String miUid) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ObjetoDetalleScreen(idObjeto: objeto.id)),
    );
  }

  Widget _buildObjetoCard(ObjetoModel objeto, String miUid) {
    final esPerdido = objeto.esPerdido;
    // Nombre real y actual del perfil de quien publicó.
    final perfil = ref.watch(perfilUsuarioProvider(objeto.idDueno)).valueOrNull;
    final autor = (perfil?.nombre.isNotEmpty ?? false) ? perfil!.nombre : _autorVisible(objeto);
    final badgeBg = esPerdido
        ? const Color(0xFFFFE4E6)
        : const Color(0xFFD1FAE5);
    final badgeText = esPerdido
        ? const Color(0xFFE11D48)
        : const Color(0xFF059669);

    return InkWell(
      onTap: () => _mostrarDetalle(objeto, miUid),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Miniatura de imagen
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 88,
                height: 88,
                child: _fotoObjeto(objeto),
              ),
            ),
            const SizedBox(width: 14),

            // 2. Información del objeto
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badge Tipo (PERDIDO / ENCONTRADO)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          esPerdido ? 'PERDIDO' : 'ENCONTRADO',
                          style: TextStyle(
                            color: badgeText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // Badge de estado si no está en 'Publicado'
                      if (!objeto.esPublicado)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: objeto.esEntregado
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            objeto.estadoActual,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: objeto.esEntregado
                                  ? const Color(0xFF475569)
                                  : const Color(0xFFD97706),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Título
                  Text(
                    objeto.titulo,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),

                  // Ubicación del Campus (Pin icon)
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 14,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          objeto.lugarCampus,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  if (objeto.esEncontrado && objeto.dondeQuedo.isNotEmpty) ...[
                    Text(
                      objeto.dondeQuedo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],

                  Text(
                    objeto.idDueno == miUid ? 'Tu reporte' : 'Por ${autor ?? 'Estudiante USC'}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: objeto.idDueno == miUid ? FontWeight.w700 : null,
                      color: objeto.idDueno == miUid ? AppTheme.primaryColor : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderFoto(ObjetoModel objeto) {
    Color colorFondo;
    switch (objeto.etiquetaColor.toLowerCase()) {
      case 'rojo':
        colorFondo = const Color(0xFFFEE2E2);
        break;
      case 'verde':
        colorFondo = const Color(0xFFDCFCE7);
        break;
      case 'azul':
        colorFondo = const Color(0xFFDBEAFE);
        break;
      case 'amarillo':
        colorFondo = const Color(0xFFFEF3C7);
        break;
      case 'morado':
        colorFondo = const Color(0xFFEDE9FE);
        break;
      default:
        colorFondo = const Color(0xFFF1F5F9);
    }

    return Container(
      color: colorFondo,
      child: Center(
        child: Icon(
          objeto.esPerdido
              ? Icons.search_off_rounded
              : Icons.check_circle_outline_rounded,
          color: AppTheme.primaryColor,
          size: 32,
        ),
      ),
    );
  }
}

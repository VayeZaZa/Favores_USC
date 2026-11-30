import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../models/favor_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/favor_provider.dart';
import '../../widgets/app_image.dart';
import '../home/notificaciones_screen.dart';
import '../perfil/premios_screen.dart';
import '../../utils/favor_load_failure.dart';
import 'widgets/favor_load_error.dart';
import 'widgets/favor_presentacion.dart';
import 'crear_favor_screen.dart';
import 'favor_detail_screen.dart';
import '../../widgets/avatar_usuario.dart';
import '../objetos/articulos_screen.dart';

/// Feed Paginado de Favores ajustado 100% al Mockup (image7.png) y especificaciones del documento
class FavoresFeedScreen extends ConsumerStatefulWidget {
  const FavoresFeedScreen({super.key});

  @override
  ConsumerState<FavoresFeedScreen> createState() => _FavoresFeedScreenState();
}

class _FavoresFeedScreenState extends ConsumerState<FavoresFeedScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          ref.read(favoresFeedProvider).error == null) {
        ref.read(favoresFeedProvider.notifier).cargarMas();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(favoresFeedProvider);
    final currentUser = ref.watch(favorSesionUsuarioProvider).valueOrNull;
    final seguimiento = currentUser == null
        ? null
        : ref.watch(seguimientoFavorProvider(currentUser.uid));
    // Un favor sin autor no se puede aceptar ni validar: no se muestra.
    final favoresVisibles = feedState.favores
        .where(
          (favor) =>
              favor.idAutor.isNotEmpty &&
              (seguimiento == null ||
                  seguimiento.esPublicado ||
                  favor.id != seguimiento.id),
        )
        .toList();
    final resumen = currentUser == null
        ? null
        : ref.watch(resumenFavoresUsuarioProvider(currentUser.uid)).valueOrNull;
    if (currentUser != null) {
      ref.listen(resumenFavoresUsuarioProvider(currentUser.uid), (
        _,
        siguiente,
      ) {
        siguiente.whenOrNull(
          error: (error, stack) {
            registrarErrorCargaFavor('resumen', error, stack);
          },
        );
      });
    }
    final nombrePerfil = (resumen?['nombre'] ?? resumen?['display_name'])
        ?.toString()
        .trim();
    final nombreAuth = currentUser?.displayName?.trim();
    final nombreCompleto = nombrePerfil != null && nombrePerfil.isNotEmpty
        ? nombrePerfil
        : nombreAuth != null &&
              nombreAuth.isNotEmpty &&
              !nombreAuth.contains('@')
        ? nombreAuth
        : 'Estudiante';
    final nombreUsuario = nombreCompleto.split(' ').first;
    final noLeidas = ref.watch(notificacionesNoLeidasProvider);
    final miPerfil = ref.watch(miPerfilProvider).valueOrNull;

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Saludo personalizado al usuario (Documento: ¡Hola David!)
            Text(
              '¡Hola, $nombreUsuario! 👋',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'Comunidad Universidad Santiago de Cali',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.emoji_events_outlined,
              color: AppTheme.primaryColor,
            ),
            tooltip: 'Premios y ranking',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PremiosScreen()),
            ),
          ),
          IconButton(
            style: IconButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
            icon: Badge(
              isLabelVisible: noLeidas > 0,
              label: Text('$noLeidas'),
              child: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
              ),
            ),
            tooltip: 'Notificaciones',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const NotificacionesScreen(),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(favoresFeedProvider.notifier).cargarInicial();
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _buildSectionCard(
                              icon: Icons.volunteer_activism_rounded,
                              title: 'Favores',
                              subtitle: 'Pide o brinda una mano',
                              colors: const [
                                AppTheme.primaryColor,
                                AppTheme.primaryLight,
                              ],
                              foreground: Colors.white,
                              onTap: () => ref
                                  .read(favoresFeedProvider.notifier)
                                  .cambiarFiltro('Todos'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildSectionCard(
                              icon: Icons.inventory_2_rounded,
                              title: 'Objetos',
                              subtitle: 'Perdidos y encontrados',
                              colors: const [
                                AppTheme.doradoClaro,
                                AppTheme.doradoSuave,
                              ],
                              foreground: AppTheme.primaryColor,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const ArticulosScreen(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Filtros rápidos de favores
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildCategoryChip(
                          'Todos',
                          Icons.grid_view_rounded,
                          feedState.filtroTipo,
                        ),
                        _buildCategoryChip(
                          'Apuntes',
                          Icons.description_outlined,
                          feedState.filtroTipo,
                        ),
                        _buildCategoryChip(
                          'Domicilio',
                          Icons.directions_bike_outlined,
                          feedState.filtroTipo,
                        ),
                        MenuAnchor(
                          builder: (context, controller, _) =>
                              _buildCategoryChip(
                                'Más filtros',
                                Icons.expand_more_rounded,
                                const [
                                      'Todos',
                                      'Apuntes',
                                      'Domicilio',
                                    ].contains(feedState.filtroTipo)
                                    ? ''
                                    : 'Más filtros',
                                onTap: controller.open,
                              ),
                          menuChildren: [
                            for (final tipo in AppConstants.tiposFavores)
                              if (tipo != 'Apuntes' && tipo != 'Domicilio')
                                MenuItemButton(
                                  leadingIcon: tipo == feedState.filtroTipo
                                      ? const Icon(Icons.check)
                                      : null,
                                  onPressed: () => ref
                                      .read(favoresFeedProvider.notifier)
                                      .cambiarFiltro(tipo),
                                  child: Text(tipo),
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Banner de Estadísticas (Gradiente Azul a Dorado del Mockup)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF111B43), Color(0xFF28365F)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blue.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  '${miPerfil?.favoresPedidos ?? (resumen?['favoresPedidos'] as num?)?.toInt() ?? 0}',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Mis Favores',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 35,
                            width: 1,
                            color: Colors.white30,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                FittedBox(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        (miPerfil?.promedio ?? 0)
                                            .toStringAsFixed(1),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(
                                        Icons.star,
                                        color: Colors.amber,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Calificación',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 35,
                            width: 1,
                            color: Colors.white30,
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const PremiosScreen(),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${miPerfil?.puntos ?? 0}',
                                    style: const TextStyle(
                                      color: AppTheme.accentColor,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Puntos',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 3. Encabezado "Favores Recientes"
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Favores Recientes',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        Text(
                          'Desliza para actualizar',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
            // 4. Lista Paginada de Tarjetas de Favor (Mockup UI)
            if (favoresVisibles.isEmpty && !feedState.isLoading)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                sliver: SliverList.list(
                  children: [
                    if (seguimiento != null)
                      _SeguimientoFavor(favor: seguimiento),
                    if (feedState.fallo != null || feedState.error != null)
                      FavorLoadError(
                        failure:
                            feedState.fallo ??
                            const FavorLoadFailure(
                              FavorLoadFailureKind.desconocido,
                              'No pudimos cargar los favores. Intenta de nuevo.',
                            ),
                        onRetry: () => ref
                            .read(favoresFeedProvider.notifier)
                            .cargarInicial(),
                      )
                    else ...[
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 64,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No hay favores disponibles en esta categoría.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                sliver: SliverList.builder(
                  itemCount:
                      favoresVisibles.length +
                      (seguimiento == null ? 0 : 1) +
                      (feedState.isLoading || feedState.error != null ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (seguimiento != null && index == 0) {
                      return _SeguimientoFavor(favor: seguimiento);
                    }
                    final indiceFavor = index - (seguimiento == null ? 0 : 1);
                    if (indiceFavor == favoresVisibles.length) {
                      if (feedState.error != null) {
                        return TextButton(
                          onPressed: () => ref
                              .read(favoresFeedProvider.notifier)
                              .cargarMas(),
                          child: const Text(
                            'No se cargaron más favores. Reintentar',
                          ),
                        );
                      }
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final favor = favoresVisibles[indiceFavor];
                    return _FavorCardMockup(favor: favor);
                  },
                ),
              ),
          ],
        ),
      ),
      // 5. Botón de Crear Favor CENTRADO ABAJO (Especificación explícita del documento)
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CrearFavorScreen()),
            );
          },
          icon: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
          label: const Text(
            'Crear Favor',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            elevation: 6,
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

  Widget _buildCategoryChip(
    String label,
    IconData icon,
    String filtroActual, {
    VoidCallback? onTap,
  }) {
    final isSelected = filtroActual == label;
    return InkWell(
      onTap:
          onTap ??
          () => ref.read(favoresFeedProvider.notifier).cambiarFiltro(label),
      borderRadius: BorderRadius.circular(25),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: isSelected ? null : AppTheme.sombraSuave,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF475569),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> colors,
    required Color foreground,
    required VoidCallback onTap,
  }) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 112),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: foreground, size: 25),
              const SizedBox(height: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: foreground.withValues(alpha: 0.85),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SeguimientoFavor extends StatelessWidget {
  const _SeguimientoFavor({required this.favor});

  final FavorModel favor;

  @override
  Widget build(BuildContext context) {
    final paso = favor.esEntregado ? 3 : (favor.esAceptado ? 2 : 1);
    final mensaje = switch (paso) {
      3 => 'Entrega confirmada',
      2 => 'Favor aceptado · coordinen el encuentro',
      _ => 'Esperando a que alguien acepte',
    };
    const duracion = Duration(milliseconds: 250);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.doradoClaro,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => FavorDetailScreen(favorId: favor.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.route_outlined,
                    size: 18,
                    color: AppTheme.primaryColor,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Seguimiento del favor',
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      favor.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              AnimatedSwitcher(
                duration: duracion,
                layoutBuilder: (actual, anteriores) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...anteriores, ?actual],
                ),
                child: Text(mensaje, key: ValueKey(paso)),
              ),
              if (favor.ubicacion.isNotEmpty)
                Text(
                  favor.ubicacion,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 10),
              FavorProgreso(favor: favor),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de Favor idéntica a la maqueta visual (image7.png)
class _FavorCardMockup extends StatelessWidget {
  final FavorModel favor;

  const _FavorCardMockup({required this.favor});

  @override
  Widget build(BuildContext context) {
    final hasImage = favor.urlFotos.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner de Imagen con Pills (Categoría arriba izq, Precio abajo der)
          Stack(
            children: [
              Container(
                height: 170,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  color: Color(0xFFE2E8F0),
                ),
                child: hasImage
                    ? AppImage(favor.urlFotos.first, fit: BoxFit.cover)
                    : Container(
                        color: AppTheme.primaryColor.withValues(alpha: 0.08),
                        child: const Icon(
                          Icons.volunteer_activism,
                          size: 48,
                          color: AppTheme.primaryColor,
                        ),
                      ),
              ),
              // Pill de Categoría (Azul arriba a la izquierda)
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    favor.tipo,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              // Pill de Precio (Blanco con texto verde abajo a la derecha)
              Positioned(
                bottom: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    '\$${NumberFormat("#,##0", "es_CO").format(favor.pago)}',
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Detalles del Favor (Título, Ubicación, Usuario y Botón Ver Favor)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título e Ícono de Bookmark
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        favor.titulo.isEmpty ? favor.descripcion : favor.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                    if (favor.urlFotos.length > 1)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 16,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${favor.urlFotos.length}',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                // Ubicación Fija del Campus (RNF04)
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        favor.ubicacion,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Fila Inferior: Avatar + Nombre + Tiempo + Botón Ver Favor
                Row(
                  children: [
                    AvatarUsuario(
                      uid: favor.idAutor,
                      radius: 18,
                      fotoRespaldo: favor.fotoAutor,
                      nombreRespaldo: favor.nombreAutor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            favor.nombreAutor.isEmpty
                                ? 'Estudiante USC'
                                : favor.nombreAutor,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          Text(
                            timeago.format(favor.fechaCreacion, locale: 'es'),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Botón "Ver Favor"
                    OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                FavorDetailScreen(favorId: favor.id),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide.none,
                        backgroundColor: const Color(0xFFF1F5F9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: const Text(
                        'Ver Favor',
                        style: TextStyle(
                          color: Color(0xFF334155),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

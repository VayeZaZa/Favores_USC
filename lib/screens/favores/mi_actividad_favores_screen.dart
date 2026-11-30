import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../models/favor_model.dart';
import '../../widgets/app_image.dart';
import '../../providers/favor_provider.dart';
import '../../utils/favor_load_failure.dart';
import 'widgets/favor_load_error.dart';
import 'crear_favor_screen.dart';
import 'favor_detail_screen.dart';
import '../widgets/confirmar_borrado.dart';

/// Actividad del módulo de Favores. No sustituye el perfil de usuario (RF15).
class MiActividadFavoresScreen extends ConsumerStatefulWidget {
  const MiActividadFavoresScreen({super.key, required this.usuarioId,
    this.recargar,
  });

  final String usuarioId;

  /// Avisa que la pestaña volvió a abrirse y hay que traer datos frescos.
  final Listenable? recargar;

  @override
  ConsumerState<MiActividadFavoresScreen> createState() =>
      _MiActividadFavoresState();
}

class _MiActividadFavoresState extends ConsumerState<MiActividadFavoresScreen> {
  final _scroll = ScrollController();
  final _favores = <FavorModel>[];
  String _filtro = 'Mis favores';
  DocumentSnapshot? _cursor;
  bool _cargando = false;
  bool _hayMas = true;
  FavorLoadFailure? _error;
  String? _accionId;
  int _generacion = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 200 && _error == null) _cargar();
    });
    _cargar(reiniciar: true);
    widget.recargar?.addListener(_refrescar);
  }

  void _refrescar() {
    if (mounted) _cargar(reiniciar: true);
  }

  @override
  void dispose() {
    widget.recargar?.removeListener(_refrescar);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _cargar({bool reiniciar = false}) async {
    if (!reiniciar && (_cargando || !_hayMas)) return;
    if (reiniciar) {
      _generacion++;
      _cursor = null;
      _favores.clear();
      _hayMas = true;
    }
    final generacion = _generacion;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final pagina = await ref
          .read(favorServiceProvider)
          .obtenerActividadPaginada(
            idUsuario: widget.usuarioId,
            filtro: _filtro,
            lastDocument: _cursor,
          );
      if (!mounted || generacion != _generacion) return;
      setState(() {
        _favores.addAll(
          pagina.docs.map(
            (doc) =>
                FavorModel.fromMap(doc.data() as Map<String, dynamic>, doc.id),
          ),
        );
        _cursor = pagina.docs.isEmpty ? _cursor : pagina.docs.last;
        _hayMas = pagina.docs.length == 10;
        _cargando = false;
      });
    } catch (e, stack) {
      if (!mounted || generacion != _generacion) return;
      registrarErrorCargaFavor('actividad', e, stack);
      setState(() {
        _cargando = false;
        _error = FavorLoadFailure.from(e);
      });
    }
  }

  Future<void> _gestionar(FavorModel favor, {required bool retirar}) async {
    if (_accionId != null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(retirar ? '¿Retirar este favor?' : '¿Volver a publicar?'),
        content: Text(
          retirar
              ? 'Dejará de aparecer en el inicio. Lo conservarás en tu actividad como cancelado.'
              : 'Volverá al inicio y comenzará un nuevo plazo de 24 horas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(retirar ? 'Retirar' : 'Republicar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    setState(() => _accionId = favor.id);
    try {
      final servicio = ref.read(favorServiceProvider);
      if (retirar) {
        await servicio.retirarFavor(favor.id, idAutor: widget.usuarioId);
      } else {
        await servicio.republicarFavor(favor.id, idAutor: widget.usuarioId);
      }
      if (!mounted) return;
      ref.invalidate(favoresFeedProvider);
      await _cargar(reiniciar: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _accionId = null);
    }
  }

  Future<void> _cancelarEnCurso(FavorModel favor) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cancelar el favor en curso?'),
        content: const Text(
          'Avisaremos a quien lo aceptó y el chat quedará en solo lectura.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cancelar favor'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _accionId = favor.id);
    try {
      await ref
          .read(favorServiceProvider)
          .cancelarFavorAutor(favor.id, idAutor: widget.usuarioId);
      if (!mounted) return;
      ref.invalidate(favoresFeedProvider);
      await _cargar(reiniciar: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _accionId = null);
    }
  }

  Future<void> _eliminar(FavorModel favor) async {
    if (_accionId != null) return;
    final confirmado = await confirmarBorradoPublicacion(
      context,
      tipo: 'favor',
      titulo: favor.titulo,
    );
    if (!confirmado || !mounted || _accionId != null) return;
    setState(() => _accionId = favor.id);
    try {
      await ref
          .read(favorServiceProvider)
          .eliminarFavor(favor.id, idAutor: widget.usuarioId);
      if (!mounted) return;
      ref.invalidate(favoresFeedProvider);
      await _cargar(reiniciar: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _accionId = null);
    }
  }

  static const _filtros = {
    'Mis favores': Icons.campaign_outlined,
    'Ayudando': Icons.handshake_outlined,
    'Finalizados': Icons.history_rounded,
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.surfaceColor,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      centerTitle: false,
      title: const Text(
        'Mis favores',
        style: TextStyle(
          color: Color(0xFF1E293B),
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Actualizar',
          icon: const Icon(Icons.refresh_rounded, color: AppTheme.primaryColor),
          onPressed: () => _cargar(reiniciar: true),
        ),
        const SizedBox(width: 6),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Container(
            height: 50,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFEDF2F7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final filtro in _filtros.entries)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        if (_filtro == filtro.key) return;
                        _filtro = filtro.key;
                        _cargar(reiniciar: true);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: _filtro == filtro.key
                              ? AppTheme.primaryColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              filtro.value,
                              size: 16,
                              color: _filtro == filtro.key
                                  ? AppTheme.accentColor
                                  : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                filtro.key == 'Finalizados'
                                    ? 'Historial'
                                    : filtro.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: _filtro == filtro.key
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: _filtro == filtro.key
                                      ? Colors.white
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _cargar(reiniciar: true),
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
              children: [
                if (_favores.isEmpty && !_cargando && _error == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 60,
                      horizontal: 24,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.volunteer_activism_outlined,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Todavía no hay favores en esta sección.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final favor in _favores) _tarjeta(favor),
                if (_cargando)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                if (_error != null) ...[
                  FavorLoadError(
                    failure: _error!,
                    onRetry: () => _cargar(reiniciar: _favores.isEmpty),
                  ),
                ] else if (_hayMas && !_cargando && _favores.isNotEmpty)
                  TextButton(
                    onPressed: _cargar,
                    child: const Text('Cargar más'),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    floatingActionButton: SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const CrearFavorScreen()),
          );
          if (mounted) await _cargar(reiniciar: true);
        },
        icon: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
        label: const Text(
          'Crear favor',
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

  (Color, Color) _coloresEstado(String estado) => switch (estado) {
    'Publicado' => (const Color(0xFFE0E7FF), AppTheme.primaryColor),
    'Aceptado' => (AppTheme.doradoClaro, const Color(0xFFB45309)),
    'Entregado' => (const Color(0xFFD1FAE5), const Color(0xFF059669)),
    _ => (const Color(0xFFFFE4E6), const Color(0xFFE11D48)),
  };

  Widget _tarjeta(FavorModel favor) {
    final propioPublicado =
        favor.idAutor == widget.usuarioId && favor.esPublicado;
    final vencido =
        propioPublicado &&
        DateTime.now().difference(favor.fechaCreacion) >=
            const Duration(hours: 24);
    final (fondo, texto) = _coloresEstado(favor.estado);
    Future<void> abrir() async {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => FavorDetailScreen(favorId: favor.id),
        ),
      );
      if (mounted) await _cargar(reiniciar: true);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: abrir,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox.square(
                        dimension: 64,
                        child: favor.urlFotos.isNotEmpty
                            ? AppImage(
                                favor.urlFotos.first,
                                mostrarNombre: false,
                              )
                            : Container(
                                color: AppTheme.primaryColor.withValues(
                                  alpha: 0.08,
                                ),
                                child: const Icon(
                                  Icons.volunteer_activism,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: fondo,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    favor.estado,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: texto,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '\$${NumberFormat('#,##0', 'es_CO').format(favor.pago)}',
                                style: const TextStyle(
                                  color: Color(0xFF10B981),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            favor.titulo.isEmpty
                                ? favor.descripcion
                                : favor.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  favor.ubicacion,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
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
                if (vencido)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.doradoClaro,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Han pasado 24 horas sin que alguien acepte. Puedes republicarlo o retirarlo.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _accion('Ver favor', Icons.visibility_outlined, abrir),
                    if (vencido)
                      _accion(
                        'Republicar',
                        Icons.refresh_rounded,
                        _accionId == null
                            ? () => _gestionar(favor, retirar: false)
                            : null,
                        principal: true,
                      ),
                    if (favor.idAutor == widget.usuarioId && favor.esAceptado)
                      _accion(
                        'Cancelar favor',
                        Icons.cancel_outlined,
                        _accionId == null
                            ? () => _cancelarEnCurso(favor)
                            : null,
                        peligro: true,
                      ),
                    if (propioPublicado)
                      _accion(
                        'Retirar',
                        Icons.archive_outlined,
                        _accionId == null
                            ? () => _gestionar(favor, retirar: true)
                            : null,
                      ),
                    if (favor.puedeEliminar(widget.usuarioId))
                      _accion(
                        'Borrar',
                        Icons.delete_outline_rounded,
                        _accionId == null ? () => _eliminar(favor) : null,
                        peligro: true,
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

  Widget _accion(
    String texto,
    IconData icono,
    VoidCallback? onTap, {
    bool principal = false,
    bool peligro = false,
  }) {
    final color = peligro ? AppTheme.errorColor : AppTheme.primaryColor;
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icono, size: 17),
      label: Text(texto),
      style: TextButton.styleFrom(
        foregroundColor: color,
        backgroundColor: principal
            ? AppTheme.accentColor
            : (peligro
                  ? AppTheme.errorColor.withValues(alpha: 0.07)
                  : AppTheme.surfaceColor),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../models/mensaje_model.dart';
import '../../models/objeto_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_provider.dart';
import '../../providers/objeto_provider.dart';
import '../../providers/favor_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_image.dart';
import '../../widgets/selector_imagen.dart';
import '../favores/favor_detail_screen.dart';
import '../favores/widgets/favor_presentacion.dart';
import '../objetos/objeto_detalle_screen.dart';
import '../perfil/perfil_publico_screen.dart';

/// Sala de chat 1-a-1 en tiempo real (RF07).
/// - Exclusiva entre los 2 involucrados.
/// - Solo lectura automática cuando el caso se cierra.
/// - En reclamos de objetos, el dueño confirma la prueba desde aquí (RF12).
class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({
    super.key,
    this.salaId,
    this.idReferencia = '',
    this.tipoReferencia = 'objeto',
    this.tituloReferencia = '',
    this.otroUsuarioId = '',
    this.otroUsuarioNombre = '',
  });

  final String? salaId;
  final String idReferencia;
  final String tipoReferencia;
  final String tituloReferencia;
  final String otroUsuarioId;
  final String otroUsuarioNombre;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _textoController = TextEditingController();
  final _scrollController = ScrollController();

  String? _chatId;
  bool _cargandoSala = true;
  bool _enviando = false;
  bool _procesando = false;
  String? _errorSala;
  int _ultimoConteo = 0;

  String get _miUid => AuthService().currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _chatId = widget.salaId;
    if (_chatId == null) {
      _crearSala();
    } else {
      _cargandoSala = false;
      _marcarLeido();
    }
  }

  @override
  void dispose() {
    _textoController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _crearSala() async {
    try {
      final servicio = ref.read(chatServiceProvider);
      final miNombre = await servicio.miNombre();
      final chat = await servicio.obtenerOCrearChat1a1(
        idReferencia: widget.idReferencia,
        tipoReferencia: widget.tipoReferencia,
        tituloReferencia: widget.tituloReferencia,
        usuarioAId: _miUid,
        usuarioANombre: miNombre,
        usuarioBId: widget.otroUsuarioId,
        usuarioBNombre: widget.otroUsuarioNombre,
      );
      if (!mounted) return;
      setState(() {
        _chatId = chat.id;
        _cargandoSala = false;
      });
      _marcarLeido();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargandoSala = false;
        _errorSala = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _marcarLeido() {
    final id = _chatId;
    if (id != null && _miUid.isNotEmpty) {
      ref.read(chatServiceProvider).marcarLeido(id, _miUid);
    }
  }

  void _bajar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _enviarMensaje({String? urlFoto}) async {
    final id = _chatId;
    if (id == null) return;
    final texto = _textoController.text.trim();
    if (texto.isEmpty && (urlFoto == null || urlFoto.isEmpty)) return;
    _textoController.clear();
    setState(() => _enviando = true);
    try {
      final servicio = ref.read(chatServiceProvider);
      await servicio.enviarMensaje(
        chatId: id,
        idEmisor: _miUid,
        nombreEmisor: await servicio.miNombre(),
        texto: texto,
        urlFoto: urlFoto,
      );
      _bajar();
    } catch (e) {
      if (!mounted) return;
      _textoController.text = texto;
      _mostrar(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _adjuntarFoto() async {
    final imagen = await elegirImagen(context, titulo: 'Enviar imagen');
    if (imagen == null || !mounted) return;
    setState(() => _enviando = true);
    try {
      final url = await ref
          .read(cloudinaryServiceProvider)
          .subirSeleccion(imagen, folder: 'chat_adjuntos');
      await _enviarMensaje(urlFoto: url);
    } catch (e) {
      if (mounted) _mostrar(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _accionObjeto(Future<void> Function() accion, String exito) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      await accion();
      if (mounted) _mostrar(exito);
    } catch (e) {
      if (mounted) _mostrar(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _mostrar(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? AppTheme.errorColor : AppTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargandoSala || _chatId == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.otroUsuarioNombre.isEmpty ? 'Chat' : widget.otroUsuarioNombre),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1E293B),
        ),
        body: Center(
          child: _errorSala == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_errorSala!, textAlign: TextAlign.center),
                ),
        ),
      );
    }

    final chatAsync = ref.watch(chatEstadoStreamProvider(_chatId!));
    final mensajesAsync = ref.watch(chatMensajesStreamProvider(_chatId!));
    final chat = chatAsync.valueOrNull;
    final otroId = chat?.otro(_miUid) ?? widget.otroUsuarioId;
    final otroNombre = chat?.nombreDe(otroId) ??
        (widget.otroUsuarioNombre.isEmpty ? 'Estudiante USC' : widget.otroUsuarioNombre);
    final otroPerfil = ref.watch(perfilUsuarioProvider(otroId)).valueOrNull;
    final esObjeto = (chat?.tipoReferencia ?? widget.tipoReferencia) == 'objeto';
    final idRef = chat?.idReferencia ?? widget.idReferencia;
    final objeto = esObjeto && idRef.isNotEmpty
        ? ref.watch(objetoDetalleProvider(idRef)).valueOrNull
        : null;

    // Mensajes nuevos mientras la sala está abierta: se marcan leídos.
    ref.listen(chatMensajesStreamProvider(_chatId!), (_, siguiente) {
      final n = siguiente.valueOrNull?.length ?? 0;
      if (n != _ultimoConteo) {
        _ultimoConteo = n;
        _marcarLeido();
        _bajar();
      }
    });

    final esReclamo = chat?.origen == 'reclamo';
    final esperandoConfirmacion =
        esReclamo && objeto != null && objeto.esPendiente;
    final soloLectura = chat?.soloLectura ?? false;

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF1E293B), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: InkWell(
          onTap: otroId.isEmpty
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PerfilPublicoScreen(uid: otroId),
                  ),
                ),
          child: Row(
            children: [
              FavorAvatar(foto: otroPerfil?.fotoPerfil ?? '', radius: 20, nombre: otroNombre),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      otroNombre,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      soloLectura
                          ? 'Caso finalizado'
                          : (chat?.tituloReferencia.isNotEmpty ?? false)
                          ? chat!.tituloReferencia
                          : 'Comunidad USC',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: soloLectura
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (idRef.isNotEmpty)
            IconButton(
              tooltip: esObjeto ? 'Ver objeto' : 'Ver favor',
              icon: Icon(
                esObjeto ? Icons.inventory_2_outlined : Icons.volunteer_activism_outlined,
                color: AppTheme.primaryColor,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => esObjeto
                      ? ObjetoDetalleScreen(idObjeto: idRef)
                      : FavorDetailScreen(favorId: idRef),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (objeto != null && esReclamo && !objeto.esPublicado)
            _bannerObjeto(objeto),
          Expanded(
            child: mensajesAsync.when(
              data: (mensajes) {
                if (mensajes.isEmpty) {
                  return Center(
                    child: Text(
                      soloLectura
                          ? 'Este chat se cerró sin mensajes.'
                          : 'No hay mensajes aún. ¡Comienza la conversación!',
                      style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                    ),
                  );
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: mensajes.length,
                  itemBuilder: (context, i) {
                    final m = mensajes[i];
                    final mostrarFecha = i == 0 ||
                        !_mismoDia(mensajes[i - 1].timestamp, m.timestamp);
                    return Column(
                      children: [
                        if (mostrarFecha) _separadorFecha(m.timestamp),
                        m.esSistema
                            ? _mensajeSistema(m)
                            : _burbuja(m, m.idEmisor == _miUid),
                      ],
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const Center(
                child: Text('No se pudieron cargar los mensajes.'),
              ),
            ),
          ),
          if (soloLectura)
            _barraBloqueada('Caso finalizado. El chat está en modo solo lectura.')
          else if (esperandoConfirmacion)
            _barraBloqueada(
              objeto.idDueno == _miUid
                  ? 'Confirma arriba si la foto coincide para habilitar el chat.'
                  : 'Esperando que confirmen tu foto de prueba…',
              color: const Color(0xFFFEF3C7),
              texto: const Color(0xFFB45309),
              icono: Icons.hourglass_top_rounded,
            )
          else
            _barraEntrada(),
        ],
      ),
    );
  }

  bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _separadorFecha(DateTime fecha) {
    final hoy = DateTime.now();
    final etiqueta = _mismoDia(fecha, hoy)
        ? 'HOY'
        : _mismoDia(fecha, hoy.subtract(const Duration(days: 1)))
        ? 'AYER'
        : DateFormat('d MMM yyyy', 'es_CO').format(fecha).toUpperCase();
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _bannerObjeto(ObjetoModel objeto) {
    final soyDueno = objeto.idDueno == _miUid;
    final servicio = ref.read(objetoServiceProvider);
    String titulo;
    List<Widget> botones = [];
    if (objeto.esPendiente) {
      titulo = soyDueno
          ? '¿La foto de prueba coincide con «${objeto.titulo}»?'
          : 'Tu solicitud está pendiente de confirmación';
      if (soyDueno) {
        botones = [
          _botonBanner('No coincide', Icons.close_rounded, false, () => _accionObjeto(
            () => servicio.confirmarCoincidencia(objeto.id, coincide: false),
            'Rechazado. El reporte volvió a estar publicado.',
          )),
          _botonBanner('Sí, coincide', Icons.check_rounded, true, () => _accionObjeto(
            () => servicio.confirmarCoincidencia(objeto.id, coincide: true),
            '¡Confirmado! Coordinen la entrega por el chat.',
          )),
        ];
      }
    } else if (objeto.esConfirmado) {
      titulo = soyDueno
          ? 'Coordinen el encuentro. ¿Ya se hizo la entrega?'
          : 'Coincidencia confirmada · coordinen la entrega';
      if (soyDueno) {
        botones = [
          _botonBanner('No entregado', Icons.undo_rounded, false, () => _accionObjeto(
            () => servicio.registrarEntrega(objeto.id, entregado: false),
            'Entrega cancelada. El reporte se reabrió.',
          )),
          _botonBanner(
            objeto.esPerdido ? 'Me lo entregaron' : 'Ya lo entregué',
            Icons.task_alt_rounded,
            true,
            () => _accionObjeto(
              () => servicio.registrarEntrega(objeto.id, entregado: true),
              '🎉 ¡Entrega registrada! Caso cerrado.',
            ),
          ),
        ];
      }
    } else {
      titulo = '«${objeto.titulo}» fue entregado';
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.doradoClaro,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if ((objeto.fotoPruebaUrl ?? '').isNotEmpty)
                GestureDetector(
                  onTap: () => _verImagen(objeto.fotoPruebaUrl!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AppImage(objeto.fotoPruebaUrl!, width: 56, height: 56),
                  ),
                ),
              if ((objeto.fotoPruebaUrl ?? '').isNotEmpty) const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryColor,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          if (botones.isNotEmpty) ...[
            const SizedBox(height: 10),
            _procesando
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      Expanded(child: botones[0]),
                      const SizedBox(width: 8),
                      Expanded(child: botones[1]),
                    ],
                  ),
          ],
        ],
      ),
    );
  }

  Widget _botonBanner(String texto, IconData icono, bool principal, VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icono, size: 18),
        label: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          backgroundColor: principal ? AppTheme.primaryColor : Colors.white,
          foregroundColor: principal ? Colors.white : AppTheme.primaryColor,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );

  void _verImagen(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Stack(
          children: [
            InteractiveViewer(
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: AppImage(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barraBloqueada(
    String mensaje, {
    Color color = const Color(0xFFFEE2E2),
    Color texto = const Color(0xFFDC2626),
    IconData icono = Icons.lock_outline,
  }) {
    return Container(
      width: double.infinity,
      color: color,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: texto, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(color: texto, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mensajeSistema(MensajeModel m) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, color: AppTheme.primaryColor, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  m.texto,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF1E293B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (m.urlFoto != null && m.urlFoto!.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _verImagen(m.urlFoto!),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AppImage(m.urlFoto!, height: 160, width: double.infinity),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _burbuja(MensajeModel m, bool esMio) {
    final hora = DateFormat('hh:mm a').format(m.timestamp);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: esMio ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.75,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: esMio ? AppTheme.primaryColor : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(esMio ? 18 : 4),
                  bottomRight: Radius.circular(esMio ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: esMio ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (m.urlFoto != null && m.urlFoto!.isNotEmpty) ...[
                    GestureDetector(
                      onTap: () => _verImagen(m.urlFoto!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AppImage(m.urlFoto!, width: 200, height: 200),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (m.texto.isNotEmpty)
                    Text(
                      m.texto,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: esMio ? Colors.white : const Color(0xFF1E293B),
                        height: 1.3,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    hora,
                    style: TextStyle(
                      fontSize: 10,
                      color: esMio
                          ? Colors.white.withValues(alpha: 0.7)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraEntrada() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: AppTheme.sombraSuperior,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Enviar imagen',
              icon: const Icon(Icons.add_photo_alternate_outlined, color: AppTheme.primaryColor, size: 28),
              onPressed: _enviando ? null : _adjuntarFoto,
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _textoController,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Escribe un mensaje...',
                    hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                  onSubmitted: (_) => _enviarMensaje(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _enviando ? null : () => _enviarMensaje(),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryColor,
                  shape: BoxShape.circle,
                ),
                child: _enviando
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

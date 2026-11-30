import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../config/app_theme.dart';
import '../../models/objeto_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_provider.dart';
import '../../providers/objeto_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_image.dart';
import '../../widgets/solicitud_chat_dialog.dart';
import '../chat/chat_room_screen.dart';
import '../perfil/perfil_publico_screen.dart';
import '../widgets/confirmar_borrado.dart';
import '../../widgets/avatar_usuario.dart';
import 'reclamar_objeto_modal.dart';

/// Detalle de un objeto perdido/encontrado con todo su ciclo (RF10–RF13).
class ObjetoDetalleScreen extends ConsumerStatefulWidget {
  const ObjetoDetalleScreen({super.key, required this.idObjeto});

  final String idObjeto;

  @override
  ConsumerState<ObjetoDetalleScreen> createState() => _ObjetoDetalleScreenState();
}

class _ObjetoDetalleScreenState extends ConsumerState<ObjetoDetalleScreen> {
  bool _procesando = false;

  String get _uid => AuthService().currentUser?.uid ?? '';

  /// Ejecuta la acción y devuelve true solo si terminó sin errores.
  Future<bool> _accion(Future<void> Function() f, String exito) async {
    if (_procesando) return false;
    setState(() => _procesando = true);
    try {
      await f();
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exito), backgroundColor: AppTheme.successColor),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return false;
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _abrirChat(ObjetoModel o) async {
    final otro = o.idDueno == _uid ? (o.idReclamante ?? '') : o.idDueno;
    final sala = await ref.read(chatServiceProvider).salaDeReferencia(
      idReferencia: o.id,
      otroUid: otro,
    );
    if (!mounted) return;
    if (sala == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aún no hay un chat para este objeto.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ChatRoomScreen(salaId: sala)),
    );
  }

  Future<void> _confirmar(String titulo, String texto, VoidCallback si) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmar')),
        ],
      ),
    );
    if (ok == true) si();
  }

  @override
  Widget build(BuildContext context) {
    final objetoAsync = ref.watch(objetoDetalleProvider(widget.idObjeto));
    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF1E293B), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detalle del objeto',
          style: TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.bold),
        ),
        actions: [
          if (objetoAsync.valueOrNull?.puedeEliminar(_uid) == true)
            IconButton(
              tooltip: 'Borrar reporte',
              icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.errorColor),
              onPressed: () async {
                final o = objetoAsync.value!;
                final ok = await confirmarBorradoPublicacion(context, tipo: 'reporte', titulo: o.titulo);
                if (!ok || !mounted) return;
                final borrado = await _accion(() => ref.read(objetoServiceProvider).eliminarObjeto(o.id), 'Reporte borrado.');
                if (borrado && context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: objetoAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('No se pudo cargar el objeto.')),
        data: (o) {
          if (o == null) {
            return const Center(child: Text('Este reporte ya no está disponible.'));
          }
          return Column(
            children: [
              Expanded(child: _contenido(o)),
              _barraAcciones(o),
            ],
          );
        },
      ),
    );
  }

  Widget _contenido(ObjetoModel o) {
    final esDueno = o.idDueno == _uid;
    final autor = ref.watch(perfilUsuarioProvider(o.idDueno)).valueOrNull;
    final color = o.esPerdido ? const Color(0xFFE11D48) : const Color(0xFF059669);
    final fondo = o.esPerdido ? const Color(0xFFFFE4E6) : const Color(0xFFD1FAE5);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: o.urlFoto.isEmpty
                ? Container(
                    color: fondo,
                    child: Icon(
                      o.esPerdido ? Icons.search_off_rounded : Icons.check_circle_outline_rounded,
                      size: 64,
                      color: AppTheme.primaryColor,
                    ),
                  )
                : AppImage(o.urlFoto, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
              child: Text(
                o.esPerdido ? 'PERDIDO' : 'ENCONTRADO',
                style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11.5),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              timeago.format(o.fechaReporte, locale: 'es'),
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          o.titulo,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
        ),
        const SizedBox(height: 16),
        _ProgresoObjeto(objeto: o),
        const SizedBox(height: 16),
        _info(Icons.location_on_outlined, 'Lugar del campus', o.lugarCampus),
        if (o.esEncontrado && o.dondeQuedo.isNotEmpty) ...[
          const SizedBox(height: 10),
          _info(Icons.inventory_2_outlined, '¿Dónde está?', o.dondeQuedo),
        ],
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => PerfilPublicoScreen(uid: o.idDueno)),
          ),
          child: _info(
            Icons.person_outline_rounded,
            'Publicado por',
            esDueno ? 'Tú' : (autor?.nombre.isNotEmpty == true ? autor!.nombre : o.nombreDueno),
            foto: autor?.fotoPerfil ?? '',
            uidAvatar: o.idDueno,
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Descripción',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        const SizedBox(height: 6),
        Text(
          o.descripcion,
          style: const TextStyle(fontSize: 14, color: Color(0xFF475569), height: 1.5),
        ),
        if ((esDueno || o.idReclamante == _uid) && (o.esPendiente || o.esConfirmado)) ...[
          const SizedBox(height: 20),
          _tarjetaReclamo(o, esDueno),
        ],
      ],
    );
  }

  Widget _tarjetaReclamo(ObjetoModel o, bool esDueno) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.doradoClaro,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            esDueno
                ? (o.esPendiente
                      ? '${o.nombreReclamante ?? 'Alguien'} envió esta foto de prueba'
                      : 'Coincidencia confirmada con ${o.nombreReclamante ?? 'el estudiante'}')
                : (o.esPendiente
                      ? 'Tu foto de prueba está en revisión'
                      : '¡Confirmaron tu coincidencia! Coordinen la entrega.'),
            style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryColor),
          ),
          if ((o.fotoPruebaUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AppImage(o.fotoPruebaUrl!, height: 180, width: double.infinity),
            ),
          ],
        ],
      ),
    );
  }

  Widget _info(IconData icono, String titulo, String valor, {String? foto, String uidAvatar = '', Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.sombraSuave,
      ),
      child: Row(
        children: [
          if (foto != null)
            AvatarUsuario(uid: uidAvatar, radius: 20, fotoRespaldo: foto)
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, color: AppTheme.primaryColor, size: 22),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                const SizedBox(height: 2),
                Text(
                  valor,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _barraAcciones(ObjetoModel o) {
    final esDueno = o.idDueno == _uid;
    final soyReclamante = o.idReclamante == _uid;
    final servicio = ref.read(objetoServiceProvider);
    final botones = <Widget>[];

    if (o.esEntregado) {
      botones.add(_chip('Caso cerrado · objeto entregado'));
      if (esDueno || soyReclamante) {
        botones.add(_boton('Ver chat', Icons.chat_bubble_outline_rounded, () => _abrirChat(o)));
      }
    } else if (esDueno) {
      if (o.esPublicado) {
        botones.add(_chip('Tu reporte está publicado · te avisaremos si alguien responde'));
      } else if (o.esPendiente) {
        botones
          ..add(_boton('No coincide', Icons.close_rounded, () => _confirmar(
                '¿La foto no coincide?',
                'El reporte volverá a quedar publicado para otros.',
                () => _accion(() => servicio.confirmarCoincidencia(o.id, coincide: false), 'Reporte publicado de nuevo.'),
              )))
          ..add(_boton('Sí, coincide', Icons.check_rounded, () => _accion(
                () => servicio.confirmarCoincidencia(o.id, coincide: true),
                '¡Confirmado! Ya pueden chatear para la entrega.',
              ), dorado: true));
      } else if (o.esConfirmado) {
        botones
          ..add(_boton('Chat', Icons.chat_bubble_outline_rounded, () => _abrirChat(o)))
          ..add(_boton(o.esPerdido ? 'Me lo entregaron' : 'Ya lo entregué', Icons.task_alt_rounded, () => _confirmar(
                '¿Confirmas la entrega?',
                'El reporte se cerrará y quien lo devolvió sumará puntos.',
                () => _accion(() => servicio.registrarEntrega(o.id, entregado: true), '🎉 ¡Entrega registrada!'),
              ), dorado: true));
      }
    } else {
      if (soyReclamante) {
        botones.add(_boton('Abrir chat', Icons.chat_bubble_outline_rounded, () => _abrirChat(o), dorado: true));
      } else {
        botones.add(_boton('Solicitar chat', Icons.mark_chat_unread_outlined, () => mostrarSolicitudChat(
              context,
              ref,
              tipoReferencia: 'objeto',
              idReferencia: o.id,
              tituloReferencia: o.titulo,
              idDestinatario: o.idDueno,
              nombreDestinatario: o.nombreDueno,
            )));
        if (o.esPublicado) {
          botones.add(_boton(
            o.esPerdido ? 'Lo encontré' : 'Es mío',
            o.esPerdido ? Icons.front_hand_outlined : Icons.verified_user_outlined,
            () => ReclamarObjetoModal.mostrar(context, o),
            dorado: true,
          ));
        } else {
          botones.add(_chip('En proceso con otra persona'));
        }
      }
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: AppTheme.sombraSuperior,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: _procesando
            ? const SizedBox(height: 52, child: Center(child: CircularProgressIndicator()))
            : Row(
                children: [
                  for (var i = 0; i < botones.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: botones[i]),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _boton(String texto, IconData icono, VoidCallback onTap, {bool dorado = false}) =>
      FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icono, size: 19),
        label: Text(texto, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          backgroundColor: dorado ? AppTheme.accentColor : AppTheme.primaryColor,
          foregroundColor: dorado ? AppTheme.primaryColor : Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );

  Widget _chip(String texto) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    decoration: BoxDecoration(
      color: AppTheme.surfaceColor,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
    ),
  );
}

/// RF13: Publicado > Pendiente > Confirmado > Entregado.
class _ProgresoObjeto extends StatelessWidget {
  const _ProgresoObjeto({required this.objeto});
  final ObjetoModel objeto;

  @override
  Widget build(BuildContext context) {
    const etapas = ['Publicado', 'Pendiente', 'Confirmado', 'Entregado'];
    const iconos = [
      Icons.campaign_outlined,
      Icons.hourglass_top_rounded,
      Icons.handshake_outlined,
      Icons.task_alt,
    ];
    final paso = etapas.indexOf(objeto.estadoActual).clamp(0, 3);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.doradoClaro,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (var i = 0; i < etapas.length; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= paso ? AppTheme.primaryColor : AppTheme.doradoSuave,
                    ),
                    child: Icon(iconos[i], size: 18, color: i <= paso ? Colors.white : AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    etapas[i],
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: i == paso ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

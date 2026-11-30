import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_theme.dart';
import '../providers/chat_provider.dart';

/// Pide al usuario un mensaje y envía una solicitud de chat al autor.
Future<void> mostrarSolicitudChat(
  BuildContext context,
  WidgetRef ref, {
  required String tipoReferencia,
  required String idReferencia,
  required String tituloReferencia,
  required String idDestinatario,
  required String nombreDestinatario,
  String sugerencia = '',
}) async {
  var texto = sugerencia;
  final enviar = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mark_chat_unread_outlined, color: AppTheme.primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Solicitud de chat a ${nombreDestinatario.isEmpty ? 'el autor' : nombreDestinatario}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    Text(
                      '«$tituloReferencia»',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Cuando acepte tu solicitud se abrirá un chat entre ustedes dos.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: sugerencia,
            onChanged: (valor) => texto = valor,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Ej. Hola, creo que vi tu objeto cerca del Bloque 3…',
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: BordeCampo(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.send_rounded, color: Colors.white),
              label: const Text('Enviar solicitud', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (enviar != true || !context.mounted) return;
  try {
    await ref.read(chatServiceProvider).enviarSolicitud(
      tipoReferencia: tipoReferencia,
      idReferencia: idReferencia,
      tituloReferencia: tituloReferencia,
      idDestinatario: idDestinatario,
      nombreDestinatario: nombreDestinatario,
      mensaje: texto,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud enviada. Te avisaremos cuando la acepte.'),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }
}

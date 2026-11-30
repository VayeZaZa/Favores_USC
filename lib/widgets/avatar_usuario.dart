import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../screens/favores/widgets/favor_presentacion.dart';

/// Avatar que siempre muestra la foto ACTUAL del perfil del usuario.
/// Si el usuario cambia su foto, se actualiza en toda la app al instante.
class AvatarUsuario extends ConsumerWidget {
  const AvatarUsuario({
    super.key,
    required this.uid,
    this.radius = 16,
    this.fotoRespaldo = '',
    this.nombreRespaldo = '',
  });

  final String uid;
  final double radius;
  final String fotoRespaldo;
  final String nombreRespaldo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = uid.isEmpty ? null : ref.watch(perfilUsuarioProvider(uid)).valueOrNull;
    final foto = perfil != null ? perfil.fotoPerfil : fotoRespaldo;
    final nombre = (perfil?.nombre.isNotEmpty ?? false) ? perfil!.nombre : nombreRespaldo;
    return FavorAvatar(foto: foto, radius: radius, nombre: nombre);
  }
}

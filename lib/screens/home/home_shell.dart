import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../services/gamificacion_service.dart';
import '../../main.dart';
import '../../providers/app_providers.dart';
import '../../providers/favor_provider.dart';
import '../../services/notificacion_service.dart';
import '../../utils/navegacion.dart';
import '../chat/chats_screen.dart';
import '../favores/favores_feed_screen.dart';
import '../favores/mi_actividad_favores_screen.dart';
import '../objetos/articulos_screen.dart';
import '../perfil/perfil_screen.dart';

/// Contenedor principal con la barra inferior compartida (RN06).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, this.tabInicial = 0});

  final int tabInicial;

  @override
  ConsumerState<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends ConsumerState<HomeShell> {
  late int _tab = widget.tabInicial;

  final _recargarActividad = ValueNotifier<int>(0);

  void irA(int tab) {
    // La actividad se consulta bajo demanda: se refresca al abrir su pestaña.
    if (tab == 1) _recargarActividad.value++;
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    _recargarActividad.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final notif = NotificacionService.instancia;
    notif.alTocar = (tipo, id) {
      final ctx = navigatorKey.currentContext;
      if (ctx != null) abrirReferencia(ctx, tipo, id);
    };
    if (uid != null) {
      notif.escuchar(uid);
      // Perfiles antiguos: calcula puntos e insignias con lo que ya hicieron.
      _migrarPerfil(uid);
      // RF16: revisar favores sin aceptar en 24 horas al abrir la app.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(favorServiceProvider)
            .revisarFavoresVencidos(uid)
            .catchError((_) => 0);
      });
    }
  }

  Future<void> _migrarPerfil(String uid) async {
    try {
      final ref = FirebaseFirestore.instance.collection('usuarios').doc(uid);
      final datos = (await ref.get()).data();
      if (datos == null || datos['puntosMigrados'] == true) return;
      int n(String k) => (datos[k] as num?)?.toInt() ?? 0;
      final promedio =
          (datos['promedio'] as num?)?.toDouble() ??
          (datos['promedioCalificacion'] as num?)?.toDouble() ??
          0;
      var total = n('totalCalificaciones');
      var suma = n('sumaEstrellas');
      if (total == 0 && promedio > 0) {
        total = 1;
        suma = promedio.round();
      }
      final calculados =
          n('favoresCompletados') * AppConstants.puntosFavorCompletado +
          n('objetosDevueltos') * AppConstants.puntosObjetoDevuelto +
          n('favoresPedidos') * AppConstants.puntosPublicar +
          suma * AppConstants.puntosPorEstrella;
      final puntos = n('puntos') > calculados ? n('puntos') : calculados;
      final stats = <String, dynamic>{
        ...datos,
        'puntos': puntos,
        'totalCalificaciones': total,
        'sumaEstrellas': suma,
        'promedio': promedio,
      };
      final actuales = (datos['insignias'] is List)
          ? List<String>.from((datos['insignias'] as List).whereType<String>())
          : <String>['novato_solidario'];
      await ref.update({
        'puntos': puntos,
        'totalCalificaciones': total,
        'sumaEstrellas': suma,
        'promedio': promedio,
        'promedioCalificacion': promedio,
        'insignias': Gamificacion.calcularInsignias(stats, actuales),
        'puntosMigrados': true,
      });
    } catch (e) {
      debugPrint('No se pudo migrar el perfil: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatsPendientes = ref.watch(chatsNoLeidosProvider);
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final paginas = [
      const FavoresFeedScreen(),
      MiActividadFavoresScreen(usuarioId: uid, recargar: _recargarActividad),
      const ArticulosScreen(),
      const ChatsScreen(),
      const PerfilScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tab, children: paginas),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: AppTheme.doradoClaro,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontSize: 11.5,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: AppTheme.primaryColor,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              color: s.contains(WidgetState.selected)
                  ? AppTheme.primaryColor
                  : const Color(0xFF64748B),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          height: 68,
          elevation: 8,
          shadowColor: Colors.black26,
          onDestinationSelected: irA,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Inicio',
            ),
            const NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined),
              selectedIcon: Icon(Icons.volunteer_activism_rounded),
              label: 'Favores',
            ),
            const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Objetos',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: chatsPendientes > 0,
                label: Text('$chatsPendientes'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: chatsPendientes > 0,
                label: Text('$chatsPendientes'),
                child: const Icon(Icons.chat_bubble_rounded),
              ),
              label: 'Chats',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }
}

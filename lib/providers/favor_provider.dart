import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/favor_model.dart';
import '../services/cloudinary_service.dart';
import '../services/favor_service.dart';
import '../services/perfil_service.dart';
import '../utils/favor_load_failure.dart';

final favorSesionUsuarioProvider = StreamProvider.autoDispose<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

/// Provider del servicio de Cloudinary
final cloudinaryServiceProvider = Provider<CloudinaryService>((ref) {
  return CloudinaryService();
});

/// Solo lee los datos del propio usuario para el encabezado del feed.
final perfilServiceProvider = Provider<PerfilService>((ref) {
  return PerfilService();
});

final resumenFavoresUsuarioProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, usuarioId) {
      return ref.watch(perfilServiceProvider).observarPerfil(usuarioId);
    });

/// Provider del servicio principal de Favores
final favorServiceProvider = Provider<FavorService>((ref) {
  return FavorService(cloudinaryService: ref.watch(cloudinaryServiceProvider));
});

/// Estado para el feed paginado de favores (RNF02)
class FavoresFeedState {
  final List<FavorModel> favores;
  final DocumentSnapshot? lastDocument;
  final bool isLoading;
  final bool hasMore;
  final String? error;
  final FavorLoadFailure? fallo;
  final String filtroTipo;

  FavoresFeedState({
    this.favores = const [],
    this.lastDocument,
    this.isLoading = false,
    this.hasMore = true,
    this.error,
    this.fallo,
    this.filtroTipo = 'Todos',
  });

  FavoresFeedState copyWith({
    List<FavorModel>? favores,
    DocumentSnapshot? lastDocument,
    bool? isLoading,
    bool? hasMore,
    String? error,
    FavorLoadFailure? fallo,
    String? filtroTipo,
  }) {
    return FavoresFeedState(
      favores: favores ?? this.favores,
      lastDocument: lastDocument ?? this.lastDocument,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      error: error,
      fallo: fallo,
      filtroTipo: filtroTipo ?? this.filtroTipo,
    );
  }
}

/// StateNotifier para la carga incremental y paginada del feed de favores (RNF02)
class FavoresFeedNotifier extends StateNotifier<FavoresFeedState> {
  final FavorService _favorService;
  int _generacion = 0;
  StreamSubscription<QuerySnapshot>? _sub;
  List<FavorModel> _extras = const [];
  Completer<void>? _pendiente;

  void _liberarPendiente() {
    final pendiente = _pendiente;
    if (pendiente != null && !pendiente.isCompleted) pendiente.complete();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _liberarPendiente();
    super.dispose();
  }

  FavoresFeedNotifier(this._favorService) : super(FavoresFeedState()) {
    cargarInicial();
  }

  /// Carga inicial: escucha en tiempo real la primera página del feed.
  Future<void> cargarInicial() async {
    final generacion = ++_generacion;
    _extras = const [];
    var anterior = <FavorModel>[];
    _sub?.cancel();
    _liberarPendiente();
    state = FavoresFeedState(filtroTipo: state.filtroTipo, isLoading: true);
    final completado = _pendiente = Completer<void>();
    _sub = _favorService
        .escucharFeed(limit: 20, filtroTipo: state.filtroTipo)
        .listen(
          (snapshot) {
            if (!mounted || generacion != _generacion) return;
            final primera = snapshot.docs
                .map(
                  (doc) => FavorModel.fromMap(
                    doc.data() as Map<String, dynamic>,
                    doc.id,
                  ),
                )
                .toList();
            final ids = primera.map((f) => f.id).toSet();
            // Si entra un favor nuevo, el que sale de la primera página no se
            // pierde: pasa a las páginas ya cargadas.
            if (_extras.isNotEmpty && primera.length >= 20) {
              final limite = primera.last.fechaCreacion;
              _extras = [
                ...anterior.where(
                  (f) =>
                      !ids.contains(f.id) && f.fechaCreacion.isBefore(limite),
                ),
                ..._extras,
              ];
            }
            anterior = primera;
            state = state.copyWith(
              favores: [
                ...primera,
                ..._extras.where((f) => !ids.contains(f.id)),
              ],
              lastDocument: _extras.isEmpty
                  ? (snapshot.docs.isNotEmpty ? snapshot.docs.last : null)
                  : state.lastDocument,
              isLoading: false,
              hasMore: _extras.isEmpty
                  ? snapshot.docs.length >= 20
                  : state.hasMore,
            );
            if (!completado.isCompleted) completado.complete();
          },
          onError: (Object e, StackTrace stack) {
            if (!mounted || generacion != _generacion) return;
            final fallo = FavorLoadFailure.from(e);
            registrarErrorCargaFavor('feed.inicial', e, stack);
            state = state.copyWith(
              isLoading: false,
              error: fallo.message,
              fallo: fallo,
            );
            if (!completado.isCompleted) completado.complete();
          },
        );
    await completado.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {},
    );
  }

  /// Carga la siguiente página de favores (Paginación RNF02)
  Future<void> cargarMas() async {
    if (state.isLoading || !state.hasMore || state.lastDocument == null) return;
    final generacion = _generacion;

    state = state.copyWith(isLoading: true);
    try {
      final snapshot = await _favorService.obtenerFavoresPaginados(
        lastDocument: state.lastDocument,
        limit: 10,
        filtroTipo: state.filtroTipo,
      );
      if (!mounted || generacion != _generacion) return;

      final masFavores = snapshot.docs
          .map(
            (doc) =>
                FavorModel.fromMap(doc.data() as Map<String, dynamic>, doc.id),
          )
          .toList();

      final lastDoc = snapshot.docs.isNotEmpty
          ? snapshot.docs.last
          : state.lastDocument;

      _extras = [..._extras, ...masFavores];
      state = state.copyWith(
        favores: [...state.favores, ...masFavores],
        lastDocument: lastDoc,
        isLoading: false,
        hasMore: snapshot.docs.length >= 10,
      );
    } catch (e, stack) {
      if (!mounted || generacion != _generacion) return;
      final fallo = FavorLoadFailure.from(e);
      registrarErrorCargaFavor('feed.pagina', e, stack);
      state = state.copyWith(
        isLoading: false,
        error: fallo.message,
        fallo: fallo,
      );
    }
  }

  /// Cambia el filtro por tipo de favor y reinicia la paginación
  Future<void> cambiarFiltro(String nuevoTipo) async {
    if (state.filtroTipo == nuevoTipo) return;
    state = FavoresFeedState(filtroTipo: nuevoTipo);
    await cargarInicial();
  }
}

/// Estado del feed paginado. Se libera al salir de la app principal, así al
/// cambiar de cuenta no quedan datos ni errores de la sesión anterior.
final favoresFeedProvider =
    StateNotifierProvider.autoDispose<FavoresFeedNotifier, FavoresFeedState>((
      ref,
    ) {
      final favorService = ref.watch(favorServiceProvider);
      return FavoresFeedNotifier(favorService);
    });

final favoresCalificadosProvider = StreamProvider.autoDispose
    .family<Set<String>, String>((ref, uid) {
      return FirebaseFirestore.instance
          .collection('calificaciones')
          .where('idAutor', isEqualTo: uid)
          .snapshots()
          .map(
            (snapshot) => {
              for (final doc in snapshot.docs)
                if (doc.data()['idFavor'] case final String id) id,
            },
          );
    });

final _favoresParticipadosProvider = StreamProvider.autoDispose
    .family<List<FavorModel>, String>((ref, uid) {
      return FirebaseFirestore.instance
          .collection('favores')
          .where(
            Filter.or(
              Filter('idAutor', isEqualTo: uid),
              Filter('idAyudante', isEqualTo: uid),
            ),
          )
          .snapshots()
          .map(
            (snapshot) => [
              for (final doc in snapshot.docs)
                FavorModel.fromMap(doc.data(), doc.id),
            ],
          );
    });

final seguimientoFavorProvider = Provider.autoDispose
    .family<FavorModel?, String>((ref, uid) {
      final favores = ref.watch(_favoresParticipadosProvider(uid)).valueOrNull;
      final calificados = ref
          .watch(favoresCalificadosProvider(uid))
          .valueOrNull;
      if (favores == null) return null;

      int prioridad(FavorModel favor) => switch (favor.estado) {
        'Aceptado' => 3,
        'Publicado' => 2,
        'Entregado'
            when favor.puedeCalificar(uid) &&
                calificados != null &&
                !calificados.contains(favor.id) =>
          1,
        _ => 0,
      };

      FavorModel? seguimiento;
      for (final favor in favores) {
        final actual = seguimiento;
        if (prioridad(favor) == 0) continue;
        if (actual == null ||
            prioridad(favor) > prioridad(actual) ||
            (prioridad(favor) == prioridad(actual) &&
                favor.fechaCreacion.isAfter(actual.fechaCreacion))) {
          seguimiento = favor;
        }
      }
      return seguimiento;
    });

/// StreamProvider para ver los detalles en tiempo real de un favor en particular
final favorDetailStreamProvider = StreamProvider.autoDispose
    .family<FavorModel?, String>((ref, favorId) {
      return ref
          .watch(favorSesionUsuarioProvider)
          .when(
            // Sin eventos el provider se mantiene en estado de carga.
            loading: () => const Stream<FavorModel?>.empty(),
            error: (error, stack) => Stream<FavorModel?>.error(error, stack),
            data: (usuario) => usuario == null
                ? Stream<FavorModel?>.error(
                    FirebaseException(
                      plugin: 'cloud_firestore',
                      code: 'unauthenticated',
                    ),
                  )
                : _observarFavor(usuario, favorId),
          );
    });

/// Escucha un favor y la cancela cuando nadie la usa. Si las credenciales aún
/// no estaban listas, renueva el token y reintenta una sola vez.
Stream<FavorModel?> _observarFavor(User usuario, String favorId) {
  final documento = FirebaseFirestore.instance
      .collection('favores')
      .doc(favorId);
  late final StreamController<FavorModel?> control;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? escucha;
  var reintentado = false;

  void escuchar() {
    escucha = documento.snapshots().listen(
      (snapshot) {
        final datos = snapshot.data();
        control.add(
          datos == null ? null : FavorModel.fromMap(datos, snapshot.id),
        );
      },
      onError: (Object error, StackTrace stack) async {
        final reintentar =
            !reintentado &&
            error is FirebaseException &&
            error.code == 'permission-denied' &&
            FirebaseAuth.instance.currentUser?.uid == usuario.uid;
        if (!reintentar) {
          if (!control.isClosed) control.addError(error, stack);
          return;
        }
        reintentado = true;
        try {
          await escucha?.cancel();
          await usuario.getIdToken(true);
          if (control.hasListener) escuchar();
        } catch (fallo, traza) {
          if (control.hasListener) control.addError(fallo, traza);
        }
      },
    );
  }

  control = StreamController<FavorModel?>(
    onListen: escuchar,
    onCancel: () => escucha?.cancel(),
  );
  return control.stream;
}

/// FutureProvider para revisar favores sin aceptar pasadas 24 horas del usuario (RF16)
final favoresExpiradosProvider =
    FutureProvider.family<List<FavorModel>, String>((ref, idAutor) async {
      final favorService = ref.watch(favorServiceProvider);
      return await favorService.obtenerFavoresExpiradosAutor(idAutor);
    });

import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de Usuario en Firestore para FAVORES USC (RF01, RF02, RF09, RF14, RF15)
class UsuarioModel {
  final String uid;
  final String nombre;
  final String correo;
  final String programa;
  final int semestre;
  final String telefono;
  final String fotoPerfil;
  final bool verificado;
  final int intentosFallidos; // RF02
  final DateTime? bloqueadoHasta; // RF02
  final String? tokenFCM; // RF06
  final int favoresCompletados; // RF14, RF15: favores hechos como ayudante
  final int favoresDevueltos;
  final int favoresPedidos; // favores publicados
  final int objetosDevueltos; // RF14, RF15
  final double promedio; // RF09, RF15
  final int totalCalificaciones;
  final int sumaEstrellas;
  final int puntos; // gamificación: suben con lo que hacen los demás contigo
  final List<String> insignias; // RF14
  final DateTime? fechaRegistro;

  UsuarioModel({
    required this.uid,
    required this.nombre,
    required this.correo,
    required this.programa,
    required this.semestre,
    required this.telefono,
    this.fotoPerfil = '',
    this.verificado = true,
    this.intentosFallidos = 0,
    this.bloqueadoHasta,
    this.tokenFCM,
    this.favoresCompletados = 0,
    this.favoresDevueltos = 0,
    this.favoresPedidos = 0,
    this.objetosDevueltos = 0,
    this.promedio = 0.0,
    this.totalCalificaciones = 0,
    this.sumaEstrellas = 0,
    this.puntos = 0,
    this.insignias = const ['novato_solidario'],
    this.fechaRegistro,
  });

  bool get estaBloqueado {
    if (bloqueadoHasta == null) return false;
    return DateTime.now().isBefore(bloqueadoHasta!);
  }

  int get minutosRestantesBloqueo {
    if (!estaBloqueado) return 0;
    return bloqueadoHasta!.difference(DateTime.now()).inMinutes + 1;
  }

  String get primerNombre {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    return partes.isEmpty || partes.first.isEmpty ? 'Estudiante' : partes.first;
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'nombre': nombre,
      'display_name': nombre,
      'correo': correo,
      'email': correo,
      'telefono': telefono,
      'phone_number': telefono,
      'programa': programa,
      'semestre': semestre,
      'fotoPerfil': fotoPerfil,
      'verificado': verificado,
      'intentosFallidos': intentosFallidos,
      'bloqueadoHasta': bloqueadoHasta != null
          ? Timestamp.fromDate(bloqueadoHasta!)
          : null,
      'tokenFCM': tokenFCM,
      'favoresCompletados': favoresCompletados,
      'favoresDevueltos': favoresDevueltos,
      'favoresPedidos': favoresPedidos,
      'objetosDevueltos': objetosDevueltos,
      'promedio': promedio,
      'promedioCalificacion': promedio,
      'totalCalificaciones': totalCalificaciones,
      'sumaEstrellas': sumaEstrellas,
      'puntos': puntos,
      'insignias': insignias.isEmpty ? const ['novato_solidario'] : insignias,
      'fechaRegistro': fechaRegistro != null
          ? Timestamp.fromDate(fechaRegistro!)
          : FieldValue.serverTimestamp(),
    };
  }

  factory UsuarioModel.fromMap(Map<String, dynamic> map, String id) {
    final rawInsignias = map['insignias'];
    var insignias = rawInsignias is List
        ? List<String>.from(rawInsignias.whereType<String>())
        : rawInsignias is String
        ? [rawInsignias]
        : <String>[];
    if (insignias.isEmpty) {
      insignias = const ['novato_solidario'];
    }
    DateTime? fecha(dynamic raw) => raw is Timestamp
        ? raw.toDate()
        : raw is DateTime
        ? raw
        : null;
    int entero(dynamic raw) => (raw as num?)?.toInt() ?? 0;

    return UsuarioModel(
      uid: id,
      nombre: (map['display_name'] ?? map['nombre'] ?? '') as String,
      correo: (map['email'] ?? map['correo'] ?? '') as String,
      programa: (map['programa'] ?? '') as String,
      semestre: (map['semestre'] as num?)?.toInt() ?? 1,
      telefono: (map['phone_number'] ?? map['telefono'] ?? '') as String,
      fotoPerfil: (map['fotoPerfil'] ?? '') as String,
      verificado: map['verificado'] as bool? ?? true,
      intentosFallidos: entero(map['intentosFallidos']),
      bloqueadoHasta: fecha(map['bloqueadoHasta']),
      tokenFCM: map['tokenFCM'] as String?,
      favoresCompletados: entero(map['favoresCompletados']),
      favoresDevueltos: entero(map['favoresDevueltos']),
      favoresPedidos: entero(map['favoresPedidos']),
      objetosDevueltos: entero(map['objetosDevueltos']),
      promedio:
          (map['promedio'] as num?)?.toDouble() ??
          (map['promedioCalificacion'] as num?)?.toDouble() ??
          0.0,
      totalCalificaciones: entero(map['totalCalificaciones']),
      sumaEstrellas: entero(map['sumaEstrellas']),
      puntos: entero(map['puntos']),
      insignias: insignias,
      fechaRegistro: fecha(map['fechaRegistro']),
    );
  }

  UsuarioModel copyWith({
    String? nombre,
    String? correo,
    String? programa,
    int? semestre,
    String? telefono,
    String? fotoPerfil,
    bool? verificado,
    int? intentosFallidos,
    DateTime? bloqueadoHasta,
    String? tokenFCM,
    int? favoresCompletados,
    int? favoresDevueltos,
    int? favoresPedidos,
    int? objetosDevueltos,
    double? promedio,
    int? totalCalificaciones,
    int? sumaEstrellas,
    int? puntos,
    List<String>? insignias,
  }) {
    return UsuarioModel(
      uid: uid,
      nombre: nombre ?? this.nombre,
      correo: correo ?? this.correo,
      programa: programa ?? this.programa,
      semestre: semestre ?? this.semestre,
      telefono: telefono ?? this.telefono,
      fotoPerfil: fotoPerfil ?? this.fotoPerfil,
      verificado: verificado ?? this.verificado,
      intentosFallidos: intentosFallidos ?? this.intentosFallidos,
      bloqueadoHasta: bloqueadoHasta ?? this.bloqueadoHasta,
      tokenFCM: tokenFCM ?? this.tokenFCM,
      favoresCompletados: favoresCompletados ?? this.favoresCompletados,
      favoresDevueltos: favoresDevueltos ?? this.favoresDevueltos,
      favoresPedidos: favoresPedidos ?? this.favoresPedidos,
      objetosDevueltos: objetosDevueltos ?? this.objetosDevueltos,
      promedio: promedio ?? this.promedio,
      totalCalificaciones: totalCalificaciones ?? this.totalCalificaciones,
      sumaEstrellas: sumaEstrellas ?? this.sumaEstrellas,
      puntos: puntos ?? this.puntos,
      insignias: insignias ?? this.insignias,
      fechaRegistro: fechaRegistro,
    );
  }
}

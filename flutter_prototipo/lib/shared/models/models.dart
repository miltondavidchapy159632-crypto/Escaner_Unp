import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';

/// Estados de un equipo (mismos que la API del sistema web).
enum EstadoEquipo { operativo, enReparacion, dadoDeBaja }

extension EstadoEquipoX on EstadoEquipo {
  String get etiqueta => switch (this) {
    EstadoEquipo.operativo => 'Operativo',
    EstadoEquipo.enReparacion => 'En reparación',
    EstadoEquipo.dadoDeBaja => 'Dado de baja',
  };

  String get codigo => switch (this) {
    EstadoEquipo.operativo => 'OPERATIVO',
    EstadoEquipo.enReparacion => 'EN_REPARACION',
    EstadoEquipo.dadoDeBaja => 'DADO_DE_BAJA',
  };

  IconData get icono => switch (this) {
    EstadoEquipo.operativo => Icons.check_circle_outline,
    EstadoEquipo.enReparacion => Icons.build_circle_outlined,
    EstadoEquipo.dadoDeBaja => Icons.cancel_outlined,
  };

  Color get colorPill => switch (this) {
    EstadoEquipo.operativo => ctExito,
    EstadoEquipo.enReparacion => ctAviso,
    EstadoEquipo.dadoDeBaja => const Color(0xFF94A3B8),
  };
}

/// Tipos de intervención técnica.
enum TipoMantenimiento { revision, reparacion, limpieza, actualizacion, otro }

extension TipoMantenimientoX on TipoMantenimiento {
  String get etiqueta => switch (this) {
    TipoMantenimiento.revision => 'Revisión',
    TipoMantenimiento.reparacion => 'Reparación',
    TipoMantenimiento.limpieza => 'Limpieza',
    TipoMantenimiento.actualizacion => 'Actualización',
    TipoMantenimiento.otro => 'Otro',
  };

  String get codigo => switch (this) {
    TipoMantenimiento.revision => 'REVISION',
    TipoMantenimiento.reparacion => 'REPARACION',
    TipoMantenimiento.limpieza => 'LIMPIEZA',
    TipoMantenimiento.actualizacion => 'ACTUALIZACION',
    TipoMantenimiento.otro => 'OTRO',
  };
}

/// Roles del sistema.
enum RolUsuario { admin, tecnico, solicitante }

extension RolUsuarioX on RolUsuario {
  String get etiqueta => switch (this) {
    RolUsuario.admin => 'Administrador',
    RolUsuario.tecnico => 'Técnico',
    RolUsuario.solicitante => 'Solicitante',
  };

  String get codigo => switch (this) {
    RolUsuario.admin => 'ADMIN',
    RolUsuario.tecnico => 'TECNICO',
    RolUsuario.solicitante => 'SOLICITANTE',
  };

  bool get esAdmin => this == RolUsuario.admin;
}

enum PrioridadSolicitud { baja, media, alta }

extension PrioridadSolicitudX on PrioridadSolicitud {
  String get etiqueta => switch (this) {
    PrioridadSolicitud.baja => 'Baja',
    PrioridadSolicitud.media => 'Media',
    PrioridadSolicitud.alta => 'Alta',
  };

  String get codigo => switch (this) {
    PrioridadSolicitud.baja => 'BAJA',
    PrioridadSolicitud.media => 'MEDIA',
    PrioridadSolicitud.alta => 'ALTA',
  };
}

enum EstadoSolicitud { pendiente, enProceso, resuelta, cancelada }

extension EstadoSolicitudX on EstadoSolicitud {
  String get etiqueta => switch (this) {
    EstadoSolicitud.pendiente => 'Pendiente',
    EstadoSolicitud.enProceso => 'En proceso',
    EstadoSolicitud.resuelta => 'Resuelta',
    EstadoSolicitud.cancelada => 'Cancelada',
  };

  String get codigo => switch (this) {
    EstadoSolicitud.pendiente => 'PENDIENTE',
    EstadoSolicitud.enProceso => 'EN_PROCESO',
    EstadoSolicitud.resuelta => 'RESUELTA',
    EstadoSolicitud.cancelada => 'CANCELADA',
  };
}

/// Datos mínimos de una facultad para mostrarla en listados.
class FacultadResumen {
  const FacultadResumen({required this.id, required this.nombre});

  final int id;
  final String nombre;

  factory FacultadResumen.fromJson(Map<String, dynamic> json) {
    return FacultadResumen(
      id: _entero(json['id']),
      nombre: _texto(json['nombre']),
    );
  }
}

class SolicitudMantenimiento {
  SolicitudMantenimiento({
    required this.id,
    required this.equipoCodigo,
    required this.solicitante,
    required this.descripcion,
    this.prioridad = PrioridadSolicitud.media,
    this.estado = EstadoSolicitud.pendiente,
    this.tecnicoAsignado,
    this.equipoDescripcion = '',
    this.solicitanteNombre = '',
    this.tecnicoAsignadoNombre = '',
    this.facultadNombre = '',
    this.creadoEn = '',
  });

  final int id;
  final String equipoCodigo;
  final String solicitante;
  final String descripcion;
  PrioridadSolicitud prioridad;
  EstadoSolicitud estado;
  String? tecnicoAsignado;
  final String equipoDescripcion;
  final String solicitanteNombre;
  final String tecnicoAsignadoNombre;
  final String facultadNombre;
  final String creadoEn;

  factory SolicitudMantenimiento.fromJson(Map<String, dynamic> json) {
    final prioridad = _valor(json['prioridadCodigo'] ?? json['prioridad']);
    final estado = _valor(json['estadoCodigo'] ?? json['estado']);

    return SolicitudMantenimiento(
      id: _entero(json['id']),
      equipoCodigo: _texto(json['equipoCodigo']),
      solicitante: _texto(json['solicitante']),
      descripcion: _texto(json['descripcion']),
      prioridad: prioridad == 'BAJA'
          ? PrioridadSolicitud.baja
          : prioridad == 'ALTA'
          ? PrioridadSolicitud.alta
          : PrioridadSolicitud.media,
      estado: switch (estado) {
        'EN_PROCESO' => EstadoSolicitud.enProceso,
        'RESUELTA' => EstadoSolicitud.resuelta,
        'CANCELADA' => EstadoSolicitud.cancelada,
        _ => EstadoSolicitud.pendiente,
      },
      tecnicoAsignado: _textoONull(json['tecnicoAsignado']),
      equipoDescripcion: _texto(json['equipoDescripcion']),
      solicitanteNombre: _texto(json['solicitanteNombre']),
      tecnicoAsignadoNombre: _texto(json['tecnicoAsignadoNombre']),
      facultadNombre: _texto(json['facultadNombre']),
      creadoEn: _fecha(json['creadoEn']),
    );
  }
}

class Equipo {
  Equipo({
    required this.codigo,
    required this.tipo,
    required this.marca,
    required this.modelo,
    required this.serie,
    required this.fechaAdquisicion,
    required this.estado,
    required this.ubicacion,
    this.observaciones = '',
    this.responsable,
    this.facultadId,
    this.facultadNombre = '',
    this.disponible = true,
    this.asignacionActiva = false,
    List<Mantenimiento>? historial,
  }) : historial = historial ?? [];

  final String codigo;
  final String tipo;
  final String marca;
  final String modelo;
  final String serie;
  final String fechaAdquisicion;
  EstadoEquipo estado;
  final String ubicacion;
  final String observaciones;
  final String? responsable;
  final int? facultadId;
  final String facultadNombre;
  final bool disponible;
  final bool asignacionActiva;
  final List<Mantenimiento> historial;

  String get descripcion =>
      [tipo, marca, modelo].where((e) => e.isNotEmpty).join(' ');

  factory Equipo.fromJson(Map<String, dynamic> json) {
    final codigoEstado = _valor(json['estadoCodigo'] ?? json['estado']);
    return Equipo(
      codigo: _texto(json['codigo']),
      tipo: _texto(json['tipo'] ?? json['tipoCodigo']),
      marca: _texto(json['marca']),
      modelo: _texto(json['modelo']),
      serie: _texto(json['serie']),
      fechaAdquisicion: _fecha(json['fechaAdquisicion']),
      estado: switch (codigoEstado) {
        'EN_REPARACION' => EstadoEquipo.enReparacion,
        'DADO_DE_BAJA' => EstadoEquipo.dadoDeBaja,
        _ => EstadoEquipo.operativo,
      },
      ubicacion: _texto(json['ubicacion']),
      observaciones: _texto(json['observaciones']),
      responsable: _textoONull(json['responsable']),
      facultadId: _enteroONull(json['facultadId']),
      facultadNombre: _texto(json['facultadNombre']),
      disponible: json['disponible'] != false,
      asignacionActiva: json['asignacionActiva'] == true,
      historial: const [],
    );
  }
}

class Mantenimiento {
  Mantenimiento({
    required this.fecha,
    required this.equipoCodigo,
    required this.tecnicoNombre,
    required this.tipo,
    required this.descripcion,
    required this.resultado,
    this.id = 0,
    this.observaciones = '',
    this.equipoDescripcion = '',
  });

  final int id;
  final String fecha;
  final String equipoCodigo;
  final String tecnicoNombre;
  final TipoMantenimiento tipo;
  final String descripcion;
  final EstadoEquipo resultado;
  final String observaciones;
  final String equipoDescripcion;

  factory Mantenimiento.fromJson(Map<String, dynamic> json) {
    final tipo = _valor(json['tipoCodigo'] ?? json['tipo']);
    final resultado = _valor(json['resultadoCodigo'] ?? json['resultado']);

    return Mantenimiento(
      id: _entero(json['id']),
      fecha: _fecha(json['fecha']),
      equipoCodigo: _texto(json['equipoCodigo']),
      tecnicoNombre: _texto(
        json['tecnicoNombre'] ?? json['tecnico'] ?? json['registradoPorNombre'],
      ),
      tipo: switch (tipo) {
        'REPARACION' => TipoMantenimiento.reparacion,
        'LIMPIEZA' => TipoMantenimiento.limpieza,
        'ACTUALIZACION' => TipoMantenimiento.actualizacion,
        'OTRO' => TipoMantenimiento.otro,
        _ => TipoMantenimiento.revision,
      },
      descripcion: _texto(json['descripcion']),
      resultado: switch (resultado) {
        'EN_REPARACION' => EstadoEquipo.enReparacion,
        'DADO_DE_BAJA' => EstadoEquipo.dadoDeBaja,
        _ => EstadoEquipo.operativo,
      },
      observaciones: _texto(json['observaciones']),
      equipoDescripcion: _texto(json['equipoDescripcion']),
    );
  }
}

class Asignacion {
  Asignacion({
    required this.equipoCodigo,
    required this.responsableNombre,
    required this.fechaEntrega,
    required this.fechaPrevista,
    this.fechaDevolucion,
    this.id = 0,
    this.responsableId,
    this.responsableUsername = '',
    this.responsableDetalle = '',
    this.equipoDescripcion = '',
  });

  final int id;
  final String equipoCodigo;
  final int? responsableId;
  final String responsableNombre;
  final String responsableUsername;
  final String responsableDetalle;
  final String fechaEntrega;
  final String? fechaPrevista;
  final String? fechaDevolucion;
  final String equipoDescripcion;

  /// Nombre visible actual o snapshot histórico cuando la cuenta ya no existe.
  String get responsable {
    if (responsableId == null && responsableNombre.isNotEmpty) {
      return responsableNombre;
    }
    return responsableDetalle.isNotEmpty
        ? responsableDetalle
        : responsableNombre;
  }

  bool get activa => fechaDevolucion == null;

  factory Asignacion.fromJson(Map<String, dynamic> json) {
    return Asignacion(
      id: _entero(json['id']),
      equipoCodigo: _texto(json['equipoCodigo']),
      responsableId: _enteroONull(json['responsableId']),
      responsableNombre: _texto(json['responsableNombre']),
      responsableUsername: _texto(json['responsableUsername']),
      responsableDetalle: _texto(json['responsableDetalle']),
      fechaEntrega: _fecha(json['fechaEntrega']),
      fechaPrevista: _fechaONull(json['fechaPrevista']),
      fechaDevolucion: _fechaONull(json['fechaDevolucion']),
      equipoDescripcion: _texto(json['equipoDescripcion']),
    );
  }
}

class UsuarioApp {
  UsuarioApp({
    required this.username,
    required this.nombre,
    required this.rol,
    this.id = 0,
    this.email = '',
    this.activo = true,
    this.facultadId,
    this.facultadNombre = '',
    List<FacultadResumen>? facultades,
  }) : facultades = facultades ?? [];

  final int id;
  final String username;
  final String nombre;
  final RolUsuario rol;
  final String email;
  final bool activo;
  final int? facultadId;
  final String facultadNombre;
  final List<FacultadResumen> facultades;

  bool get esAdmin => rol == RolUsuario.admin;
  bool get esTecnico => rol == RolUsuario.tecnico;
  bool get esSolicitante => rol == RolUsuario.solicitante;

  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    return partes
        .take(2)
        .map((p) => p.isNotEmpty ? p[0] : '')
        .join()
        .toUpperCase();
  }

  factory UsuarioApp.fromJson(Map<String, dynamic> json) {
    final rol = _valor(json['rol']);
    final facultadesJson = json['facultades'];

    return UsuarioApp(
      id: _entero(json['id']),
      username: _texto(json['username']),
      nombre: _texto(json['nombre'] ?? json['username']),
      rol: switch (rol) {
        'ADMIN' => RolUsuario.admin,
        'SOLICITANTE' => RolUsuario.solicitante,
        _ => RolUsuario.tecnico,
      },
      email: _texto(json['email']),
      activo: json['activo'] != false,
      facultadId: _enteroONull(json['facultadId']),
      facultadNombre: _texto(json['facultadNombre']),
      facultades: facultadesJson is List
          ? facultadesJson
                .whereType<Map<String, dynamic>>()
                .map(FacultadResumen.fromJson)
                .toList()
          : const [],
    );
  }
}

String _texto(Object? valor) => valor == null ? '' : '$valor'.trim();

String? _textoONull(Object? valor) {
  final texto = _texto(valor);
  return texto.isEmpty ? null : texto;
}

String _valor(Object? valor) => _texto(valor).toUpperCase();

int _entero(Object? valor) {
  if (valor is int) return valor;
  return int.tryParse(_texto(valor)) ?? 0;
}

int? _enteroONull(Object? valor) {
  if (valor == null) return null;
  final entero = _entero(valor);
  return entero > 0 ? entero : null;
}

String _fecha(Object? valor) {
  final texto = _texto(valor);
  if (texto.isEmpty) return '';
  final parteFecha = texto.split('T').first;
  final partes = parteFecha.split('-');
  if (partes.length == 3) {
    return '${partes[2].padLeft(2, '0')}/${partes[1].padLeft(2, '0')}/${partes[0]}';
  }
  return parteFecha;
}

String? _fechaONull(Object? valor) {
  final fecha = _fecha(valor);
  return fecha.isEmpty ? null : fecha;
}

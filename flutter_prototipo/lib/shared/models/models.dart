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

/// Tipos de equipo del inventario.
enum TipoEquipo { laptop, desktop, monitor, impresora, proyector, otro }

extension TipoEquipoX on TipoEquipo {
  String get etiqueta => switch (this) {
    TipoEquipo.laptop => 'Laptop',
    TipoEquipo.desktop => 'Computadora de escritorio',
    TipoEquipo.monitor => 'Monitor',
    TipoEquipo.impresora => 'Impresora',
    TipoEquipo.proyector => 'Proyector',
    TipoEquipo.otro => 'Otro',
  };

  String get codigo => switch (this) {
    TipoEquipo.laptop => 'LAPTOP',
    TipoEquipo.desktop => 'DESKTOP',
    TipoEquipo.monitor => 'MONITOR',
    TipoEquipo.impresora => 'IMPRESORA',
    TipoEquipo.proyector => 'PROYECTOR',
    TipoEquipo.otro => 'OTRO',
  };
}

/// Datos mínimos de una facultad para mostrarla en listados.
class FacultadResumen {
  const FacultadResumen({
    required this.id,
    required this.nombre,
    this.codigo = '',
    this.activo = true,
  });

  final int id;
  final String nombre;
  final String codigo;
  final bool activo;

  factory FacultadResumen.fromJson(Map<String, dynamic> json) {
    return FacultadResumen(
      id: _entero(json['id']),
      nombre: _texto(json['nombre']),
      codigo: _texto(json['codigo']),
      activo: json['activo'] != false,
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
    this.facultadId,
    this.mantenimientoId,
    this.creadoEn = '',
    this.actualizadoEn = '',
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
  final int? facultadId;
  final int? mantenimientoId;
  final String creadoEn;
  final String actualizadoEn;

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
      facultadId: _enteroONull(json['facultadId']),
      mantenimientoId: _enteroONull(json['mantenimientoId']),
      creadoEn: _fecha(json['creadoEn']),
      actualizadoEn: _fecha(json['actualizadoEn']),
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
    this.facultadActiva,
    this.disponible = true,
    this.asignacionActiva = false,
    this.creadoEn = '',
    this.actualizadoEn = '',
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
  final bool? facultadActiva;
  final bool disponible;
  final bool asignacionActiva;
  final String creadoEn;
  final String actualizadoEn;
  final List<Mantenimiento> historial;

  TipoEquipo get tipoEquipo => _tipoEquipo(tipo);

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
      facultadActiva: json['facultadActiva'] is bool
          ? json['facultadActiva'] as bool
          : null,
      disponible: json['disponible'] != false,
      asignacionActiva: json['asignacionActiva'] == true,
      creadoEn: _fecha(json['creadoEn']),
      actualizadoEn: _fecha(json['actualizadoEn']),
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
    this.registradoPorNombre = '',
    this.tecnico = '',
    this.registradoPor = '',
    this.facultadId,
    this.facultadNombre = '',
    this.estadoAnterior = EstadoEquipo.operativo,
    this.estadoNuevo = EstadoEquipo.operativo,
    this.solicitudOrigenId,
    this.creadoEn = '',
    this.actualizadoEn = '',
  });

  final int id;
  final String fecha;
  final String equipoCodigo;
  final String tecnicoNombre;
  final String tecnico;
  final TipoMantenimiento tipo;
  final String descripcion;
  EstadoEquipo resultado;
  final String observaciones;
  final String equipoDescripcion;
  final String registradoPorNombre;
  final String registradoPor;
  final int? facultadId;
  final String facultadNombre;
  final EstadoEquipo estadoAnterior;
  final EstadoEquipo estadoNuevo;
  final int? solicitudOrigenId;
  final String creadoEn;
  final String actualizadoEn;

  factory Mantenimiento.fromJson(Map<String, dynamic> json) {
    final tipo = _valor(json['tipoCodigo'] ?? json['tipo']);
    final resultado = _valor(json['resultadoCodigo'] ?? json['resultado']);

    return Mantenimiento(
      id: _entero(json['id']),
      fecha: _fecha(json['fecha']),
      equipoCodigo: _texto(json['equipoCodigo']),
      tecnicoNombre: _texto(json['tecnicoNombre'] ?? json['tecnico']),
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
      registradoPorNombre: _texto(
        json['registradoPorNombre'] ?? json['registradoPor'],
      ),
      tecnico: _texto(json['tecnico']),
      registradoPor: _texto(json['registradoPor']),
      facultadId: _enteroONull(json['facultadId']),
      facultadNombre: _texto(json['facultadNombre']),
      estadoAnterior: _estadoEquipo(
        json['estadoAnteriorCodigo'] ?? json['estadoAnterior'],
      ),
      estadoNuevo: _estadoEquipo(
        json['estadoNuevoCodigo'] ?? json['estadoNuevo'],
      ),
      solicitudOrigenId: _enteroONull(json['solicitudOrigenId']),
      creadoEn: _fecha(json['creadoEn']),
      actualizadoEn: _fecha(json['actualizadoEn']),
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
    this.obsEntrega = '',
    this.obsDevolucion = '',
    this.facultadId,
    this.facultadNombre = '',
    this.registradoPor = '',
    this.registradoPorNombre = '',
    this.devueltoPor,
    this.devueltoPorNombre = '',
    this.creadoEn = '',
    this.actualizadoEn = '',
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
  final String obsEntrega;
  final String obsDevolucion;
  final int? facultadId;
  final String facultadNombre;
  final String registradoPor;
  final String registradoPorNombre;
  final String? devueltoPor;
  final String devueltoPorNombre;
  final String creadoEn;
  final String actualizadoEn;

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
      obsEntrega: _texto(json['obsEntrega']),
      obsDevolucion: _texto(json['obsDevolucion']),
      facultadId: _enteroONull(json['facultadId']),
      facultadNombre: _texto(json['facultadNombre']),
      registradoPor: _texto(json['registradoPor']),
      registradoPorNombre: _texto(json['registradoPorNombre']),
      devueltoPor: _textoONull(json['devueltoPor']),
      devueltoPorNombre: _texto(json['devueltoPorNombre']),
      creadoEn: _fecha(json['creadoEn']),
      actualizadoEn: _fecha(json['actualizadoEn']),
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
    this.nombres = '',
    this.apellidos = '',
    this.rolLabel = '',
    this.fechaRegistro = '',
    this.ultimoAcceso,
    this.facultadesIds = const [],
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
  final String nombres;
  final String apellidos;
  final String rolLabel;
  final String fechaRegistro;
  final String? ultimoAcceso;
  final List<int> facultadesIds;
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
        'TECNICO' => RolUsuario.tecnico,
        'SOLICITANTE' => RolUsuario.solicitante,
        _ => throw FormatException('Rol de usuario no válido: $rol'),
      },
      email: _texto(json['email']),
      activo: json['activo'] != false && json['is_active'] != false,
      facultadId: _enteroONull(json['facultadId']),
      facultadNombre: _texto(json['facultadNombre']),
      nombres: _texto(json['nombres'] ?? json['first_name']),
      apellidos: _texto(json['apellidos'] ?? json['last_name']),
      rolLabel: _texto(json['rolLabel']),
      fechaRegistro: _fecha(json['fechaRegistro']),
      ultimoAcceso: _fechaONull(json['ultimoAcceso']),
      facultadesIds: _enteros(json['facultadesIds']),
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

/// Convierte una fecha visible `dd/MM/yyyy` o ISO al formato de escritura DRF.
String fechaApi(Object? valor) {
  final texto = _texto(valor);
  if (texto.isEmpty) return '';
  if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(texto)) {
    return texto.substring(0, 10);
  }
  final partes = texto.split('/');
  if (partes.length == 3) {
    return '${partes[2].padLeft(4, '0')}-${partes[1].padLeft(2, '0')}-'
        '${partes[0].padLeft(2, '0')}';
  }
  return texto;
}

List<int> _enteros(Object? valor) {
  if (valor is! List) return const [];
  return valor.map(_enteroONull).whereType<int>().toList(growable: false);
}

EstadoEquipo _estadoEquipo(Object? valor) => switch (_valor(valor)) {
  'EN_REPARACION' => EstadoEquipo.enReparacion,
  'DADO_DE_BAJA' => EstadoEquipo.dadoDeBaja,
  _ => EstadoEquipo.operativo,
};

TipoEquipo _tipoEquipo(String valor) => switch (_valor(valor)) {
  'LAPTOP' => TipoEquipo.laptop,
  'DESKTOP' || 'COMPUTADORA DE ESCRITORIO' => TipoEquipo.desktop,
  'MONITOR' => TipoEquipo.monitor,
  'IMPRESORA' => TipoEquipo.impresora,
  'PROYECTOR' => TipoEquipo.proyector,
  _ => TipoEquipo.otro,
};

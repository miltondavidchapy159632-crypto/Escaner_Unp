import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Estados de un equipo (mismos que la API del sistema web).
enum EstadoEquipo { operativo, enReparacion, dadoDeBaja }

extension EstadoEquipoX on EstadoEquipo {
  String get etiqueta => switch (this) {
        EstadoEquipo.operativo => 'Operativo',
        EstadoEquipo.enReparacion => 'En reparación',
        EstadoEquipo.dadoDeBaja => 'Dado de baja',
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
}

/// Roles del sistema.
enum RolUsuario { admin, tecnico, solicitante }

extension RolUsuarioX on RolUsuario {
  String get etiqueta => switch (this) {
        RolUsuario.admin => 'Administrador',
        RolUsuario.tecnico => 'Técnico',
        RolUsuario.solicitante => 'Solicitante',
      };
}

enum PrioridadSolicitud { baja, media, alta }

extension PrioridadSolicitudX on PrioridadSolicitud {
  String get etiqueta => switch (this) {
        PrioridadSolicitud.baja => 'Baja',
        PrioridadSolicitud.media => 'Media',
        PrioridadSolicitud.alta => 'Alta',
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
  });

  final int id;
  final String equipoCodigo;
  final String solicitante;
  final String descripcion;
  PrioridadSolicitud prioridad;
  EstadoSolicitud estado;
  String? tecnicoAsignado;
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
  final List<Mantenimiento> historial;

  String get descripcion =>
      [tipo, marca, modelo].where((e) => e.isNotEmpty).join(' ');
}

class Mantenimiento {
  Mantenimiento({
    required this.fecha,
    required this.equipoCodigo,
    required this.tecnicoNombre,
    required this.tipo,
    required this.descripcion,
    required this.resultado,
  });

  final String fecha;
  final String equipoCodigo;
  final String tecnicoNombre;
  final TipoMantenimiento tipo;
  final String descripcion;
  final EstadoEquipo resultado;
}

class Asignacion {
  Asignacion({
    required this.equipoCodigo,
    required this.responsable,
    required this.fechaEntrega,
    required this.fechaPrevista,
    this.fechaDevolucion,
  });

  final String equipoCodigo;
  final String responsable;
  final String fechaEntrega;
  final String fechaPrevista;
  final String? fechaDevolucion;

  bool get activa => fechaDevolucion == null;
}

class UsuarioApp {
  UsuarioApp({
    required this.username,
    required this.nombre,
    required this.rol,
    this.empleadoId,
    this.activo = true,
  });

  final String username;
  final String nombre;
  RolUsuario rol;
  int? empleadoId;
  bool activo;

  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    return partes
        .take(2)
        .map((p) => p.isNotEmpty ? p[0] : '')
        .join()
        .toUpperCase();
  }
}

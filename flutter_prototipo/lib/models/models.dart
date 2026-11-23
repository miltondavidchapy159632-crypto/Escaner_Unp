import 'package:flutter/material.dart';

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
        EstadoEquipo.dadoDeBaja => Color(0xFF94A3B8),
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
enum RolUsuario { admin, tecnico }

extension RolUsuarioX on RolUsuario {
  String get etiqueta => this == RolUsuario.admin ? 'Administrador' : 'Técnico';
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
    this.activo = true,
  });

  final String username;
  final String nombre;
  RolUsuario rol;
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

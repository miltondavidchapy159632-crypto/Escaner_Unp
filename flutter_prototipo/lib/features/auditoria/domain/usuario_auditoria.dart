import 'package:ticontrol_flutter/core/network/api_response.dart';

String _texto(Object? valor) => valor == null ? '' : '$valor';

int _entero(Object? valor) {
  if (valor is int) return valor;
  return int.tryParse(_texto(valor)) ?? 0;
}

int? _enteroNulo(Object? valor) {
  if (valor == null) return null;
  return int.tryParse(_texto(valor));
}

String fechaHoraAuditoria(Object? valor) {
  final texto = _texto(valor);
  if (texto.isEmpty) return '—';
  final partes = texto.split('T');
  final fecha = partes.first;
  final fechaPartes = fecha.split('-');
  final fechaVisible = fechaPartes.length == 3
      ? '${fechaPartes[2]}/${fechaPartes[1]}/${fechaPartes[0]}'
      : fecha;
  if (partes.length < 2) return fechaVisible;
  final hora = partes[1];
  return hora.length >= 5
      ? '$fechaVisible ${hora.substring(0, 5)}'
      : fechaVisible;
}

String duracionAuditoria(int? segundos) {
  if (segundos == null || segundos < 0) return '—';
  if (segundos < 60) return '${segundos}s';
  final minutos = segundos ~/ 60;
  if (minutos < 60) return '${minutos}m ${segundos % 60}s';
  return '${minutos ~/ 60}h ${minutos % 60}m';
}

class UsuarioAuditoria {
  const UsuarioAuditoria({
    required this.username,
    required this.nombre,
    required this.email,
    required this.rol,
    required this.rolLabel,
    required this.facultad,
    required this.activo,
    required this.ultimoAcceso,
    required this.ultimaActividad,
    required this.ultimaIp,
    required this.ultimoDispositivo,
    required this.sesionesActivas,
    required this.acciones,
    required this.ultimaAccion,
    required this.fechaRegistro,
  });

  final String username;
  final String nombre;
  final String email;
  final String rol;
  final String rolLabel;
  final String facultad;
  final bool activo;
  final String ultimoAcceso;
  final String ultimaActividad;
  final String ultimaIp;
  final String ultimoDispositivo;
  final int sesionesActivas;
  final int acciones;
  final String ultimaAccion;
  final String fechaRegistro;

  factory UsuarioAuditoria.fromJson(Map<String, dynamic> json) {
    return UsuarioAuditoria(
      username: _texto(json['username']),
      nombre: _texto(json['nombre']),
      email: _texto(json['email']),
      rol: _texto(json['rol']),
      rolLabel: _texto(json['rolLabel'] ?? json['rol']),
      facultad: _texto(json['facultad']),
      activo: json['activo'] == true || _texto(json['activo']) == 'true',
      ultimoAcceso: _texto(json['ultimoAcceso']),
      ultimaActividad: _texto(json['ultimaActividad']),
      ultimaIp: _texto(json['ultimaIp']),
      ultimoDispositivo: _texto(json['ultimoDispositivo']),
      sesionesActivas: _entero(json['sesionesActivas']),
      acciones: _entero(json['acciones']),
      ultimaAccion: _texto(json['ultimaAccion']),
      fechaRegistro: _texto(json['fechaRegistro']),
    );
  }
}

class ResumenUsuariosAuditoria {
  const ResumenUsuariosAuditoria({
    this.totalUsuarios = 0,
    this.conSesionActiva = 0,
    this.accionesPeriodo = 0,
  });

  final int totalUsuarios;
  final int conSesionActiva;
  final int accionesPeriodo;

  factory ResumenUsuariosAuditoria.fromJson(Map<String, dynamic> json) {
    return ResumenUsuariosAuditoria(
      totalUsuarios: _entero(json['totalUsuarios']),
      conSesionActiva: _entero(json['conSesionActiva']),
      accionesPeriodo: _entero(json['accionesPeriodo']),
    );
  }
}

class UsuariosAuditoriaDatos {
  const UsuariosAuditoriaDatos({required this.resumen, required this.pagina});

  final ResumenUsuariosAuditoria resumen;
  final Pagina<UsuarioAuditoria> pagina;
}

class ResumenUsuarioAuditoria {
  const ResumenUsuarioAuditoria({
    this.sesiones = 0,
    this.sesionesActivas = 0,
    this.acciones = 0,
    this.ultimaActividad = '',
    this.ultimaIp = '',
    this.ultimoDispositivo = '',
  });

  final int sesiones;
  final int sesionesActivas;
  final int acciones;
  final String ultimaActividad;
  final String ultimaIp;
  final String ultimoDispositivo;

  factory ResumenUsuarioAuditoria.fromJson(Map<String, dynamic> json) {
    return ResumenUsuarioAuditoria(
      sesiones: _entero(json['sesiones']),
      sesionesActivas: _entero(json['sesionesActivas']),
      acciones: _entero(json['acciones']),
      ultimaActividad: _texto(json['ultimaActividad']),
      ultimaIp: _texto(json['ultimaIp']),
      ultimoDispositivo: _texto(json['ultimoDispositivo']),
    );
  }
}

class UsuarioAuditoriaDetalle {
  const UsuarioAuditoriaDetalle({required this.usuario, required this.resumen});

  final UsuarioAuditoria usuario;
  final ResumenUsuarioAuditoria resumen;

  factory UsuarioAuditoriaDetalle.fromJson(Map<String, dynamic> json) {
    final usuario = json['usuario'] is Map
        ? Map<String, dynamic>.from(json['usuario'] as Map)
        : <String, dynamic>{};
    final resumen = json['resumen'] is Map
        ? Map<String, dynamic>.from(json['resumen'] as Map)
        : <String, dynamic>{};
    return UsuarioAuditoriaDetalle(
      usuario: UsuarioAuditoria.fromJson(usuario),
      resumen: ResumenUsuarioAuditoria.fromJson(resumen),
    );
  }
}

class SesionAuditoria {
  const SesionAuditoria({
    required this.id,
    required this.iniciadaEn,
    required this.ultimaActividad,
    required this.cerradaEn,
    required this.duracionSegundos,
    required this.ip,
    required this.origen,
    required this.origenLabel,
    required this.dispositivo,
    required this.navegador,
    required this.sistemaOperativo,
    required this.appVersion,
    required this.estado,
    required this.motivoCierre,
    required this.motivoCierreLabel,
  });

  final int id;
  final String iniciadaEn;
  final String ultimaActividad;
  final String cerradaEn;
  final int? duracionSegundos;
  final String ip;
  final String origen;
  final String origenLabel;
  final String dispositivo;
  final String navegador;
  final String sistemaOperativo;
  final String appVersion;
  final String estado;
  final String motivoCierre;
  final String motivoCierreLabel;

  factory SesionAuditoria.fromJson(Map<String, dynamic> json) {
    return SesionAuditoria(
      id: _entero(json['id']),
      iniciadaEn: _texto(json['iniciadaEn']),
      ultimaActividad: _texto(json['ultimaActividad']),
      cerradaEn: _texto(json['cerradaEn']),
      duracionSegundos: _enteroNulo(json['duracionSegundos']),
      ip: _texto(json['ip']),
      origen: _texto(json['origen']),
      origenLabel: _texto(json['origenLabel'] ?? json['origen']),
      dispositivo: _texto(json['dispositivo']),
      navegador: _texto(json['navegador']),
      sistemaOperativo: _texto(json['sistemaOperativo']),
      appVersion: _texto(json['appVersion']),
      estado: _texto(json['estado']),
      motivoCierre: _texto(json['motivoCierre']),
      motivoCierreLabel: _texto(
        json['motivoCierreLabel'] ?? json['motivoCierre'],
      ),
    );
  }
}

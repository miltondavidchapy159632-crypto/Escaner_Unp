class EventoAuditoria {
  const EventoAuditoria({
    required this.fecha,
    required this.modulo,
    required this.moduloLabel,
    required this.accion,
    required this.referencia,
    required this.detalle,
    required this.responsable,
    required this.resultado,
    required this.facultad,
    this.accionLabel = '',
    this.resultadoLabel = '',
    this.ip = '',
    this.dispositivo = '',
    this.sesionId,
  });

  final String fecha;
  final String modulo;
  final String moduloLabel;
  final String accion;
  final String referencia;
  final String detalle;
  final String responsable;
  final String resultado;
  final String facultad;
  final String accionLabel;
  final String resultadoLabel;
  final String ip;
  final String dispositivo;
  final int? sesionId;

  factory EventoAuditoria.fromJson(Map<String, dynamic> json) {
    final fecha = '${json['fecha'] ?? ''}';
    return EventoAuditoria(
      fecha: fecha.length > 16
          ? fecha.substring(0, 16).replaceFirst('T', ' ')
          : fecha,
      modulo: '${json['modulo'] ?? ''}',
      moduloLabel: '${json['moduloLabel'] ?? json['modulo'] ?? ''}',
      accion: '${json['accion'] ?? ''}',
      referencia: '${json['referencia'] ?? ''}',
      detalle: '${json['detalle'] ?? ''}',
      responsable: '${json['responsable'] ?? ''}',
      resultado: '${json['resultado'] ?? ''}',
      facultad: '${json['facultad'] ?? ''}',
      accionLabel: '${json['accionLabel'] ?? json['accion'] ?? ''}',
      resultadoLabel: '${json['resultadoLabel'] ?? json['resultado'] ?? ''}',
      ip: '${json['ip'] ?? ''}',
      dispositivo: '${json['dispositivo'] ?? ''}',
      sesionId: json['sesionId'] is int
          ? json['sesionId'] as int
          : int.tryParse('${json['sesionId'] ?? ''}'),
    );
  }
}

class AuditoriaResumen {
  const AuditoriaResumen({
    this.totalEventos = 0,
    this.equiposDadosDeBaja = 0,
    this.asignacionesVencidas = 0,
    this.solicitudesPendientes = 0,
    this.usuariosInactivos = 0,
  });

  final int totalEventos;
  final int equiposDadosDeBaja;
  final int asignacionesVencidas;
  final int solicitudesPendientes;
  final int usuariosInactivos;

  factory AuditoriaResumen.fromJson(Map<String, dynamic> json) {
    int entero(String clave) {
      final valor = json[clave];
      return valor is int ? valor : int.tryParse('$valor') ?? 0;
    }

    return AuditoriaResumen(
      totalEventos: entero('totalEventos'),
      equiposDadosDeBaja: entero('equiposDadosDeBaja'),
      asignacionesVencidas: entero('asignacionesVencidas'),
      solicitudesPendientes: entero('solicitudesPendientes'),
      usuariosInactivos: entero('usuariosInactivos'),
    );
  }
}

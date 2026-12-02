import 'package:ticontrol_flutter/shared/models/models.dart';

class PerfilDatos {
  const PerfilDatos({
    required this.usuario,
    this.tarjetas = const [],
    this.equipos = const [],
    this.solicitudes = const [],
    this.solicitudesAsignadas = const [],
    this.intervenciones = const [],
    this.actividad = const [],
  });

  final UsuarioApp usuario;
  final List<TarjetaPerfil> tarjetas;
  final List<Asignacion> equipos;
  final List<SolicitudMantenimiento> solicitudes;
  final List<SolicitudMantenimiento> solicitudesAsignadas;
  final List<Mantenimiento> intervenciones;
  final List<ActividadPerfil> actividad;

  factory PerfilDatos.fromJson(Map<String, dynamic> json) {
    return PerfilDatos(
      usuario: UsuarioApp.fromJson(mapaDeJson(json['usuario'])),
      tarjetas: _lista(json['tarjetas']).map(TarjetaPerfil.fromJson).toList(),
      equipos: _lista(json['equipos']).map(Asignacion.fromJson).toList(),
      solicitudes: _lista(json['solicitudes'])
          .map(SolicitudMantenimiento.fromJson)
          .toList(),
      solicitudesAsignadas: _lista(json['solicitudesAsignadas'])
          .map(SolicitudMantenimiento.fromJson)
          .toList(),
      intervenciones: _lista(json['intervenciones'])
          .map(Mantenimiento.fromJson)
          .toList(),
      actividad: _lista(json['actividad'])
          .map(ActividadPerfil.fromJson)
          .toList(),
    );
  }
}

class TarjetaPerfil {
  const TarjetaPerfil({
    required this.clave,
    required this.etiqueta,
    required this.valor,
  });

  final String clave;
  final String etiqueta;
  final int valor;

  factory TarjetaPerfil.fromJson(Map<String, dynamic> json) {
    final valor = json['valor'];
    return TarjetaPerfil(
      clave: '${json['clave'] ?? ''}',
      etiqueta: '${json['etiqueta'] ?? ''}',
      valor: valor is int ? valor : int.tryParse('$valor') ?? 0,
    );
  }
}

class ActividadPerfil {
  const ActividadPerfil({
    required this.tipo,
    required this.fecha,
    required this.titulo,
    required this.detalle,
    required this.resultado,
  });

  final String tipo;
  final String fecha;
  final String titulo;
  final String detalle;
  final String resultado;

  factory ActividadPerfil.fromJson(Map<String, dynamic> json) {
    return ActividadPerfil(
      tipo: '${json['tipo'] ?? ''}',
      fecha: _fechaVisible('${json['fecha'] ?? ''}'),
      titulo: '${json['titulo'] ?? ''}',
      detalle: '${json['detalle'] ?? ''}',
      resultado: '${json['resultado'] ?? ''}',
    );
  }
}

String _fechaVisible(String texto) {
  final fecha = DateTime.tryParse(texto);
  if (fecha == null) return texto;
  return '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
}

List<Map<String, dynamic>> _lista(Object? valor) {
  if (valor is! List) return const [];
  return valor
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

Map<String, dynamic> mapaDeJson(Object? valor) {
  if (valor is Map<String, dynamic>) return valor;
  if (valor is Map) return Map<String, dynamic>.from(valor);
  return const {};
}

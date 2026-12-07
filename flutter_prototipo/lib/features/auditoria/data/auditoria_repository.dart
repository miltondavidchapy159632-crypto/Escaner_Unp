import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/auditoria_datos.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/usuario_auditoria.dart';

class AuditoriaConsulta extends ConsultaLista {
  const AuditoriaConsulta({
    super.pagina,
    super.tamanoPagina,
    this.modulo,
    this.usuario,
    this.accion,
    this.desde,
    this.hasta,
  });

  final String? modulo;
  final String? usuario;
  final String? accion;
  final String? desde;
  final String? hasta;

  @override
  bool operator ==(Object other) =>
      other is AuditoriaConsulta &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.modulo == modulo &&
      other.usuario == usuario &&
      other.accion == accion &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode =>
      Object.hash(pagina, tamanoPagina, modulo, usuario, accion, desde, hasta);
}

class UsuariosAuditoriaConsulta extends ConsultaLista {
  const UsuariosAuditoriaConsulta({
    super.pagina,
    super.tamanoPagina,
    this.search = '',
    this.rol,
    this.activo,
    this.desde,
    this.hasta,
  });

  final String search;
  final String? rol;
  final String? activo;
  final String? desde;
  final String? hasta;

  @override
  bool operator ==(Object other) =>
      other is UsuariosAuditoriaConsulta &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.search == search &&
      other.rol == rol &&
      other.activo == activo &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode =>
      Object.hash(pagina, tamanoPagina, search, rol, activo, desde, hasta);
}

class SesionesAuditoriaConsulta extends ConsultaLista {
  const SesionesAuditoriaConsulta({
    required this.username,
    super.pagina,
    super.tamanoPagina,
    this.estado,
    this.desde,
    this.hasta,
  });

  final String username;
  final String? estado;
  final String? desde;
  final String? hasta;

  @override
  bool operator ==(Object other) =>
      other is SesionesAuditoriaConsulta &&
      other.username == username &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.estado == estado &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode =>
      Object.hash(username, pagina, tamanoPagina, estado, desde, hasta);
}

class ActividadAuditoriaConsulta extends ConsultaLista {
  const ActividadAuditoriaConsulta({
    required this.username,
    super.pagina,
    super.tamanoPagina,
    this.modulo,
    this.resultado,
    this.desde,
    this.hasta,
  });

  final String username;
  final String? modulo;
  final String? resultado;
  final String? desde;
  final String? hasta;

  @override
  bool operator ==(Object other) =>
      other is ActividadAuditoriaConsulta &&
      other.username == username &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.modulo == modulo &&
      other.resultado == resultado &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode => Object.hash(
    username,
    pagina,
    tamanoPagina,
    modulo,
    resultado,
    desde,
    hasta,
  );
}

class AuditoriaRepository {
  AuditoriaRepository(this._api);

  final ApiClient _api;

  Future<AuditoriaDatos> obtener(AuditoriaConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'auditoria/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.modulo?.trim().isNotEmpty == true)
          'modulo': consulta.modulo,
        if (consulta.usuario?.trim().isNotEmpty == true)
          'usuario': consulta.usuario,
        if (consulta.accion?.trim().isNotEmpty == true)
          'accion': consulta.accion,
        if (consulta.desde?.trim().isNotEmpty == true) 'desde': consulta.desde,
        if (consulta.hasta?.trim().isNotEmpty == true) 'hasta': consulta.hasta,
      },
    );
    return AuditoriaDatos.fromJson(mapaApi(response.data));
  }

  Future<UsuariosAuditoriaDatos> usuarios(
    UsuariosAuditoriaConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'auditoria/usuarios/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.search.trim().isNotEmpty) 'search': consulta.search.trim(),
        if (consulta.rol?.trim().isNotEmpty == true) 'rol': consulta.rol,
        if (consulta.activo?.trim().isNotEmpty == true)
          'activo': consulta.activo,
        if (consulta.desde?.trim().isNotEmpty == true) 'desde': consulta.desde,
        if (consulta.hasta?.trim().isNotEmpty == true) 'hasta': consulta.hasta,
      },
    );
    final json = mapaApi(response.data);
    final resumen = json['resumen'] is Map
        ? Map<String, dynamic>.from(json['resumen'] as Map)
        : <String, dynamic>{};
    return UsuariosAuditoriaDatos(
      resumen: ResumenUsuariosAuditoria.fromJson(resumen),
      pagina: Pagina<UsuarioAuditoria>.fromJson(
        response.data,
        UsuarioAuditoria.fromJson,
      ),
    );
  }

  Future<UsuarioAuditoriaDetalle> detalleUsuario(String username) async {
    final response = await _api.dio.get<dynamic>(
      'auditoria/usuarios/${Uri.encodeComponent(username)}/',
    );
    return UsuarioAuditoriaDetalle.fromJson(mapaApi(response.data));
  }

  Future<Pagina<SesionAuditoria>> sesiones(
    SesionesAuditoriaConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'auditoria/usuarios/${Uri.encodeComponent(consulta.username)}/sesiones/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.estado?.trim().isNotEmpty == true)
          'estado': consulta.estado,
        if (consulta.desde?.trim().isNotEmpty == true) 'desde': consulta.desde,
        if (consulta.hasta?.trim().isNotEmpty == true) 'hasta': consulta.hasta,
      },
    );
    return Pagina<SesionAuditoria>.fromJson(
      response.data,
      SesionAuditoria.fromJson,
    );
  }

  Future<Pagina<EventoAuditoria>> actividad(
    ActividadAuditoriaConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'auditoria/usuarios/${Uri.encodeComponent(consulta.username)}/actividad/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.modulo?.trim().isNotEmpty == true)
          'modulo': consulta.modulo,
        if (consulta.resultado?.trim().isNotEmpty == true)
          'resultado': consulta.resultado,
        if (consulta.desde?.trim().isNotEmpty == true) 'desde': consulta.desde,
        if (consulta.hasta?.trim().isNotEmpty == true) 'hasta': consulta.hasta,
      },
    );
    return Pagina<EventoAuditoria>.fromJson(
      response.data,
      EventoAuditoria.fromJson,
    );
  }
}

final auditoriaRepositoryProvider = Provider<AuditoriaRepository>((ref) {
  return AuditoriaRepository(ref.watch(apiClientProvider));
});

final auditoriaProvider = FutureProvider.autoDispose
    .family<AuditoriaDatos, AuditoriaConsulta>((ref, consulta) {
      return ref.watch(auditoriaRepositoryProvider).obtener(consulta);
    });

final usuariosAuditoriaProvider = FutureProvider.autoDispose
    .family<UsuariosAuditoriaDatos, UsuariosAuditoriaConsulta>((ref, consulta) {
      return ref.watch(auditoriaRepositoryProvider).usuarios(consulta);
    });

final usuarioAuditoriaDetalleProvider = FutureProvider.autoDispose
    .family<UsuarioAuditoriaDetalle, String>((ref, username) {
      return ref.watch(auditoriaRepositoryProvider).detalleUsuario(username);
    });

final sesionesAuditoriaProvider = FutureProvider.autoDispose
    .family<Pagina<SesionAuditoria>, SesionesAuditoriaConsulta>((
      ref,
      consulta,
    ) {
      return ref.watch(auditoriaRepositoryProvider).sesiones(consulta);
    });

final actividadAuditoriaProvider = FutureProvider.autoDispose
    .family<Pagina<EventoAuditoria>, ActividadAuditoriaConsulta>((
      ref,
      consulta,
    ) {
      return ref.watch(auditoriaRepositoryProvider).actividad(consulta);
    });

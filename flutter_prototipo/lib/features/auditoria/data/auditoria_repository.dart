import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/auditoria_datos.dart';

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
}

final auditoriaRepositoryProvider = Provider<AuditoriaRepository>((ref) {
  return AuditoriaRepository(ref.watch(apiClientProvider));
});

final auditoriaProvider = FutureProvider.autoDispose
    .family<AuditoriaDatos, AuditoriaConsulta>((ref, consulta) {
      return ref.watch(auditoriaRepositoryProvider).obtener(consulta);
    });

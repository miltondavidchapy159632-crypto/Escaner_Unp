import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class FacultadesConsulta extends ConsultaLista {
  const FacultadesConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.activo,
  });

  final bool? activo;

  @override
  bool operator ==(Object other) =>
      other is FacultadesConsulta &&
      other.busqueda == busqueda &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.activo == activo;

  @override
  int get hashCode => Object.hash(busqueda, pagina, tamanoPagina, activo);
}

class TecnicosConsulta extends ConsultaLista {
  const TecnicosConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.facultadId,
  });

  final int? facultadId;

  @override
  bool operator ==(Object other) =>
      other is TecnicosConsulta &&
      other.busqueda == busqueda &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.facultadId == facultadId;

  @override
  int get hashCode => Object.hash(busqueda, pagina, tamanoPagina, facultadId);
}

class CatalogosRepository {
  CatalogosRepository(this._api);

  final ApiClient _api;

  Future<Pagina<FacultadResumen>> facultades(
    FacultadesConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'facultades/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.activo != null) 'activo': '${consulta.activo}',
      },
    );
    return Pagina.fromJson(response.data, FacultadResumen.fromJson);
  }

  Future<FacultadResumen> facultad(int id) async {
    final response = await _api.dio.get<dynamic>('facultades/$id/');
    return FacultadResumen.fromJson(mapaApi(response.data));
  }

  Future<FacultadResumen> crearFacultad({
    required String nombre,
    bool activo = true,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'facultades/',
      data: {'nombre': nombre, 'activo': activo},
    );
    return FacultadResumen.fromJson(mapaApi(response.data));
  }

  Future<FacultadResumen> actualizarFacultad({
    required int id,
    required String nombre,
    required bool activo,
  }) async {
    final response = await _api.dio.patch<dynamic>(
      'facultades/$id/',
      data: {'nombre': nombre, 'activo': activo},
    );
    return FacultadResumen.fromJson(mapaApi(response.data));
  }

  Future<List<UsuarioApp>> tecnicos(TecnicosConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'tecnicos/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.facultadId != null) 'facultad': consulta.facultadId,
      },
    );
    return listaApi(response.data).map(UsuarioApp.fromJson).toList();
  }
}

final catalogosRepositoryProvider = Provider<CatalogosRepository>((ref) {
  return CatalogosRepository(ref.watch(apiClientProvider));
});

final facultadesProvider = FutureProvider.autoDispose
    .family<Pagina<FacultadResumen>, FacultadesConsulta>((ref, consulta) {
      return ref.watch(catalogosRepositoryProvider).facultades(consulta);
    });

final facultadProvider = FutureProvider.autoDispose
    .family<FacultadResumen, int>((ref, id) {
      return ref.watch(catalogosRepositoryProvider).facultad(id);
    });

final tecnicosProvider = FutureProvider.autoDispose
    .family<List<UsuarioApp>, TecnicosConsulta>((ref, consulta) {
      return ref.watch(catalogosRepositoryProvider).tecnicos(consulta);
    });

final facultadesActivasProvider =
    FutureProvider.autoDispose<List<FacultadResumen>>((ref) async {
      final pagina = await ref.watch(
        facultadesProvider(
          const FacultadesConsulta(activo: true, tamanoPagina: 100),
        ).future,
      );
      return pagina.results;
    });

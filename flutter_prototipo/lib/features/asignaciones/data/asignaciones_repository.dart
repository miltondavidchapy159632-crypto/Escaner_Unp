import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class AsignacionesRepository {
  AsignacionesRepository(this._api);

  final ApiClient _api;

  Future<List<Asignacion>> listar() async {
    final response = await _api.dio.get<dynamic>('asignaciones/');
    return listaApi(response.data).map(Asignacion.fromJson).toList();
  }

  Future<Asignacion> crear({
    required String equipoCodigo,
    required int responsableId,
    required String fechaEntrega,
    String? fechaPrevista,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'asignaciones/',
      data: {
        'equipoCodigo': equipoCodigo,
        'responsableId': responsableId,
        'fechaEntrega': fechaEntrega,
        if (fechaPrevista != null && fechaPrevista.isNotEmpty)
          'fechaPrevista': fechaPrevista,
      },
    );
    return Asignacion.fromJson(mapaApi(response.data));
  }
}

final asignacionesRepositoryProvider = Provider<AsignacionesRepository>((ref) {
  return AsignacionesRepository(ref.watch(apiClientProvider));
});

final asignacionesProvider = FutureProvider.autoDispose<List<Asignacion>>((
  ref,
) {
  return ref.watch(asignacionesRepositoryProvider).listar();
});

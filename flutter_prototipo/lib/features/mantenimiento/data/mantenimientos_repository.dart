import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class MantenimientosRepository {
  MantenimientosRepository(this._api);

  final ApiClient _api;

  Future<List<Mantenimiento>> listar() async {
    final response = await _api.dio.get<dynamic>('mantenimientos/');
    return listaApi(response.data).map(Mantenimiento.fromJson).toList();
  }
}

final mantenimientosRepositoryProvider =
    Provider<MantenimientosRepository>((ref) {
  return MantenimientosRepository(ref.watch(apiClientProvider));
});

final mantenimientosProvider =
    FutureProvider.autoDispose<List<Mantenimiento>>((ref) {
  return ref.watch(mantenimientosRepositoryProvider).listar();
});

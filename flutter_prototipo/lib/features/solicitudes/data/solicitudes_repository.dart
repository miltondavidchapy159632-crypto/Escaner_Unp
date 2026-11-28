import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class SolicitudesRepository {
  SolicitudesRepository(this._api);

  final ApiClient _api;

  Future<List<SolicitudMantenimiento>> listar() async {
    final response = await _api.dio.get<dynamic>('solicitudes/');
    return listaApi(response.data)
        .map(SolicitudMantenimiento.fromJson)
        .toList();
  }
}

final solicitudesRepositoryProvider = Provider<SolicitudesRepository>((ref) {
  return SolicitudesRepository(ref.watch(apiClientProvider));
});

final solicitudesProvider =
    FutureProvider.autoDispose<List<SolicitudMantenimiento>>((ref) {
  return ref.watch(solicitudesRepositoryProvider).listar();
});

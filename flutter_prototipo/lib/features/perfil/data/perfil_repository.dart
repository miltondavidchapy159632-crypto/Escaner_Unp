import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/perfil/domain/perfil_datos.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class PerfilRepository {
  PerfilRepository(this._api);

  final ApiClient _api;

  Future<PerfilDatos> obtener() async {
    final response = await _api.dio.get<dynamic>('perfil/');
    return PerfilDatos.fromJson(mapaApi(response.data));
  }

  Future<UsuarioApp> actualizar({
    required String nombres,
    required String apellidos,
    required String email,
  }) async {
    final response = await _api.dio.patch<dynamic>(
      'perfil/',
      data: {
        'first_name': nombres.trim(),
        'last_name': apellidos.trim(),
        'email': email.trim(),
      },
    );
    return PerfilDatos.fromJson(mapaApi(response.data)).usuario;
  }

  Future<void> cambiarPassword({
    required String actual,
    required String nueva,
    required String confirmacion,
  }) async {
    await _api.dio.post<dynamic>(
      'auth/password/',
      data: {
        'passwordActual': actual,
        'passwordNueva': nueva,
        'passwordConfirmacion': confirmacion,
      },
    );
  }
}

final perfilRepositoryProvider = Provider<PerfilRepository>((ref) {
  return PerfilRepository(ref.watch(apiClientProvider));
});

final perfilProvider = FutureProvider.autoDispose<PerfilDatos>((ref) {
  return ref.watch(perfilRepositoryProvider).obtener();
});

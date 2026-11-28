import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class UsuariosRepository {
  UsuariosRepository(this._api);

  final ApiClient _api;

  Future<List<UsuarioApp>> listar() async {
    final response = await _api.dio.get<dynamic>('usuarios/');
    return listaApi(response.data).map(UsuarioApp.fromJson).toList();
  }
}

final usuariosRepositoryProvider = Provider<UsuariosRepository>((ref) {
  return UsuariosRepository(ref.watch(apiClientProvider));
});

final usuariosProvider = FutureProvider.autoDispose<List<UsuarioApp>>((ref) {
  return ref.watch(usuariosRepositoryProvider).listar();
});

/// Valida en cliente el rol, el estado y la facultad del responsable.
bool solicitantePuedeResponsabilizar(UsuarioApp usuario, Equipo equipo) {
  if (usuario.id <= 0 || !usuario.activo || !usuario.esSolicitante) {
    return false;
  }

  final facultadId = equipo.facultadId;
  if (facultadId != null) {
    return usuario.facultadId == facultadId ||
        usuario.facultades.any((facultad) => facultad.id == facultadId);
  }

  final nombre = equipo.facultadNombre.trim().toLowerCase();
  if (nombre.isEmpty) return false;
  return usuario.facultadNombre.trim().toLowerCase() == nombre ||
      usuario.facultades.any(
        (facultad) => facultad.nombre.trim().toLowerCase() == nombre,
      );
}

/// Solicitantes habilitados para ser responsables de nuevas asignaciones.
final solicitantesActivosProvider =
    FutureProvider.autoDispose<List<UsuarioApp>>((ref) async {
      final usuarios = await ref.watch(usuariosProvider.future);
      return usuarios
          .where(
            (usuario) =>
                usuario.id > 0 && usuario.activo && usuario.esSolicitante,
          )
          .toList();
    });

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class UsuariosConsulta extends ConsultaLista {
  const UsuariosConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.rol,
    this.facultadId,
  });

  final String? rol;
  final int? facultadId;

  @override
  bool operator ==(Object other) {
    return other is UsuariosConsulta &&
        other.busqueda == busqueda &&
        other.pagina == pagina &&
        other.tamanoPagina == tamanoPagina &&
        other.rol == rol &&
        other.facultadId == facultadId;
  }

  @override
  int get hashCode =>
      Object.hash(busqueda, pagina, tamanoPagina, rol, facultadId);
}

class UsuariosRepository {
  UsuariosRepository(this._api);

  final ApiClient _api;

  Future<Pagina<UsuarioApp>> listar(UsuariosConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'usuarios/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.rol != null && consulta.rol!.isNotEmpty)
          'rol': consulta.rol,
        if (consulta.facultadId != null) 'facultad': consulta.facultadId,
      },
    );
    return Pagina.fromJson(response.data, UsuarioApp.fromJson);
  }

  Future<UsuarioApp> detalle(String username) async {
    final response = await _api.dio.get<dynamic>(
      'usuarios/${Uri.encodeComponent(username)}/',
    );
    return UsuarioApp.fromJson(mapaApi(response.data));
  }

  Future<UsuarioApp> crear({
    required String username,
    required String password,
    required String nombres,
    required String apellidos,
    required String email,
    required RolUsuario rol,
    required bool activo,
    int? facultadId,
    List<int> facultadesIds = const [],
  }) async {
    final response = await _api.dio.post<dynamic>(
      'usuarios/',
      data: _payload(
        username: username,
        password: password,
        nombres: nombres,
        apellidos: apellidos,
        email: email,
        rol: rol,
        activo: activo,
        facultadId: facultadId,
        facultadesIds: facultadesIds,
      ),
    );
    return UsuarioApp.fromJson(mapaApi(response.data));
  }

  Future<UsuarioApp> actualizar(
    String username, {
    String? password,
    required String nombres,
    required String apellidos,
    required String email,
    required RolUsuario rol,
    required bool activo,
    int? facultadId,
    List<int> facultadesIds = const [],
  }) async {
    final response = await _api.dio.patch<dynamic>(
      'usuarios/${Uri.encodeComponent(username)}/',
      data: _payload(
        username: username,
        password: password,
        nombres: nombres,
        apellidos: apellidos,
        email: email,
        rol: rol,
        activo: activo,
        facultadId: facultadId,
        facultadesIds: facultadesIds,
      ),
    );
    return UsuarioApp.fromJson(mapaApi(response.data));
  }

  static Map<String, dynamic> _payload({
    required String username,
    required String? password,
    required String nombres,
    required String apellidos,
    required String email,
    required RolUsuario rol,
    required bool activo,
    required int? facultadId,
    required List<int> facultadesIds,
  }) => {
    'username': username.trim(),
    if (password != null && password.isNotEmpty) 'password': password,
    'first_name': nombres.trim(),
    'last_name': apellidos.trim(),
    'email': email.trim(),
    'rol': rol.codigo,
    'is_active': activo,
    'facultadId': rol == RolUsuario.solicitante ? facultadId : null,
    'facultadesIds': rol == RolUsuario.tecnico ? facultadesIds : const <int>[],
  };
}

final usuariosRepositoryProvider = Provider<UsuariosRepository>((ref) {
  return UsuariosRepository(ref.watch(apiClientProvider));
});

final usuariosProvider = FutureProvider.autoDispose
    .family<Pagina<UsuarioApp>, UsuariosConsulta>((ref, consulta) {
      return ref.watch(usuariosRepositoryProvider).listar(consulta);
    });

final usuarioDetalleProvider = FutureProvider.autoDispose
    .family<UsuarioApp, String>((ref, username) {
      return ref.watch(usuariosRepositoryProvider).detalle(username);
    });

/// Valida en cliente el rol, el estado y la facultad del responsable.
bool solicitantePuedeResponsabilizar(UsuarioApp usuario, Equipo equipo) {
  if (usuario.id <= 0 || !usuario.activo || !usuario.esSolicitante) {
    return false;
  }

  final facultadId = equipo.facultadId;
  final facultadResponsable = usuario.facultadId;
  if (facultadId == null || facultadResponsable == null) return false;
  return facultadResponsable == facultadId;
}

/// Solicitantes habilitados para ser responsables de nuevas asignaciones.
final solicitantesProvider = FutureProvider.autoDispose<List<UsuarioApp>>((
  ref,
) async {
  final pagina = await ref
      .watch(usuariosRepositoryProvider)
      .listar(
        UsuariosConsulta(rol: RolUsuario.solicitante.codigo, tamanoPagina: 100),
      );
  return pagina.results;
});

final solicitantesActivosProvider =
    FutureProvider.autoDispose<List<UsuarioApp>>((ref) async {
      final usuarios = await ref.watch(solicitantesProvider.future);
      return usuarios
          .where(
            (usuario) =>
                usuario.id > 0 && usuario.activo && usuario.esSolicitante,
          )
          .toList();
    });

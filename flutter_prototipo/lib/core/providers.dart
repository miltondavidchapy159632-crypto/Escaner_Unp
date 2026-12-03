import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/config/server_config.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_gateway.dart';
import 'package:ticontrol_flutter/features/auth/presentation/auth_controller.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';

/// Punto de composición de infraestructura y autenticación.
final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final baseUrl = ref.watch(
    serverConfigProvider.select((config) => config.baseUrl),
  );
  final client = ApiClient(
    baseUrl: baseUrl,
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(client.close);
  return client;
});

final authGatewayProvider = Provider<AuthGateway>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

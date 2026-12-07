import 'package:flutter/foundation.dart';

/// Identificación best-effort del cliente para la bitácora de auditoría.
///
/// No se agregan dependencias nativas: la plataforma se obtiene de Flutter y
/// el backend completa el sistema operativo y el navegador con el User-Agent.
class ClientInfo {
  const ClientInfo._();

  static const String version = '3.0.0+3';

  static String get platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  static String get deviceName {
    if (kIsWeb) return 'Navegador web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Dispositivo Android',
      TargetPlatform.iOS => 'iPhone/iPad',
      TargetPlatform.windows => 'Equipo Windows',
      TargetPlatform.macOS => 'Equipo macOS',
      TargetPlatform.linux => 'Equipo Linux',
      TargetPlatform.fuchsia => 'Dispositivo Flutter',
    };
  }

  static String get deviceOs {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  static Map<String, String> get headers => {
    'X-Client': 'flutter',
    'X-Client-Platform': platform,
    'X-Client-Version': version,
    'X-Device-Name': deviceName,
    'X-Device-Os': deviceOs,
  };
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Busca en la red local un servidor Control TI que responda en `/health/`.
///
/// Solo explora direcciones privadas y el puerto indicado. No envía datos
/// personales: únicamente consulta el estado público del backend.
class ServerDiscovery {
  const ServerDiscovery({this.port = 8010});

  final int port;

  static const _timeout = Duration(milliseconds: 350);
  static const _healthTimeout = Duration(milliseconds: 700);
  static const _concurrency = 32;

  /// Comprueba si una URL de API concreta responde en `/health/`.
  Future<bool> isReachable(String baseUrl) async {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return false;
    final healthUri = Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: '/health/',
    );
    final client = HttpClient()
      ..connectionTimeout = _healthTimeout
      ..findProxy = ((_) => 'DIRECT');
    try {
      return await _probeUri(healthUri, client, timeout: _healthTimeout);
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> discover() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    final prefixes = <String>{};

    for (final interface in interfaces) {
      final name = interface.name.toLowerCase();
      if (name.contains('rmnet') || name.contains('cellular')) continue;
      for (final address in interface.addresses) {
        if (!_isPrivate(address.address)) continue;
        final parts = address.address.split('.');
        if (parts.length != 4) continue;
        prefixes.add('${parts[0]}.${parts[1]}.${parts[2]}');
      }
    }

    if (prefixes.isEmpty) return null;

    final ordenadas = prefixes.toList()
      ..sort((a, b) {
        final prioridadA = _priority(a);
        final prioridadB = _priority(b);
        return prioridadA.compareTo(prioridadB);
      });

    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..findProxy = ((_) => 'DIRECT');
    try {
      for (final prefix in ordenadas) {
        final encontrada = await _scanPrefix(prefix, client);
        if (encontrada != null) return encontrada;
      }
    } finally {
      client.close(force: true);
    }
    return null;
  }

  Future<String?> _scanPrefix(String prefix, HttpClient client) async {
    var next = 0;
    String? found;

    Future<void> worker() async {
      while (found == null) {
        final hostNumber = next++;
        if (hostNumber >= 254) return;
        final host = '$prefix.${hostNumber + 1}';
        if (await _probe(host, client)) {
          found ??= 'http://$host:$port/api/';
        }
      }
    }

    await Future.wait(List.generate(_concurrency, (_) => worker()));
    return found;
  }

  Future<bool> _probe(String host, HttpClient client) async {
    return _probeUri(
      Uri(scheme: 'http', host: host, port: port, path: '/health/'),
      client,
    );
  }

  Future<bool> _probeUri(
    Uri uri,
    HttpClient client, {
    Duration timeout = _timeout,
  }) async {
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.connectionHeader, 'close');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) {
        await response.drain<void>();
        return false;
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      return body.contains('"status"') && body.contains('"database"');
    } catch (_) {
      return false;
    }
  }

  static bool _isPrivate(String address) {
    final parts = address.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((part) => part == null)) return false;
    final first = parts[0]!;
    final second = parts[1]!;
    if (first == 10) return true;
    if (first == 192 && second == 168) return true;
    if (first == 172 && second >= 16 && second <= 31) return true;
    return false;
  }

  static int _priority(String prefix) {
    if (prefix.startsWith('192.168.')) return 0;
    if (prefix.startsWith('10.')) return 1;
    return 2;
  }
}

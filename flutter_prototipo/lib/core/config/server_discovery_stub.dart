/// La detección automática solo está disponible en plataformas con sockets.
class ServerDiscovery {
  const ServerDiscovery({this.port = 8010});

  final int port;

  Future<bool> isReachable(String baseUrl) async => false;

  Future<String?> discover() async => null;
}

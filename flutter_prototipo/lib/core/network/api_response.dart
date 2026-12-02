const int tamanoPaginaApi = 20;

class ConsultaLista {
  const ConsultaLista({
    this.busqueda = '',
    this.pagina = 1,
    this.tamanoPagina = tamanoPaginaApi,
  });

  final String busqueda;
  final int pagina;
  final int tamanoPagina;
}

/// Normaliza respuestas DRF: listas directas o páginas `{results: [...]}`.
Map<String, dynamic> mapaApi(Object? data) {
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  return const {};
}

List<Map<String, dynamic>> listaApi(Object? data) {
  final Object? fuente = data is Map ? (data['results'] ?? data['data']) : data;
  if (fuente is List) {
    return fuente.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }
  return const [];
}

class Pagina<T> {
  const Pagina({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final List<T> results;
  final String? next;
  final String? previous;

  bool get tieneSiguiente => next != null && next!.isNotEmpty;
  bool get tieneAnterior => previous != null && previous!.isNotEmpty;

  factory Pagina.fromJson(
    Object? data,
    T Function(Map<String, dynamic> json) convertir,
  ) {
    final json = mapaApi(data);
    final resultados = listaApi(data).map(convertir).toList(growable: false);
    return Pagina<T>(
      count: json['count'] is int ? json['count'] as int : resultados.length,
      results: resultados,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
    );
  }
}

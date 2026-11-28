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

import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';

class AuditoriaDatos {
  const AuditoriaDatos({required this.resumen, required this.eventos});

  final AuditoriaResumen resumen;
  final PaginaAuditoria eventos;

  factory AuditoriaDatos.fromJson(Map<String, dynamic> json) {
    final resultados = json['results'] ?? json['eventos'];
    return AuditoriaDatos(
      resumen: AuditoriaResumen.fromJson(
        json['resumen'] is Map
            ? Map<String, dynamic>.from(json['resumen'] as Map)
            : const {},
      ),
      eventos: PaginaAuditoria(
        resultados: resultados is List
            ? resultados
                  .whereType<Map>()
                  .map(
                    (e) =>
                        EventoAuditoria.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
            : const [],
        count: _entero(json['count'] ?? json['resumen']?['totalEventos']),
        tieneAnterior: json['previous'] != null,
        tieneSiguiente: json['next'] != null,
      ),
    );
  }

  static int _entero(Object? value) =>
      value is int ? value : int.tryParse('$value') ?? 0;
}

class PaginaAuditoria {
  const PaginaAuditoria({
    required this.resultados,
    required this.count,
    required this.tieneAnterior,
    required this.tieneSiguiente,
  });

  final List<EventoAuditoria> resultados;
  final int count;
  final bool tieneAnterior;
  final bool tieneSiguiente;
}

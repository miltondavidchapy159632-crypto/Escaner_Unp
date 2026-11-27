import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Ficha completa de un equipo con historial y etiqueta (mock).
class EquipoDetalleScreen extends StatelessWidget {
  const EquipoDetalleScreen({super.key, required this.equipo});

  final Equipo equipo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(equipo.codigo),
        actions: [
          IconButton(
            tooltip: 'Imprimir etiqueta',
            icon: const Icon(Icons.print_rounded, color: ctTextoSuave),
            onPressed: () => _mostrarEtiqueta(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          equipo.descripcion,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      PillEstado(estado: equipo.estado),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _fila('Código', equipo.codigo),
                  _fila('Tipo', equipo.tipo),
                  _fila('Marca / Modelo', '${equipo.marca} ${equipo.modelo}'),
                  _fila('Serie', equipo.serie),
                  _fila('Adquisición', equipo.fechaAdquisicion),
                  _fila('Ubicación', equipo.ubicacion),
                  _fila(
                      'Observaciones',
                      equipo.observaciones.isEmpty
                          ? '—'
                          : equipo.observaciones),
                  _fila('Responsable',
                      equipo.responsable ?? 'Sin asignación activa'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Historial de mantenimiento',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (equipo.historial.isEmpty)
            const Text(
              'Sin mantenimientos registrados.',
              style: TextStyle(color: ctTextoMudo, fontSize: 12.5),
            )
          else
            for (final m in equipo.historial)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading:
                      const Icon(Icons.history_rounded, color: ctTextoSuave),
                  title: Text('${m.tipo.etiqueta} · ${m.fecha}',
                      style: const TextStyle(fontSize: 13)),
                  subtitle: Text(m.descripcion,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: PillEstado(estado: m.resultado),
                ),
              ),
        ],
      ),
    );
  }

  Widget _fila(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(etiqueta,
                style: const TextStyle(color: ctTextoMudo, fontSize: 12.5)),
          ),
          Expanded(
            child: Text(valor, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  void _mostrarEtiqueta(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CONTROL TI',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    'INVENTARIO',
                    style: TextStyle(
                        color: Colors.black54, fontSize: 9, letterSpacing: 1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                equipo.codigo,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_rounded, color: Colors.black, size: 28),
                    SizedBox(width: 8),
                    Text(
                      'CÓDIGO DE BARRAS (demo)',
                      style: TextStyle(color: Colors.black54, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${equipo.tipo} · ${equipo.marca} ${equipo.modelo}',
                style: const TextStyle(color: Colors.black, fontSize: 10),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

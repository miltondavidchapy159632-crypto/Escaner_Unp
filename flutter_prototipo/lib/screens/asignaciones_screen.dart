import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Asignaciones (solo admin): historial con estado activa/devuelta.
class AsignacionesScreen extends StatefulWidget {
  const AsignacionesScreen({super.key});

  @override
  State<AsignacionesScreen> createState() => _AsignacionesScreenState();
}

class _AsignacionesScreenState extends State<AsignacionesScreen> {
  bool _soloActivas = false;

  @override
  Widget build(BuildContext context) {
    final lista =
        asignacionesMock.where((a) => !_soloActivas || a.activa).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Row(
            children: [
              const Text(
                'Asignación de equipos',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              FilterChip(
                label:
                    const Text('Solo activas', style: TextStyle(fontSize: 12)),
                selected: _soloActivas,
                showCheckmark: false,
                backgroundColor: ctSuperficie,
                selectedColor: ctTurquesa,
                side: BorderSide(color: _soloActivas ? ctTurquesa : ctBorde),
                onSelected: (v) => setState(() => _soloActivas = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            itemCount: lista.length,
            itemBuilder: (context, i) {
              final a = lista[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color:
                              (a.activa ? ctTurquesa : const Color(0xFF94A3B8))
                                  .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          a.activa
                              ? Icons.swap_horiz_rounded
                              : Icons.archive_outlined,
                          size: 20,
                          color:
                              a.activa ? ctTurquesa : const Color(0xFF94A3B8),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.equipoCodigo,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              a.responsable,
                              style: const TextStyle(
                                  color: ctTextoSuave, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              a.activa
                                  ? 'Entrega ${a.fechaEntrega} · prevista ${a.fechaPrevista}'
                                  : 'Devuelto el ${a.fechaDevolucion}',
                              style: const TextStyle(
                                  color: ctTextoMudo, fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PillAsignacion(activa: a.activa),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

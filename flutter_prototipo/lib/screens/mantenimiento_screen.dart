import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Mantenimientos: el admin ve todo el historial; el técnico solo los suyos.
class MantenimientoScreen extends StatefulWidget {
  const MantenimientoScreen(
      {super.key, required this.esAdmin, required this.tecnicoNombre});

  final bool esAdmin;
  final String tecnicoNombre;

  @override
  State<MantenimientoScreen> createState() => _MantenimientoScreenState();
}

class _MantenimientoScreenState extends State<MantenimientoScreen> {
  @override
  Widget build(BuildContext context) {
    final registros = widget.esAdmin
        ? List<Mantenimiento>.from(mantenimientosMock)
        : mantenimientosMock
            .where((m) => m.tecnicoNombre == widget.tecnicoNombre)
            .toList();

    registros.sort((a, b) => b.fecha.compareTo(a.fecha));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Row(
            children: [
              Text(
                widget.esAdmin ? 'Mantenimiento técnico' : 'Mis mantenimientos',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                '${registros.length} intervenciones',
                style: const TextStyle(color: ctTextoMudo, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: registros.isEmpty
              ? const Center(
                  child: Text(
                    'Aún no registras intervenciones',
                    style: TextStyle(color: ctTextoMudo),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 84),
                  itemCount: registros.length,
                  itemBuilder: (context, i) {
                    final m = registros[i];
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
                                color: ctInfo.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(Icons.build_rounded,
                                  size: 20, color: ctInfo),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${m.equipoCodigo} · ${m.tipo.etiqueta}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    m.descripcion,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: ctTextoSuave, fontSize: 11.5),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${m.fecha} · ${m.tecnicoNombre}',
                                    style: const TextStyle(
                                        color: ctTextoMudo, fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            PillEstado(estado: m.resultado),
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

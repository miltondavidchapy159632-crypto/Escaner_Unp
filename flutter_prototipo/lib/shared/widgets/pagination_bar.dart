import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';

class BarraPaginacion extends StatelessWidget {
  const BarraPaginacion({
    super.key,
    required this.paginaActual,
    required this.total,
    required this.tamanoPagina,
    required this.tieneAnterior,
    required this.tieneSiguiente,
    required this.onCambiarPagina,
  });

  final int paginaActual;
  final int total;
  final int tamanoPagina;
  final bool tieneAnterior;
  final bool tieneSiguiente;
  final ValueChanged<int> onCambiarPagina;

  @override
  Widget build(BuildContext context) {
    final totalPaginas = total == 0
        ? 1
        : ((total + tamanoPagina - 1) ~/ tamanoPagina);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: tieneAnterior
                ? () => onCambiarPagina(paginaActual - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: const Text('Anterior'),
          ),
          const SizedBox(width: 12),
          Text(
            'Página $paginaActual de $totalPaginas · $total resultados',
            style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: tieneSiguiente
                ? () => onCambiarPagina(paginaActual + 1)
                : null,
            label: const Text('Siguiente'),
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Panel de control: saludo, banner de equipos en reparación y tarjetas KPI.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen(
      {super.key, required this.esAdmin, required this.nombre});

  final bool esAdmin;
  final String nombre;

  @override
  Widget build(BuildContext context) {
    final stats = estadisticas(esAdmin);

    final kpis = <Widget>[
      KpiCard(
          icono: Icons.devices_rounded,
          valor: stats['equipos']!,
          etiqueta: 'Equipos en total',
          color: ctTurquesa),
      KpiCard(
          icono: Icons.check_circle_outline,
          valor: stats['operativos']!,
          etiqueta: 'Equipos operativos',
          color: ctExito),
      KpiCard(
          icono: Icons.build_circle_outlined,
          valor: stats['reparacion']!,
          etiqueta: 'En reparación',
          color: ctAviso),
      KpiCard(
          icono: Icons.cancel_outlined,
          valor: stats['baja']!,
          etiqueta: 'Dados de baja',
          color: const Color(0xFF94A3B8)),
      if (esAdmin) ...[
        KpiCard(
            icono: Icons.laptop_mac_rounded,
            valor: stats['disponibles']!,
            etiqueta: 'Equipos disponibles',
            color: ctExito),
        KpiCard(
            icono: Icons.how_to_reg_rounded,
            valor: stats['asignadas']!,
            etiqueta: 'Asignaciones activas',
            color: ctInfo),
        KpiCard(
            icono: Icons.archive_outlined,
            valor: stats['devueltas']!,
            etiqueta: 'Devoluciones',
            color: const Color(0xFF94A3B8)),
      ],
      KpiCard(
          icono: Icons.fact_check_outlined,
          valor: stats['intervenciones']!,
          etiqueta: esAdmin ? 'Intervenciones' : 'Mis intervenciones',
          color: ctTurquesa),
      KpiCard(
          icono: Icons.search_rounded,
          valor: stats['revisiones']!,
          etiqueta: 'Revisiones',
          color: ctInfo),
      KpiCard(
          icono: Icons.construction_rounded,
          valor: stats['reparaciones']!,
          etiqueta: 'Reparaciones',
          color: ctAviso),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Hola, $nombre',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          esAdmin
              ? 'Tu inventario se ve saludable hoy.'
              : 'Tu trabajo de hoy, de un vistazo.',
          style: const TextStyle(color: ctTextoSuave, fontSize: 13),
        ),
        const SizedBox(height: 4),
        const Row(
          children: [
            Icon(Icons.circle, size: 8, color: ctTurquesa),
            SizedBox(width: 6),
            Text(
              'Sistema operativo · datos en tiempo real',
              style: TextStyle(color: ctTextoMudo, fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (stats['reparacion']! > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: ctTurquesa.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ctTurquesa.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: ctGradiente,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.build_rounded,
                      size: 18, color: Color(0xFF04241F)),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${stats['reparacion']} ${stats['reparacion'] == 1 ? 'equipo está' : 'equipos están'} en reparación',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      const Text(
                        'Revisa la sección Equipos para mantener el inventario al día.',
                        style: TextStyle(fontSize: 11.5, color: ctTextoSuave),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width >= 900 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio:
              MediaQuery.of(context).size.width >= 900 ? 2.1 : 1.9,
          children: kpis,
        ),
      ],
    );
  }
}

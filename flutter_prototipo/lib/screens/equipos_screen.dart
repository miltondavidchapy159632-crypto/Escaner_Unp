import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'equipo_detalle_screen.dart';

/// Inventario de equipos con búsqueda y filtro por estado.
class EquiposScreen extends StatefulWidget {
  const EquiposScreen({super.key});

  @override
  State<EquiposScreen> createState() => _EquiposScreenState();
}

class _EquiposScreenState extends State<EquiposScreen> {
  String _busqueda = '';
  EstadoEquipo? _filtro;

  @override
  Widget build(BuildContext context) {
    final equipos = equiposMock.where((e) {
      final coincideBusqueda =
          e.codigo.toLowerCase().contains(_busqueda.toLowerCase()) ||
              e.marca.toLowerCase().contains(_busqueda.toLowerCase()) ||
              e.modelo.toLowerCase().contains(_busqueda.toLowerCase());
      final coincideFiltro = _filtro == null || e.estado == _filtro;
      return coincideBusqueda && coincideFiltro;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _busqueda = v),
            decoration: InputDecoration(
              hintText: 'Buscar equipo…',
              prefixIcon: const Icon(Icons.search_rounded, color: ctTextoMudo),
              suffixIcon: _busqueda.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded,
                          size: 18, color: ctTextoMudo),
                      onPressed: () => setState(() => _busqueda = ''),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              _chipFiltro('Todos', null),
              for (final estado in EstadoEquipo.values)
                _chipFiltro(estado.etiqueta, estado),
            ],
          ),
        ),
        Expanded(
          child: equipos.isEmpty
              ? const Center(
                  child: Text(
                    'No se encontraron equipos',
                    style: TextStyle(color: ctTextoMudo),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: equipos.length,
                  itemBuilder: (context, i) => _tarjetaEquipo(equipos[i]),
                ),
        ),
      ],
    );
  }

  Widget _chipFiltro(String texto, EstadoEquipo? estado) {
    final activo = _filtro == estado;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(texto,
            style: TextStyle(
                fontSize: 12,
                color: activo ? const Color(0xFF04241F) : ctTextoSuave)),
        selected: activo,
        showCheckmark: false,
        backgroundColor: ctSuperficie,
        selectedColor: ctTurquesa,
        side: BorderSide(color: activo ? ctTurquesa : ctBorde),
        onSelected: (_) => setState(() => _filtro = estado),
      ),
    );
  }

  Widget _tarjetaEquipo(Equipo equipo) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => EquipoDetalleScreen(equipo: equipo)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: equipo.estado.colorPill.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(equipo.estado.icono,
                    color: equipo.estado.colorPill, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipo.codigo,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      equipo.descripcion,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: ctTextoSuave, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Serie: ${equipo.serie}',
                      style: const TextStyle(color: ctTextoMudo, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PillEstado(estado: equipo.estado),
                  const SizedBox(height: 6),
                  const Icon(Icons.chevron_right_rounded, color: ctTextoMudo),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

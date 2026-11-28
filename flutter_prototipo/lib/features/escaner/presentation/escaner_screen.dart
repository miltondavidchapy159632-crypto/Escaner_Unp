import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Escáner simulado: visor con esquinas y láser animado + consulta a la API.
class EscanerScreen extends ConsumerStatefulWidget {
  const EscanerScreen({super.key});

  @override
  ConsumerState<EscanerScreen> createState() => _EscanerScreenState();
}

class _EscanerScreenState extends ConsumerState<EscanerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _laser;
  final _codigoCtrl = TextEditingController();
  FichaEquipo? _encontrada;
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    _laser = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _laser.dispose();
    _codigoCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscar(String codigo) async {
    final normalizado = codigo.trim().toUpperCase();
    if (normalizado.isEmpty) {
      _snack('Escriba o escanee un código primero (ej. TI-LAP-001).');
      return;
    }
    if (_buscando) return;

    setState(() {
      _buscando = true;
      _encontrada = null;
    });
    try {
      final ficha = await ref.read(fichaEquipoProvider(normalizado).future);
      if (!mounted) return;
      setState(() => _encontrada = ficha);
    } catch (error) {
      if (!mounted) return;
      _snack(mensajeDeError(error));
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  void _snack(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          children: [
            const Text(
              'Escanear equipo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Apunte al código de barras de la etiqueta TI',
              style: TextStyle(color: ctTextoMudo, fontSize: 12),
            ),
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    Container(
                      color: Colors.black,
                      alignment: Alignment.center,
                      child: _buscando
                          ? const CircularProgressIndicator(color: ctTurquesa)
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.videocam_off_rounded,
                                  color: Colors.white38,
                                  size: 40,
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Cámara apagada (demo)',
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    ..._esquina(Alignment.topLeft),
                    ..._esquina(Alignment.topRight),
                    ..._esquina(Alignment.bottomLeft),
                    ..._esquina(Alignment.bottomRight),
                    AnimatedBuilder(
                      animation: _laser,
                      builder: (context, child) {
                        return Align(
                          alignment: Alignment(0, _laser.value * 2 - 1),
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 40),
                            decoration: BoxDecoration(
                              color: ctTurquesa,
                              borderRadius: BorderRadius.circular(2),
                              boxShadow: const [
                                BoxShadow(color: ctTurquesa, blurRadius: 12),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codigoCtrl,
                    textCapitalization: TextCapitalization.characters,
                    onSubmitted: _buscar,
                    decoration: const InputDecoration(
                      hintText: '…o ingrese el código manualmente',
                      prefixIcon: Icon(
                        Icons.keyboard_rounded,
                        color: ctTextoMudo,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BotonGradiente(
                  texto: 'Buscar',
                  icono: Icons.search_rounded,
                  onPressed: _buscando ? null : () => _buscar(_codigoCtrl.text),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _buscando ? null : () => _buscar('TI-LAP-001'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ctTurquesa,
                side: const BorderSide(color: ctTurquesa),
              ),
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('Simular lectura'),
            ),
            const SizedBox(height: 14),
            if (_encontrada != null) _ficha(_encontrada!),
          ],
        ),
      ),
    );
  }

  List<Widget> _esquina(Alignment alineacion) {
    const color = ctTurquesa;
    return [
      Align(
        alignment: alineacion,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            border: Border(
              top: alineacion.y < 0
                  ? const BorderSide(color: color, width: 4)
                  : BorderSide.none,
              bottom: alineacion.y > 0
                  ? const BorderSide(color: color, width: 4)
                  : BorderSide.none,
              left: alineacion.x < 0
                  ? const BorderSide(color: color, width: 4)
                  : BorderSide.none,
              right: alineacion.x > 0
                  ? const BorderSide(color: color, width: 4)
                  : BorderSide.none,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _ficha(FichaEquipo ficha) {
    final equipo = ficha.equipo;
    final asignacion = ficha.asignacionActiva;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    equipo.codigo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                PillEstado(estado: equipo.estado),
              ],
            ),
            const SizedBox(height: 10),
            _linea('Tipo', equipo.tipo),
            _linea('Marca / Modelo', '${equipo.marca} ${equipo.modelo}'),
            _linea('Serie', equipo.serie),
            _linea('Adquisición', equipo.fechaAdquisicion),
            _linea('Ubicación', equipo.ubicacion),
            if (equipo.facultadNombre.isNotEmpty)
              _linea('Facultad', equipo.facultadNombre),
            _linea(
              'Responsable',
              asignacion?.responsable ?? 'Sin asignación activa',
            ),
            if (asignacion?.responsableUsername.isNotEmpty ?? false)
              _linea('Usuario', '@${asignacion!.responsableUsername}'),
            if (asignacion != null && asignacion.responsableId == null)
              _linea('Cuenta', 'Histórica (sin usuario asociado)'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: BotonGradiente(
                    texto: 'Imprimir etiqueta',
                    icono: Icons.print_rounded,
                    onPressed: () =>
                        _snack('Etiqueta Code128 (demo): ${equipo.codigo}'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _linea(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              etiqueta,
              style: const TextStyle(color: ctTextoMudo, fontSize: 12),
            ),
          ),
          Expanded(child: Text(valor, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class EquipoFormScreen extends ConsumerStatefulWidget {
  const EquipoFormScreen({super.key, this.equipo});

  final Equipo? equipo;

  @override
  ConsumerState<EquipoFormScreen> createState() => _EquipoFormScreenState();
}

class _EquipoFormScreenState extends ConsumerState<EquipoFormScreen> {
  late final TextEditingController _codigoCtrl;
  late final TextEditingController _marcaCtrl;
  late final TextEditingController _modeloCtrl;
  late final TextEditingController _serieCtrl;
  late final TextEditingController _ubicacionCtrl;
  late final TextEditingController _observacionesCtrl;
  late TipoEquipo _tipo;
  late EstadoEquipo _estado;
  late int? _facultadId;
  late DateTime _fecha;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final equipo = widget.equipo;
    _codigoCtrl = TextEditingController(text: equipo?.codigo ?? '');
    _marcaCtrl = TextEditingController(text: equipo?.marca ?? '');
    _modeloCtrl = TextEditingController(text: equipo?.modelo ?? '');
    _serieCtrl = TextEditingController(text: equipo?.serie ?? '');
    _ubicacionCtrl = TextEditingController(text: equipo?.ubicacion ?? '');
    _observacionesCtrl = TextEditingController(
      text: equipo?.observaciones ?? '',
    );
    _tipo = equipo?.tipoEquipo ?? TipoEquipo.laptop;
    _estado = equipo?.estado ?? EstadoEquipo.operativo;
    _facultadId = equipo?.facultadId;
    final fecha = equipo?.fechaAdquisicion ?? '';
    _fecha = DateTime.tryParse(fechaApi(fecha)) ?? DateTime.now();
  }

  @override
  void dispose() {
    for (final controller in [
      _codigoCtrl,
      _marcaCtrl,
      _modeloCtrl,
      _serieCtrl,
      _ubicacionCtrl,
      _observacionesCtrl,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final seleccionada = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2000),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
    );
    if (seleccionada != null && mounted) setState(() => _fecha = seleccionada);
  }

  Future<void> _guardar() async {
    final codigo = _codigoCtrl.text.trim();
    final facultadId = _facultadId;
    if (codigo.isEmpty ||
        _marcaCtrl.text.trim().isEmpty ||
        _modeloCtrl.text.trim().isEmpty ||
        facultadId == null) {
      setState(() => _error = 'Complete código, marca, modelo y facultad.');
      return;
    }
    final equipo = widget.equipo;
    if (equipo?.asignacionActiva == true &&
        (_estado == EstadoEquipo.dadoDeBaja ||
            _facultadId != equipo!.facultadId)) {
      setState(
        () => _error =
            'Devuelva el equipo antes de cambiar su facultad o darlo de baja.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final repository = ref.read(equiposRepositoryProvider);
      if (equipo == null) {
        await repository.crear(
          codigo: codigo,
          tipo: _tipo,
          marca: _marcaCtrl.text,
          modelo: _modeloCtrl.text,
          serie: _serieCtrl.text,
          fechaAdquisicion: fechaApi(_fecha.toIso8601String()),
          facultadId: facultadId,
          estado: _estado,
          ubicacion: _ubicacionCtrl.text,
          observaciones: _observacionesCtrl.text,
        );
      } else {
        await repository.actualizar(
          equipo.codigo,
          tipo: _tipo,
          marca: _marcaCtrl.text,
          modelo: _modeloCtrl.text,
          serie: _serieCtrl.text,
          fechaAdquisicion: fechaApi(_fecha.toIso8601String()),
          facultadId: facultadId,
          estado: _estado,
          ubicacion: _ubicacionCtrl.text,
          observaciones: _observacionesCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const consulta = FacultadesConsulta(tamanoPagina: 100);
    final facultadesAsync = ref.watch(facultadesProvider(consulta));
    final facultades =
        facultadesAsync.valueOrNull?.results ?? const <FacultadResumen>[];
    final actual = widget.equipo;
    return Scaffold(
      appBar: AppBar(
        title: Text(actual == null ? 'Nuevo equipo' : 'Editar equipo'),
      ),
      body: facultadesAsync.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: () => ref.invalidate(facultadesProvider(consulta)),
        ),
        data: (_) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _codigoCtrl,
                  enabled: !_guardando && actual == null,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Código de identificación *',
                  ),
                ),
                if (actual != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'El código no se puede modificar.',
                      style: TextStyle(color: ctTextoMudo, fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<TipoEquipo>(
                  initialValue: _tipo,
                  decoration: const InputDecoration(labelText: 'Tipo *'),
                  items: [
                    for (final tipo in TipoEquipo.values)
                      DropdownMenuItem(value: tipo, child: Text(tipo.etiqueta)),
                  ],
                  onChanged: _guardando
                      ? null
                      : (valor) {
                          if (valor != null) setState(() => _tipo = valor);
                        },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _marcaCtrl,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Marca *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _modeloCtrl,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Modelo *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _serieCtrl,
                  enabled: !_guardando,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Número de serie',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('facultad-$_facultadId'),
                  initialValue:
                      facultades.any((facultad) => facultad.id == _facultadId)
                      ? _facultadId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Facultad *'),
                  items: [
                    for (final facultad in facultades)
                      DropdownMenuItem(
                        value: facultad.id,
                        child: Text(
                          '${facultad.nombre}${facultad.activo ? '' : ' (inactiva)'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _guardando
                      ? null
                      : (valor) => setState(() => _facultadId = valor),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<EstadoEquipo>(
                  initialValue: _estado,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: [
                    for (final estado in EstadoEquipo.values)
                      DropdownMenuItem(
                        value: estado,
                        child: Text(estado.etiqueta),
                      ),
                  ],
                  onChanged: _guardando
                      ? null
                      : (valor) {
                          if (valor != null) setState(() => _estado = valor);
                        },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha de adquisición *'),
                  subtitle: Text(fechaApi(_fecha.toIso8601String())),
                  trailing: const Icon(Icons.calendar_month_rounded),
                  onTap: _guardando ? null : _elegirFecha,
                ),
                TextField(
                  controller: _ubicacionCtrl,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Ubicación'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _observacionesCtrl,
                  enabled: !_guardando,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Observaciones',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: ctPeligro, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _guardando ? null : _guardar,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(_guardando ? 'Guardando…' : 'Guardar equipo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

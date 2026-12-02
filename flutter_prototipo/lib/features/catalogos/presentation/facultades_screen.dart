import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class FacultadesScreen extends ConsumerStatefulWidget {
  const FacultadesScreen({super.key});

  @override
  ConsumerState<FacultadesScreen> createState() => _FacultadesScreenState();
}

class _FacultadesScreenState extends ConsumerState<FacultadesScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  final _busquedaCtrl = TextEditingController();
  int _pagina = 1;
  String _busqueda = '';
  bool? _activo;
  bool _formularioAbierto = false;

  FacultadesConsulta get _consulta =>
      FacultadesConsulta(busqueda: _busqueda, pagina: _pagina, activo: _activo);

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref.invalidate(facultadesProvider(_consulta));
    ref.invalidate(facultadesActivasProvider);
    await ref.read(facultadesProvider(_consulta).future);
  }

  Future<void> _editar([FacultadResumen? facultad]) async {
    setState(() => _formularioAbierto = true);
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _FormularioFacultad(facultad: facultad),
    );
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (guardado != true) return;
    await _refrescar();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(facultadesProvider(_consulta));
    final pagina = async.valueOrNull;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Facultades',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              SizedBox(
                width: 250,
                child: TextField(
                  controller: _busquedaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Buscar facultad',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                  onChanged: (valor) => setState(() {
                    _busqueda = valor.trim();
                    _pagina = 1;
                  }),
                ),
              ),
              FilterChip(
                label: const Text('Solo activas'),
                selected: _activo == true,
                showCheckmark: false,
                selectedColor: ctTurquesa,
                side: BorderSide(color: _activo == true ? ctTurquesa : ctBorde),
                onSelected: (valor) => setState(() {
                  _activo = valor ? true : null;
                  _pagina = 1;
                }),
              ),
              OutlinedButton.icon(
                onPressed: () => _editar(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nueva facultad'),
              ),
            ],
          ),
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            enabled: !_formularioAbierto,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : async.when(
                    loading: () => const CargandoVista(),
                    error: (error, _) => ErrorVista(
                      mensaje: mensajeDeError(error),
                      onReintentar: _refrescar,
                    ),
                    data: (_) => const SizedBox(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _listado(Pagina<FacultadResumen> pagina) {
    final facultades = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: facultades.length + 1,
        itemBuilder: (context, index) {
          if (facultades.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 70),
              child: VacioVista(
                mensaje: 'No hay facultades para mostrar.',
                icono: Icons.account_balance_outlined,
              ),
            );
          }
          if (index == facultades.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: (pagina) {
                setState(() => _pagina = pagina);
                _autoRefreshKey.currentState?.refreshNow();
              },
            );
          }
          final facultad = facultades[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: ctTurquesa.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.account_balance_outlined,
                  color: ctTurquesa,
                ),
              ),
              title: Text(
                facultad.nombre,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                facultad.codigo.isEmpty
                    ? 'Sin código visible'
                    : 'Código ${facultad.codigo}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Pill(
                    texto: facultad.activo ? 'Activa' : 'Inactiva',
                    color: facultad.activo ? ctExito : ctTextoMudo,
                  ),
                  IconButton(
                    tooltip: 'Editar facultad',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _editar(facultad),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FormularioFacultad extends ConsumerStatefulWidget {
  const _FormularioFacultad({this.facultad});

  final FacultadResumen? facultad;

  @override
  ConsumerState<_FormularioFacultad> createState() =>
      _FormularioFacultadState();
}

class _FormularioFacultadState extends ConsumerState<_FormularioFacultad> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late bool _activo;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.facultad?.nombre ?? '');
    _activo = widget.facultad?.activo ?? true;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final repository = ref.read(catalogosRepositoryProvider);
      final facultad = widget.facultad;
      if (facultad == null) {
        await repository.crearFacultad(
          nombre: _nombreCtrl.text,
          activo: _activo,
        );
      } else {
        await repository.actualizarFacultad(
          id: facultad.id,
          nombre: _nombreCtrl.text,
          activo: _activo,
        );
        ref.invalidate(facultadProvider(facultad.id));
      }
      ref.invalidate(facultadesProvider);
      ref.invalidate(facultadesActivasProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
      if (error is ApiException &&
          error.statusCode == 409 &&
          widget.facultad != null) {
        await _refrescar();
      }
    }
  }

  Future<void> _refrescar() async {
    final facultad = widget.facultad;
    if (facultad == null) return;
    ref.invalidate(facultadProvider(facultad.id));
    try {
      final actualizada = await ref.read(facultadProvider(facultad.id).future);
      _nombreCtrl.text = actualizada.nombre;
      _activo = actualizada.activo;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.facultad == null ? 'Nueva facultad' : 'Editar facultad',
      ),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nombreCtrl,
                enabled: !_guardando,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (valor) => valor == null || valor.trim().isEmpty
                    ? 'Ingrese el nombre.'
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Facultad activa'),
                subtitle: const Text(
                  'Una facultad inactiva no aparecerá en nuevos registros.',
                ),
                value: _activo,
                onChanged: _guardando
                    ? null
                    : (valor) => setState(() => _activo = valor),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: ctPeligro, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

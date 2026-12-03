import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/server_config.dart';
import 'package:ticontrol_flutter/core/config/server_discovery.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';

/// Permite cambiar la URL de la API sin recompilar el APK.
class ServerConfigDialog extends ConsumerStatefulWidget {
  const ServerConfigDialog({super.key});

  @override
  ConsumerState<ServerConfigDialog> createState() => _ServerConfigDialogState();
}

class _ServerConfigDialogState extends ConsumerState<ServerConfigDialog> {
  late final TextEditingController _urlCtrl;
  bool _guardando = false;
  bool _buscando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(
      text: ref.read(serverConfigProvider).baseUrl,
    );
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  int _puertoActual() {
    final escrito = Uri.tryParse(_urlCtrl.text.trim());
    if (escrito != null && escrito.hasPort) return escrito.port;
    final actual = Uri.tryParse(ref.read(serverConfigProvider).baseUrl);
    if (actual != null && actual.hasPort) return actual.port;
    return 8010;
  }

  Future<void> _buscar() async {
    if (_guardando || _buscando) return;
    setState(() {
      _buscando = true;
      _error = null;
    });

    try {
      final puerto = _puertoActual();
      final puertos = <int>[if (puerto != 8010) 8010, puerto];
      String? encontrada;
      for (final candidato in puertos) {
        encontrada = await ServerDiscovery(port: candidato).discover();
        if (encontrada != null) break;
      }
      if (!mounted) return;
      if (encontrada == null) {
        setState(
          () => _error =
              'No se encontró el servidor. Verifica que la PC y el teléfono '
              'estén en la misma Wi-Fi, o escribe la dirección manualmente.',
        );
        return;
      }
      final servidor = encontrada;
      setState(() {
        _urlCtrl.text = servidor;
        _urlCtrl.selection = TextSelection.collapsed(offset: servidor.length);
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo buscar el servidor en la red local.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _buscando = false);
      }
    }
  }

  Future<void> _guardar() async {
    if (_guardando || _buscando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      final normalizada = normalizeApiBaseUrl(_urlCtrl.text);
      final anterior = ref.read(serverConfigProvider).baseUrl;
      if (normalizada != anterior) {
        // Los tokens del servidor anterior no deben viajar al nuevo servidor.
        await ref.read(tokenStorageProvider).clear();
        await ref.read(serverConfigProvider.notifier).save(normalizada);
        ref.invalidate(authControllerProvider);
      }
      if (mounted) Navigator.of(context).pop(normalizada);
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar la dirección. Intente nuevamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  Future<void> _restablecer() async {
    if (_guardando || _buscando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      await ref.read(tokenStorageProvider).clear();
      await ref.read(serverConfigProvider.notifier).reset();
      ref.invalidate(authControllerProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo restablecer la dirección. Intente nuevamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(serverConfigProvider);
    final tienePersonalizada = config.hasCustomUrl;

    return AlertDialog(
      title: const Text('Servidor de la API'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Si cambió la red o la IP de la computadora, actualiza esta '
                'dirección. No es necesario recompilar el APK.',
                style: TextStyle(fontSize: 12.5, color: ctTextoSuave),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _urlCtrl,
                enabled: !_guardando,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _guardar(),
                decoration: const InputDecoration(
                  labelText: 'URL del servidor',
                  hintText: 'http://192.168.100.10:8010/api/',
                  prefixIcon: Icon(Icons.dns_outlined),
                ),
              ),
              const SizedBox(height: 8),
              if (!kIsWeb)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _guardando || _buscando ? null : _buscar,
                    icon: _buscando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: ctTurquesa,
                            ),
                          )
                        : const Icon(Icons.wifi_find_rounded, size: 18),
                    label: Text(
                      _buscando
                          ? 'Buscando en la red…'
                          : 'Buscar automáticamente',
                    ),
                  ),
                ),
              Text(
                'Dirección actual: ${visibleServer(config.baseUrl)}',
                style: const TextStyle(fontSize: 11, color: ctTextoMudo),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ctPeligro.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ctPeligro.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: ctPeligro, fontSize: 12.5),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (tienePersonalizada)
          TextButton(
            onPressed: _guardando || _buscando ? null : _restablecer,
            child: const Text('Usar la compilada'),
          ),
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando || _buscando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

/// Abre el diálogo y devuelve la URL normalizada si se guardó.
Future<String?> showServerConfigDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const ServerConfigDialog(),
  );
}

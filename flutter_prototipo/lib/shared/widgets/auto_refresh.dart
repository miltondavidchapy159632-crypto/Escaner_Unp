import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/env.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';

class AutoRefresh extends StatefulWidget {
  const AutoRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
    this.enabled = true,
    this.interval,
  });

  final Widget child;
  final Future<void> Function() onRefresh;
  final bool enabled;
  final Duration? interval;

  @override
  AutoRefreshState createState() => AutoRefreshState();
}

class AutoRefreshState extends State<AutoRefresh> with WidgetsBindingObserver {
  Timer? _timer;
  Future<void>? _enCurso;
  bool _enPrimerPlano = true;
  bool _ultimoError = false;
  DateTime? _ultimaActualizacion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _programar();
  }

  @override
  void didUpdateWidget(covariant AutoRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || !_enPrimerPlano) {
      _cancelar();
    } else {
      _programar();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enPrimerPlano = true;
      refreshNow();
      _programar();
    } else {
      _enPrimerPlano = false;
      _cancelar();
    }
  }

  Future<void> refreshNow() {
    if (!widget.enabled || !_enPrimerPlano) return Future<void>.value();
    return _enCurso ??= _ejecutar();
  }

  Future<void> _ejecutar() async {
    try {
      await widget.onRefresh();
      if (mounted) {
        setState(() {
          _ultimoError = false;
          _ultimaActualizacion = DateTime.now();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _ultimoError = true);
      }
    } finally {
      _enCurso = null;
      if (mounted && widget.enabled && _enPrimerPlano) _programar();
    }
  }

  void _programar() {
    _cancelar();
    if (!widget.enabled || !_enPrimerPlano) return;
    _timer = Timer(widget.interval ?? Env.autoRefreshInterval, refreshNow);
  }

  void _cancelar() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _cancelar();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_ultimaActualizacion != null || _ultimoError)
          Positioned(
            right: 10,
            bottom: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: ctTarjeta.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (_ultimoError ? ctPeligro : ctBorde).withValues(
                      alpha: 0.7,
                    ),
                  ),
                ),
                child: Text(
                  _ultimoError
                      ? 'Error al actualizar'
                      : 'Actualizado ${_hora(_ultimaActualizacion!)}',
                  style: TextStyle(
                    color: _ultimoError ? ctPeligro : ctTextoMudo,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static String _hora(DateTime fecha) {
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$hora:$minuto';
  }
}

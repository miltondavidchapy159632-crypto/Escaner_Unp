import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Escáner Code128 con cámara real y entrada manual como alternativa.

String normalizarCodigoEscaner(String valor) => valor.trim().toUpperCase();

bool debeProcesarLectura(
  Map<String, DateTime> ultimas,
  String codigo,
  DateTime ahora, {
  Duration ventana = const Duration(seconds: 2),
}) {
  final anterior = ultimas[codigo];
  if (anterior != null && ahora.difference(anterior) < ventana) return false;
  ultimas[codigo] = ahora;
  return true;
}

class EscanerScreen extends ConsumerStatefulWidget {
  const EscanerScreen({super.key});

  @override
  ConsumerState<EscanerScreen> createState() => _EscanerScreenState();
}

class _EscanerScreenState extends ConsumerState<EscanerScreen>
    with WidgetsBindingObserver {
  static const _ventanaDuplicados = Duration(seconds: 2);

  final _codigoCtrl = TextEditingController();
  final _codigoFocus = FocusNode();
  final Map<String, DateTime> _ultimasLecturas = {};
  FichaEquipo? _encontrada;
  bool _buscando = false;
  int _busquedaId = 0;

  late final bool _camaraCompatible;
  MobileScannerController? _controller;
  bool _iniciandoCamara = false;
  bool _camaraActiva = false;
  bool _camaraEnPausa = false;
  bool _camaraDescartada = false;
  String? _errorCamara;
  bool _disposed = false;
  Future<void> _operacionCamara = Future<void>.value();

  bool get _entradaManualPredeterminada =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;

  @override
  void initState() {
    super.initState();
    _camaraCompatible = _plataformaConCamara();
    if (_camaraCompatible) {
      _controller = MobileScannerController(
        autoStart: false,
        facing: CameraFacing.back,
        formats: const [BarcodeFormat.code128],
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 250,
      );
    }
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _camaraCompatible) unawaited(_iniciarCamara());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_camaraCompatible || _controller == null || _disposed) return;

    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _camaraEnPausa = true;
        unawaited(_pausarCamara());
        return;
      case AppLifecycleState.detached:
        _camaraEnPausa = true;
        unawaited(_detenerCamara());
        return;
      case AppLifecycleState.resumed:
        final debeIniciar =
            _camaraEnPausa || !(_controller?.value.isRunning ?? false);
        _camaraEnPausa = false;
        if (debeIniciar) unawaited(_iniciarCamara());
        return;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    _codigoCtrl.dispose();
    _codigoFocus.dispose();
    super.dispose();
  }

  Future<void> _iniciarCamara({bool reintentar = false}) {
    return _encolarCamara(() => _iniciarCamaraInterno(reintentar: reintentar));
  }

  Future<void> _encolarCamara(Future<void> Function() operacion) {
    final siguiente = _operacionCamara.then((_) => operacion());
    _operacionCamara = siguiente.catchError((Object _) {});
    return siguiente;
  }

  Future<void> _iniciarCamaraInterno({required bool reintentar}) async {
    final controller = _controller;
    if (!_camaraCompatible || controller == null || _disposed || !mounted) {
      return;
    }

    if (reintentar) {
      _camaraDescartada = false;
      _errorCamara = null;
    }
    if (_camaraDescartada ||
        _iniciandoCamara ||
        controller.value.isRunning ||
        controller.value.isStarting) {
      return;
    }

    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      if (mounted) setState(() => _camaraEnPausa = true);
      return;
    }

    setState(() {
      _iniciandoCamara = true;
      _errorCamara = null;
    });
    try {
      // start() consulta y solicita el permiso de cámara en runtime.
      await controller.start();
      if (!mounted || _disposed) return;

      final error = controller.value.error;
      if (error != null) {
        _camaraDescartada = true;
        _camaraActiva = false;
        _errorCamara = _mensajeErrorCamara(error);
      } else {
        _camaraActiva = controller.value.isRunning;
      }
    } catch (error) {
      if (!mounted || _disposed) return;
      _camaraDescartada = true;
      _camaraActiva = false;
      _errorCamara = _mensajeErrorCamara(error);
    } finally {
      if (mounted && !_disposed) {
        setState(() => _iniciandoCamara = false);
      }
    }
  }

  Future<void> _pausarCamara() => _encolarCamara(_pausarCamaraInterno);

  Future<void> _pausarCamaraInterno() async {
    final controller = _controller;
    if (controller == null || _disposed || !controller.value.isRunning) return;

    try {
      await controller.pause();
    } catch (error) {
      if (mounted && !_disposed) {
        _snack('No se pudo pausar la cámara. Use la entrada manual.');
      }
    }
    if (mounted && !_disposed) setState(() => _camaraActiva = false);
  }

  Future<void> _detenerCamara() => _encolarCamara(_detenerCamaraInterno);

  Future<void> _detenerCamaraInterno() async {
    final controller = _controller;
    if (controller == null || _disposed) return;

    try {
      await controller.stop();
    } catch (_) {
      // Al desvincular la app el controller.dispose() libera los recursos.
    }
    if (mounted && !_disposed) setState(() => _camaraActiva = false);
  }

  void _onDetect(BarcodeCapture captura) {
    for (final barcode in captura.barcodes) {
      if (barcode.format != BarcodeFormat.code128) continue;
      final codigo = normalizarCodigoEscaner(barcode.rawValue ?? '');
      if (codigo.isEmpty) continue;

      final ahora = DateTime.now();
      _ultimasLecturas.removeWhere(
        (_, fecha) => ahora.difference(fecha) >= _ventanaDuplicados,
      );
      if (!debeProcesarLectura(
        _ultimasLecturas,
        codigo,
        ahora,
        ventana: _ventanaDuplicados,
      )) {
        return;
      }
      _codigoCtrl.value = TextEditingValue(
        text: codigo,
        selection: TextSelection.collapsed(offset: codigo.length),
      );
      unawaited(_buscar(codigo));
      return;
    }
  }

  void _onDetectError(Object error, StackTrace stackTrace) {
    if (!mounted) return;
    _snack('No se pudo leer la etiqueta Code128. Use la entrada manual.');
  }

  Future<void> _buscar(String codigo) async {
    final normalizado = normalizarCodigoEscaner(codigo);
    if (normalizado.isEmpty) {
      _snack('Escriba o escanee un código primero (ej. TI-LAP-001).');
      return;
    }

    final solicitudId = ++_busquedaId;
    setState(() {
      _buscando = true;
      _encontrada = null;
    });
    try {
      final ficha = await ref.read(fichaEquipoProvider(normalizado).future);
      if (!mounted || solicitudId != _busquedaId) return;
      setState(() => _encontrada = ficha);
    } catch (error) {
      if (!mounted || solicitudId != _busquedaId) return;
      _snack(mensajeDeError(error));
    } finally {
      if (mounted && solicitudId == _busquedaId) {
        setState(() => _buscando = false);
      }
    }
  }

  void _snack(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  void _enfocarManual() {
    if (mounted) _codigoFocus.requestFocus();
  }

  Future<void> _mostrarImpresionNoDisponible(String codigo) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Impresión no disponible'),
        content: Text(
          'La impresión de etiquetas no está implementada en esta versión. '
          'No se envió ningún trabajo a una impresora.\n\n'
          'Código Code128: $codigo',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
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
            Text(
              _instruccionCamara(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: ctTextoMudo, fontSize: 12),
            ),
            const SizedBox(height: 12),
            AspectRatio(aspectRatio: 4 / 3, child: _visorCamara()),
            const SizedBox(height: 12),
            _campoManual(),
            const SizedBox(height: 14),
            if (_encontrada != null) _ficha(_encontrada!),
          ],
        ),
      ),
    );
  }

  Widget _visorCamara() {
    if (!_camaraCompatible) {
      return _visorMensaje(
        _mensajeCamaraNoDisponible(),
        puedeReintentar: false,
      );
    }

    final controller = _controller!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_errorCamara != null)
            _visorMensaje(_errorCamara!, puedeReintentar: true)
          else
            MobileScanner(
              controller: controller,
              useAppLifecycleState: false,
              fit: BoxFit.cover,
              onDetect: _onDetect,
              onDetectError: _onDetectError,
              placeholderBuilder: (context) => _visorCargando(),
              errorBuilder: (context, error) => _visorMensaje(
                _mensajeErrorCamara(error),
                puedeReintentar: true,
              ),
            ),
          if (_camaraActiva && _errorCamara == null) ...[
            ..._esquina(Alignment.topLeft),
            ..._esquina(Alignment.topRight),
            ..._esquina(Alignment.bottomLeft),
            ..._esquina(Alignment.bottomRight),
          ],
          if (_camaraEnPausa && _errorCamara == null)
            const ColoredBox(
              color: Colors.black54,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.pause_circle_outline, color: Colors.white70),
                    SizedBox(height: 6),
                    Text(
                      'Cámara en pausa',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _visorCargando() {
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: ctTurquesa),
            SizedBox(height: 10),
            Text(
              'Iniciando cámara…',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _visorMensaje(String mensaje, {required bool puedeReintentar}) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                color: Colors.white54,
                size: 34,
              ),
              const SizedBox(height: 8),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: _enfocarManual,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ctTurquesa,
                      side: const BorderSide(color: ctTurquesa),
                    ),
                    icon: const Icon(Icons.keyboard_rounded, size: 18),
                    label: const Text('Entrada manual'),
                  ),
                  if (puedeReintentar)
                    OutlinedButton.icon(
                      onPressed: _iniciandoCamara
                          ? null
                          : () => unawaited(_iniciarCamara(reintentar: true)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ctTurquesa,
                        side: const BorderSide(color: ctTurquesa),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Reintentar cámara'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _campoManual() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _codigoCtrl,
            focusNode: _codigoFocus,
            autofocus: _entradaManualPredeterminada,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: _buscar,
            decoration: InputDecoration(
              hintText: 'Código Code128 (ej. TI-LAP-001)',
              helperText: _entradaManualPredeterminada
                  ? 'Lector USB: deje el cursor aquí; enviará el código y Enter.'
                  : 'Si la cámara falla, escriba el código y pulse Buscar.',
              prefixIcon: const Icon(
                Icons.keyboard_rounded,
                color: ctTextoMudo,
              ),
              suffixIcon: _buscando
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ctTurquesa,
                        ),
                      ),
                    )
                  : null,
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
    );
  }

  String _instruccionCamara() {
    if (kIsWeb && !_camaraCompatible) {
      return 'Entrada manual: la cámara web solo se habilita bajo HTTPS o localhost.';
    }
    if (!_camaraCompatible) {
      return 'Entrada manual compatible con lector USB en esta plataforma.';
    }
    return 'Apunte la etiqueta Code128 a la cámara.';
  }

  String _mensajeCamaraNoDisponible() {
    if (kIsWeb) {
      return 'La cámara web está desactivada porque el origen no es HTTPS ni '
          'localhost. Use un lector USB en el campo manual o escriba el código.';
    }
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return 'La cámara no está soportada en Windows. Use un lector USB en el '
          'campo manual o escriba el código.';
    }
    return 'La cámara no está disponible en esta plataforma. Use la entrada '
        'manual para consultar el equipo.';
  }

  String _mensajeErrorCamara(Object error) {
    if (error is MobileScannerException) {
      switch (error.errorCode) {
        case MobileScannerErrorCode.permissionDenied:
          return kIsWeb
              ? 'El navegador denegó el permiso de cámara. Habilítalo para '
                    'este sitio o usa la entrada manual.'
              : 'Permiso de cámara denegado. Habilítalo en Ajustes o usa la '
                    'entrada manual.';
        case MobileScannerErrorCode.unsupported:
          return 'No se detectó una cámara compatible. Use la entrada manual.';
        default:
          break;
      }
    }
    return 'No se pudo iniciar la cámara. Verifique el permiso o use la '
        'entrada manual.';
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
                        _mostrarImpresionNoDisponible(equipo.codigo),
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

bool _plataformaConCamara() {
  if (kIsWeb) {
    final uri = Uri.base;
    if (uri.scheme == 'https') return true;
    if (uri.scheme != 'http') return false;

    final host = uri.host.toLowerCase();
    return host == 'localhost' || host == '127.0.0.1' || host == '::1';
  }

  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

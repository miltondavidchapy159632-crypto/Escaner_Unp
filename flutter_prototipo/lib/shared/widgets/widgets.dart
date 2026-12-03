import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

export 'auto_refresh.dart';
export 'pagination_bar.dart';

/// Pill translúcido estilo "estado" (igual que la web).
class Pill extends StatelessWidget {
  const Pill({super.key, required this.texto, required this.color, this.fondo});

  final String texto;
  final Color color;
  final Color? fondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fondo ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Pill de estado de un equipo.
class PillEstado extends StatelessWidget {
  const PillEstado({super.key, required this.estado});

  final EstadoEquipo estado;

  @override
  Widget build(BuildContext context) {
    return Pill(texto: estado.etiqueta, color: estado.colorPill);
  }
}

/// Pill para asignaciones (activa / devuelta).
class PillAsignacion extends StatelessWidget {
  const PillAsignacion({super.key, required this.activa});

  final bool activa;

  @override
  Widget build(BuildContext context) {
    return Pill(
      texto: activa ? 'Activa' : 'Devuelta',
      color: activa ? ctTurquesa : const Color(0xFF94A3B8),
    );
  }
}

/// Botón con gradiente turquesa → esmeralda.
class BotonGradiente extends StatelessWidget {
  const BotonGradiente({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.expandido = false,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    final deshabilitado = onPressed == null;
    return Opacity(
      opacity: deshabilitado ? 0.5 : 1,
      child: Container(
        width: expandido ? double.infinity : null,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ctTurquesa, ctEsmeralda],
          ),
          borderRadius: BorderRadius.circular(9),
          boxShadow: [
            BoxShadow(
              color: ctEsmeralda.withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(9),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Row(
                mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icono != null) ...[
                    Icon(icono, size: 18, color: const Color(0xFF04241F)),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      texto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF04241F),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta KPI del panel (estilo web).
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.icono,
    required this.valor,
    required this.etiqueta,
    required this.color,
  });

  final IconData icono;
  final int valor;
  final String etiqueta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ctTarjeta,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ctBorde),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icono, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$valor',
                  style: const TextStyle(
                    color: ctTexto,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: ctTextoSuave, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar circular con iniciales sobre gradiente.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.iniciales, this.radio = 16});

  final String iniciales;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radio * 2,
      height: radio * 2,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ctTurquesa, ctEsmeralda],
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        iniciales,
        style: TextStyle(
          color: const Color(0xFF04241F),
          fontWeight: FontWeight.w800,
          fontSize: radio * 0.7,
        ),
      ),
    );
  }
}

/// Indicador de carga usado por las vistas que consultan la API.
class CargandoVista extends StatelessWidget {
  const CargandoVista({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(color: ctTurquesa),
      ),
    );
  }
}

/// Error recuperable de una consulta a la API.
class ErrorVista extends StatelessWidget {
  const ErrorVista({super.key, required this.mensaje, this.onReintentar});

  final String mensaje;
  final VoidCallback? onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: ctPeligro, size: 36),
            const SizedBox(height: 10),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ctTextoSuave, fontSize: 12.5),
            ),
            if (onReintentar != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Mensaje para listas sin resultados.
class VacioVista extends StatelessWidget {
  const VacioVista({super.key, required this.mensaje, this.icono});

  final String mensaje;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono ?? Icons.inbox_rounded, color: ctTextoMudo, size: 34),
            const SizedBox(height: 8),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ctTextoMudo, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

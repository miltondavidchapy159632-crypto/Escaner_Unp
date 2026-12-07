"""Aplica la retención configurada a eventos y sesiones cerradas."""

from datetime import timedelta

from django.conf import settings
from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.auditoria.models import EventoActividad, SesionUsuario


class Command(BaseCommand):
    help = "Elimina eventos y sesiones cerradas anteriores al periodo de retención."

    def add_arguments(self, parser):
        parser.add_argument(
            "--dias",
            type=int,
            default=getattr(settings, "AUDITORIA_RETENCION_DIAS", 180),
            help="Días de retención (por defecto AUDITORIA_RETENCION_DIAS).",
        )
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Muestra cuántos registros se eliminarían sin borrarlos.",
        )

    def handle(self, *args, **options):
        dias = max(1, int(options["dias"]))
        limite = timezone.now() - timedelta(days=dias)
        eventos = EventoActividad.objects.filter(fecha__lt=limite)
        sesiones = SesionUsuario.objects.filter(
            activa=False,
            iniciada_en__lt=limite,
        )
        total_eventos = eventos.count()
        total_sesiones = sesiones.count()

        if options["dry_run"]:
            self.stdout.write(
                self.style.WARNING(
                    "Se eliminarían "
                    f"{total_eventos} eventos y {total_sesiones} sesiones cerradas "
                    f"anteriores a {limite:%Y-%m-%d %H:%M} (dry-run)."
                )
            )
            return

        # Primero los eventos: si una sesión antigua aún tiene eventos recientes,
        # el FK SET_NULL conserva el evento y evita borrar historia reciente.
        eventos.delete()
        sesiones.delete()
        self.stdout.write(
            self.style.SUCCESS(
                f"Se eliminaron {total_eventos} eventos y {total_sesiones} "
                f"sesiones cerradas anteriores a {limite:%Y-%m-%d}."
            )
        )

"""Cierra las sesiones cuya fecha de expiración ya pasó."""

from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.auditoria.models import EventoActividad, SesionUsuario
from apps.auditoria.services import cerrar_sesion


class Command(BaseCommand):
    help = "Cierra las sesiones activas cuyo refresh token o sesión ya expiró."

    def add_arguments(self, parser):
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Muestra cuántas sesiones se cerrarían sin modificar la base.",
        )

    def handle(self, *args, **options):
        ahora = timezone.now()
        sesiones = SesionUsuario.objects.select_related("usuario").filter(
            activa=True,
            expira_en__isnull=False,
            expira_en__lte=ahora,
        )
        total = sesiones.count()
        if options["dry_run"]:
            self.stdout.write(
                self.style.WARNING(
                    f"Se cerrarían {total} sesiones expiradas (dry-run)."
                )
            )
            return

        cerradas = 0
        for sesion in sesiones.iterator():
            cerrar_sesion(
                sesion,
                motivo=SesionUsuario.MotivoCierre.EXPIRADA,
                fecha=ahora,
            )
            try:
                EventoActividad.objects.create(
                    usuario=sesion.usuario,
                    usuario_username=sesion.usuario_username,
                    usuario_nombre=sesion.usuario_nombre,
                    sesion=sesion,
                    fecha=ahora,
                    modulo=EventoActividad.Modulo.SISTEMA,
                    accion=EventoActividad.Accion.SESION_EXPIRADA,
                    accion_label="Sesión expirada",
                    referencia=sesion.usuario_username,
                    detalle="La sesión expiró automáticamente.",
                    resultado=EventoActividad.Resultado.EXITO,
                    ip=sesion.ip,
                    dispositivo=sesion.dispositivo,
                )
            except Exception as exc:  # la bitácora no debe romper el cierre
                self.stderr.write(
                    self.style.WARNING(
                        f"No se pudo registrar el evento de la sesión {sesion.pk}: {exc}"
                    )
                )
            cerradas += 1

        self.stdout.write(
            self.style.SUCCESS(f"Se cerraron {cerradas} sesiones expiradas.")
        )

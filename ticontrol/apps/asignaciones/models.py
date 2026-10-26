from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.utils import timezone

from apps.core.models import TimeStampedModel
from apps.inventario.models import Empleado, Equipo


class Asignacion(TimeStampedModel):
    equipo = models.ForeignKey(
        Equipo,
        on_delete=models.PROTECT,
        related_name="asignaciones",
        verbose_name="equipo",
    )
    empleado = models.ForeignKey(
        Empleado,
        on_delete=models.PROTECT,
        related_name="asignaciones",
        verbose_name="empleado",
    )
    fecha_entrega = models.DateField("fecha de entrega")
    fecha_devolucion_prevista = models.DateField(
        "fecha de devolución prevista", null=True, blank=True
    )
    fecha_devolucion = models.DateField(
        "fecha de devolución", null=True, blank=True
    )
    observaciones_entrega = models.TextField("observaciones de entrega", blank=True)
    observaciones_devolucion = models.TextField(
        "observaciones de devolución", blank=True
    )
    registrado_por = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="asignaciones_registradas",
        verbose_name="registrado por",
    )
    devuelto_por = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="asignaciones_devueltas",
        verbose_name="devuelto por",
        null=True,
        blank=True,
    )

    class Meta:
        db_table = "asignaciones"
        verbose_name = "asignación"
        verbose_name_plural = "asignaciones"
        ordering = ["-fecha_entrega", "-id"]
        constraints = [
            models.UniqueConstraint(
                fields=["equipo"],
                condition=models.Q(fecha_devolucion__isnull=True),
                name="uq_asignacion_activa_por_equipo",
            ),
            models.CheckConstraint(
                condition=(
                    models.Q(fecha_devolucion__isnull=True)
                    | models.Q(fecha_devolucion__gte=models.F("fecha_entrega"))
                ),
                name="chk_asignacion_fechas",
            ),
            models.CheckConstraint(
                condition=(
                    models.Q(fecha_devolucion_prevista__isnull=True)
                    | models.Q(
                        fecha_devolucion_prevista__gte=models.F("fecha_entrega")
                    )
                ),
                name="chk_asignacion_prevista",
            ),
        ]

    @property
    def activa(self) -> bool:
        return self.fecha_devolucion is None

    def clean(self):
        super().clean()
        errors = {}
        hoy = timezone.localdate()

        if self.fecha_entrega and self.fecha_entrega > hoy:
            errors["fecha_entrega"] = "La fecha de entrega no puede ser futura."

        if (
            self.fecha_devolucion_prevista
            and self.fecha_entrega
            and self.fecha_devolucion_prevista < self.fecha_entrega
        ):
            errors["fecha_devolucion_prevista"] = (
                "La devolución prevista no puede ser anterior a la entrega."
            )

        if (
            self.fecha_devolucion
            and self.fecha_entrega
            and self.fecha_devolucion < self.fecha_entrega
        ):
            errors["fecha_devolucion"] = (
                "La devolución no puede ser anterior a la entrega."
            )

        if self.fecha_devolucion and self.fecha_devolucion > hoy:
            errors["fecha_devolucion"] = "La devolución no puede ser futura."

        if self.fecha_devolucion is None and self.equipo_id:
            if (
                self._state.adding
                and self.equipo.estado != Equipo.Estado.OPERATIVO
            ):
                errors["equipo"] = "Solo se puede asignar un equipo operativo."

            activas = Asignacion.objects.filter(
                equipo_id=self.equipo_id,
                fecha_devolucion__isnull=True,
            )
            if self.pk:
                activas = activas.exclude(pk=self.pk)
            if activas.exists():
                errors["equipo"] = "El equipo ya tiene una asignación activa."

        if errors:
            raise ValidationError(errors)

    def __str__(self) -> str:
        return f"{self.equipo} → {self.empleado}"

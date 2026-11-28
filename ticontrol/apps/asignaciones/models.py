from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.utils import timezone

from apps.core.models import TimeStampedModel
from apps.inventario.models import Equipo
from apps.usuarios.models import Usuario


class Asignacion(TimeStampedModel):
    equipo = models.ForeignKey(
        Equipo,
        on_delete=models.PROTECT,
        related_name="asignaciones",
        verbose_name="equipo",
    )
    responsable = models.ForeignKey(
        Usuario,
        on_delete=models.PROTECT,
        related_name="asignaciones_recibidas",
        verbose_name="responsable",
        null=True,
        blank=True,
    )
    responsable_nombre = models.CharField(
        "responsable histórico",
        max_length=200,
        blank=True,
        editable=False,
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

        if self._state.adding and not self.responsable_id:
            errors["responsable"] = "Debe seleccionar un usuario responsable."

        if (
            self._state.adding or self.fecha_devolucion is None
        ) and self.equipo_id and self.responsable_id:
            if not self.responsable.is_active or self.responsable.rol != Usuario.Rol.SOLICITANTE:
                errors["responsable"] = (
                    "El responsable debe ser un usuario solicitante activo."
                )
            elif not self.equipo.facultad_id or not self.responsable.facultad_id:
                errors["equipo"] = (
                    "El equipo y el responsable deben tener una facultad asignada."
                )
            elif self.equipo.facultad_id != self.responsable.facultad_id:
                errors["equipo"] = (
                    "El equipo y el responsable deben pertenecer a la misma facultad."
                )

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

    def save(self, *args, **kwargs):
        if self._state.adding and self.responsable_id and not self.responsable_nombre:
            self.responsable_nombre = self.responsable.nombre_completo
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        responsable = self.responsable_nombre
        if not responsable and self.responsable_id:
            responsable = self.responsable.nombre_completo
        return f"{self.equipo} → {responsable or 'Sin responsable'}"

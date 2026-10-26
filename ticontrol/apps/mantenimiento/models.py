from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.utils import timezone

from apps.core.models import TimeStampedModel
from apps.inventario.models import Equipo
from apps.usuarios.models import Usuario


class Mantenimiento(TimeStampedModel):
    class Tipo(models.TextChoices):
        REVISION = "REVISION", "Revisión"
        REPARACION = "REPARACION", "Reparación"
        LIMPIEZA = "LIMPIEZA", "Limpieza"
        ACTUALIZACION = "ACTUALIZACION", "Actualización"
        OTRO = "OTRO", "Otro"

    equipo = models.ForeignKey(
        Equipo,
        on_delete=models.PROTECT,
        related_name="mantenimientos",
        verbose_name="equipo",
    )
    tecnico = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="mantenimientos_tecnico",
        verbose_name="técnico responsable",
        limit_choices_to={"rol": Usuario.Rol.TECNICO},
    )
    registrado_por = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="mantenimientos_registrados",
        verbose_name="registrado por",
    )
    fecha = models.DateField("fecha")
    tipo = models.CharField("tipo", max_length=20, choices=Tipo.choices)
    descripcion = models.TextField("descripción")
    observaciones = models.TextField("observaciones", blank=True)
    resultado = models.CharField(
        "resultado",
        max_length=20,
        choices=Equipo.Estado.choices,
    )
    estado_anterior = models.CharField(
        "estado anterior",
        max_length=20,
        choices=Equipo.Estado.choices,
    )
    estado_nuevo = models.CharField(
        "estado nuevo",
        max_length=20,
        choices=Equipo.Estado.choices,
    )

    class Meta:
        db_table = "mantenimientos"
        verbose_name = "mantenimiento"
        verbose_name_plural = "mantenimientos"
        ordering = ["-fecha", "-id"]

    def clean(self):
        super().clean()
        errors = {}

        if self.fecha and self.fecha > timezone.localdate():
            errors["fecha"] = "La fecha del mantenimiento no puede ser futura."

        if self.tecnico_id and self.tecnico.rol != Usuario.Rol.TECNICO:
            errors["tecnico"] = "El responsable debe ser un usuario con rol técnico."

        if (
            self.resultado
            and self.estado_nuevo
            and self.resultado != self.estado_nuevo
        ):
            errors["estado_nuevo"] = "El estado nuevo debe coincidir con el resultado."

        if errors:
            raise ValidationError(errors)

    def __str__(self) -> str:
        return f"{self.equipo} · {self.fecha} · {self.get_tipo_display()}"

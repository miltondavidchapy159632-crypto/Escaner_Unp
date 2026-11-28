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
            self._state.adding
            and self.equipo_id
            and self.tecnico_id
            and not self.equipo.facultad_id
        ):
            errors["equipo"] = "El equipo debe tener una facultad asignada."
        elif (
            self._state.adding
            and self.equipo_id
            and self.tecnico_id
            and not self.tecnico.facultades.filter(pk=self.equipo.facultad_id).exists()
        ):
            errors["tecnico"] = (
                "El técnico no tiene asignada la facultad del equipo."
            )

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


class SolicitudMantenimiento(TimeStampedModel):
    class Prioridad(models.TextChoices):
        BAJA = "BAJA", "Baja"
        MEDIA = "MEDIA", "Media"
        ALTA = "ALTA", "Alta"

    class Estado(models.TextChoices):
        PENDIENTE = "PENDIENTE", "Pendiente"
        EN_PROCESO = "EN_PROCESO", "En proceso"
        RESUELTA = "RESUELTA", "Resuelta"
        CANCELADA = "CANCELADA", "Cancelada"

    equipo = models.ForeignKey(
        Equipo,
        on_delete=models.PROTECT,
        related_name="solicitudes",
        verbose_name="equipo",
    )
    solicitante = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="solicitudes_creadas",
        verbose_name="solicitante",
    )
    descripcion = models.TextField("descripción de la falla")
    prioridad = models.CharField(
        "prioridad",
        max_length=10,
        choices=Prioridad.choices,
        default=Prioridad.MEDIA,
    )
    estado = models.CharField(
        "estado",
        max_length=15,
        choices=Estado.choices,
        default=Estado.PENDIENTE,
    )
    tecnico_asignado = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="solicitudes_asignadas",
        verbose_name="técnico asignado",
        null=True,
        blank=True,
        limit_choices_to={"rol": Usuario.Rol.TECNICO},
    )
    mantenimiento = models.OneToOneField(
        Mantenimiento,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="solicitud_origen",
        verbose_name="mantenimiento asociado",
    )

    class Meta:
        db_table = "solicitudes_mantenimiento"
        verbose_name = "solicitud de mantenimiento"
        verbose_name_plural = "solicitudes de mantenimiento"
        ordering = ["-creado_en", "-id"]

    def clean(self):
        super().clean()
        errors = {}
        if (
            self.tecnico_asignado_id
            and self.tecnico_asignado.rol != Usuario.Rol.TECNICO
        ):
            errors["tecnico_asignado"] = (
                "El técnico asignado debe tener rol técnico."
            )
        if (
            self.tecnico_asignado_id
            and self.equipo_id
            and self.estado not in {self.Estado.RESUELTA, self.Estado.CANCELADA}
            and not self.equipo.facultad_id
        ):
            errors["equipo"] = "El equipo debe tener una facultad asignada."
        elif (
            self.tecnico_asignado_id
            and self.equipo_id
            and self.estado not in {self.Estado.RESUELTA, self.Estado.CANCELADA}
            and not self.tecnico_asignado.facultades.filter(
                pk=self.equipo.facultad_id
            ).exists()
        ):
            errors["tecnico_asignado"] = (
                "El técnico no tiene asignada la facultad del equipo."
            )
        if errors:
            raise ValidationError(errors)

    def __str__(self) -> str:
        return f"#{self.pk} · {self.equipo.codigo_identificacion} · {self.get_estado_display()}"

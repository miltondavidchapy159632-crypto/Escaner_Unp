from django.contrib.auth.models import AbstractUser
from django.core.exceptions import ValidationError
from django.db import models

from apps.core.models import TimeStampedModel


class Usuario(AbstractUser, TimeStampedModel):
    """Usuario del sistema con rol administrativo, técnico o solicitante."""

    class Rol(models.TextChoices):
        ADMIN = "ADMIN", "Administrador"
        TECNICO = "TECNICO", "Técnico"
        SOLICITANTE = "SOLICITANTE", "Solicitante"

    rol = models.CharField(
        "rol",
        max_length=15,
        choices=Rol.choices,
        default=Rol.TECNICO,
    )
    facultad = models.ForeignKey(
        "inventario.Facultad",
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="solicitantes",
        verbose_name="facultad",
    )
    facultades = models.ManyToManyField(
        "inventario.Facultad",
        blank=True,
        related_name="tecnicos",
        verbose_name="facultades que atiende",
    )

    class Meta:
        db_table = "usuarios"
        verbose_name = "usuario"
        verbose_name_plural = "usuarios"
        ordering = ["username"]

    @property
    def nombre_completo(self) -> str:
        return self.get_full_name().strip() or self.username

    @property
    def es_admin(self) -> bool:
        return self.rol == self.Rol.ADMIN or self.is_superuser

    @property
    def es_tecnico(self) -> bool:
        return self.rol == self.Rol.TECNICO

    @property
    def es_solicitante(self) -> bool:
        return self.rol == self.Rol.SOLICITANTE

    def clean(self):
        super().clean()
        if self.rol == self.Rol.SOLICITANTE and not self.facultad_id:
            raise ValidationError(
                {"facultad": "Un usuario con rol Solicitante debe tener una facultad."}
            )
        if self.rol != self.Rol.SOLICITANTE and self.facultad_id:
            raise ValidationError(
                {"facultad": "Solamente un solicitante puede tener facultad asignada."}
            )

    def __str__(self) -> str:
        return self.nombre_completo


class IntentoLogin(models.Model):
    """Contador persistente de accesos fallidos por cuenta o dirección IP."""

    class Tipo(models.TextChoices):
        CUENTA = "CUENTA", "Cuenta"
        IP = "IP", "Dirección IP"

    tipo = models.CharField(max_length=10, choices=Tipo.choices)
    clave = models.CharField(max_length=64)
    intentos = models.PositiveSmallIntegerField(default=0)
    bloqueado_hasta = models.DateTimeField(null=True, blank=True)
    actualizado_en = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "intentos_login"
        constraints = [
            models.UniqueConstraint(
                fields=["tipo", "clave"],
                name="uq_intento_login_tipo_clave",
            )
        ]

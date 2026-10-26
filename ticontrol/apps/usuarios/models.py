from django.contrib.auth.models import AbstractUser
from django.db import models

from apps.core.models import TimeStampedModel


class Usuario(AbstractUser, TimeStampedModel):
    """Usuario del sistema con rol administrativo o técnico."""

    class Rol(models.TextChoices):
        ADMIN = "ADMIN", "Administrador"
        TECNICO = "TECNICO", "Técnico"

    rol = models.CharField(
        "rol",
        max_length=10,
        choices=Rol.choices,
        default=Rol.TECNICO,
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

    def __str__(self) -> str:
        return self.nombre_completo

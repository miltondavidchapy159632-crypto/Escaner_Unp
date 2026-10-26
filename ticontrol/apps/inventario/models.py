from django.db import models
from django.db.models import Q
from django.db.models.functions import Upper

from apps.core.models import TimeStampedModel


class Area(TimeStampedModel):
    nombre = models.CharField("nombre", max_length=100, unique=True)
    activo = models.BooleanField("activo", default=True)

    class Meta:
        db_table = "areas"
        verbose_name = "área"
        verbose_name_plural = "áreas"
        ordering = ["nombre"]

    def __str__(self) -> str:
        return self.nombre


class Empleado(TimeStampedModel):
    nombres = models.CharField("nombres", max_length=100)
    apellidos = models.CharField("apellidos", max_length=100)
    documento = models.CharField("documento", max_length=20, unique=True)
    cargo = models.CharField("cargo", max_length=100)
    area = models.ForeignKey(
        Area,
        on_delete=models.PROTECT,
        related_name="empleados",
        verbose_name="área",
    )
    email = models.EmailField("correo electrónico", blank=True)
    activo = models.BooleanField("activo", default=True)

    class Meta:
        db_table = "empleados"
        verbose_name = "empleado"
        verbose_name_plural = "empleados"
        ordering = ["apellidos", "nombres"]

    @property
    def nombre_completo(self) -> str:
        return f"{self.nombres} {self.apellidos}".strip()

    def __str__(self) -> str:
        return f"{self.nombre_completo} ({self.documento})"


class Equipo(TimeStampedModel):
    class Tipo(models.TextChoices):
        LAPTOP = "LAPTOP", "Laptop"
        DESKTOP = "DESKTOP", "Computadora de escritorio"
        MONITOR = "MONITOR", "Monitor"
        IMPRESORA = "IMPRESORA", "Impresora"
        PROYECTOR = "PROYECTOR", "Proyector"
        OTRO = "OTRO", "Otro"

    class Estado(models.TextChoices):
        OPERATIVO = "OPERATIVO", "Operativo"
        EN_REPARACION = "EN_REPARACION", "En reparación"
        DADO_DE_BAJA = "DADO_DE_BAJA", "Dado de baja"

    codigo_identificacion = models.CharField(
        "código de identificación", max_length=50, unique=True
    )
    tipo = models.CharField("tipo", max_length=20, choices=Tipo.choices)
    marca = models.CharField("marca", max_length=100)
    modelo = models.CharField("modelo", max_length=100)
    numero_serie = models.CharField("número de serie", max_length=100, blank=True)
    fecha_adquisicion = models.DateField("fecha de adquisición")
    estado = models.CharField(
        "estado",
        max_length=20,
        choices=Estado.choices,
        default=Estado.OPERATIVO,
    )
    ubicacion = models.CharField("ubicación", max_length=150, blank=True)
    observaciones = models.TextField("observaciones", blank=True)

    class Meta:
        db_table = "equipos"
        verbose_name = "equipo"
        verbose_name_plural = "equipos"
        ordering = ["codigo_identificacion"]
        constraints = [
            models.UniqueConstraint(
                fields=["numero_serie"],
                condition=~Q(numero_serie=""),
                name="uq_equipo_serie_no_vacia",
            ),
            models.CheckConstraint(
                condition=Q(
                    codigo_identificacion=Upper("codigo_identificacion")
                ),
                name="chk_equipo_codigo_mayusculas",
            ),
        ]

    @property
    def asignacion_activa(self):
        return self.asignaciones.filter(fecha_devolucion__isnull=True).first()

    @property
    def disponible(self) -> bool:
        return (
            self.estado == self.Estado.OPERATIVO
            and self.asignacion_activa is None
        )

    def save(self, *args, **kwargs):
        self.codigo_identificacion = (self.codigo_identificacion or "").strip().upper()
        self.numero_serie = (self.numero_serie or "").strip().upper()
        self.marca = (self.marca or "").strip()
        self.modelo = (self.modelo or "").strip()
        self.ubicacion = (self.ubicacion or "").strip()
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"{self.codigo_identificacion} · {self.marca} {self.modelo}"

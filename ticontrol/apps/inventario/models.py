import re
import unicodedata

from django.core.exceptions import ValidationError
from django.db import models
from django.db.models import Q
from django.db.models.functions import Upper

from apps.core.models import TimeStampedModel


PALABRAS_OMITIDAS_CODIGO = {
    "A",
    "AL",
    "CON",
    "DE",
    "DEL",
    "E",
    "EN",
    "LA",
    "LAS",
    "LOS",
    "PARA",
    "POR",
    "Y",
}


def _normalizar_nombre(valor: object) -> str:
    texto = unicodedata.normalize("NFKD", str(valor or ""))
    texto = "".join(caracter for caracter in texto if not unicodedata.combining(caracter))
    return " ".join(texto.casefold().split())


class Facultad(TimeStampedModel):
    nombre = models.CharField("nombre", max_length=100)
    codigo = models.CharField("código", max_length=20, unique=True, editable=False)
    activo = models.BooleanField("activo", default=True)

    class Meta:
        db_table = "facultades"
        verbose_name = "facultad"
        verbose_name_plural = "facultades"
        ordering = ["nombre"]
        constraints = [
            models.UniqueConstraint(
                Upper("nombre"),
                name="uq_facultad_nombre_mayusculas",
            ),
            models.CheckConstraint(
                condition=Q(codigo=Upper("codigo")),
                name="chk_facultad_codigo_mayusculas",
            ),
        ]

    @staticmethod
    def nombre_normalizado(valor: object) -> str:
        return _normalizar_nombre(valor)

    @staticmethod
    def codigo_base(nombre: object) -> str:
        texto = unicodedata.normalize("NFKD", str(nombre or ""))
        texto = "".join(
            caracter for caracter in texto if not unicodedata.combining(caracter)
        ).upper()
        palabras = re.findall(r"[A-Z0-9]+", texto)
        iniciales = [
            palabra[0]
            for palabra in palabras
            if palabra != "FACULTAD" and palabra not in PALABRAS_OMITIDAS_CODIGO
        ]
        return ("F" + "".join(iniciales))[:20]

    def _codigo_disponible(self) -> str:
        base = self.codigo_base(self.nombre)
        codigo = base
        numero = 2
        while True:
            coincidencias = Facultad.objects.filter(codigo__iexact=codigo)
            if self.pk:
                coincidencias = coincidencias.exclude(pk=self.pk)
            if not coincidencias.exists():
                return codigo
            sufijo = str(numero)
            codigo = f"{base[: 20 - len(sufijo)]}{sufijo}"
            numero += 1

    def clean(self):
        super().clean()
        self.nombre = (self.nombre or "").strip()
        nombre_normalizado = self.nombre_normalizado(self.nombre)
        duplicadas = (
            Facultad.objects.exclude(pk=self.pk)
            if self.pk
            else Facultad.objects.all()
        )
        if any(
            self.nombre_normalizado(nombre) == nombre_normalizado
            for nombre in duplicadas.values_list("nombre", flat=True)
        ):
            raise ValidationError(
                {"nombre": "Ya existe una facultad con ese nombre."}
            )
        if not self.codigo:
            self.codigo = self._codigo_disponible()

    def save(self, *args, **kwargs):
        self.nombre = (self.nombre or "").strip()
        if self.codigo:
            self.codigo = self.codigo.strip().upper()
        else:
            self.codigo = self._codigo_disponible()
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return self.nombre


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
    facultad = models.ForeignKey(
        Facultad,
        on_delete=models.PROTECT,
        related_name="equipos",
        null=True,
        blank=True,
        verbose_name="facultad",
    )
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

    def clean(self):
        super().clean()
        if not self.facultad_id:
            raise ValidationError(
                {"facultad": "Debe seleccionar la facultad del equipo."}
            )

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

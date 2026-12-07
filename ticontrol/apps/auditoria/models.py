"""Modelos persistentes de sesiones y actividad de usuarios.

La bitácora es deliberadamente independiente de los módulos de negocio: guarda
copias históricas del usuario y del dispositivo para que siga siendo legible
aunque una cuenta o una sesión se elimine más adelante.
"""

from django.conf import settings
from django.db import models
from django.db.models import Q
from django.utils import timezone


class SesionUsuario(models.Model):
    """Entrada y salida de un usuario, con origen y datos del cliente."""

    class Origen(models.TextChoices):
        WEB = "WEB", "Web"
        FLUTTER_ANDROID = "FLUTTER_ANDROID", "App Android"
        FLUTTER_WINDOWS = "FLUTTER_WINDOWS", "App Windows"
        FLUTTER_WEB = "FLUTTER_WEB", "App Web"
        API = "API", "API"
        DESCONOCIDO = "DESCONOCIDO", "Desconocido"

    class MotivoCierre(models.TextChoices):
        LOGOUT = "LOGOUT", "Cierre de sesión"
        EXPIRADA = "EXPIRADA", "Expiración"
        REVOCADA = "REVOCADA", "Token revocado"
        REEMPLAZADA = "REEMPLAZADA", "Nuevo inicio de sesión"
        CAMBIO_PASSWORD = "CAMBIO_PASSWORD", "Cambio de contraseña"
        ADMINISTRATIVA = "ADMINISTRATIVA", "Cierre administrativo"

    usuario = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="sesiones_auditoria",
        verbose_name="usuario",
    )
    usuario_username = models.CharField(
        "username histórico", max_length=150, blank=True, default=""
    )
    usuario_nombre = models.CharField(
        "nombre histórico", max_length=255, blank=True, default=""
    )
    origen = models.CharField(
        "origen",
        max_length=20,
        choices=Origen.choices,
        default=Origen.DESCONOCIDO,
    )
    session_key = models.CharField(
        "clave de sesión", max_length=64, blank=True, default="", db_index=True
    )
    jwt_jti = models.CharField(
        "JTI del refresh token", max_length=64, blank=True, default="", db_index=True
    )
    ip = models.GenericIPAddressField("IP", null=True, blank=True)
    user_agent = models.TextField("User-Agent", blank=True, default="")
    dispositivo = models.CharField(
        "dispositivo", max_length=120, blank=True, default=""
    )
    sistema_operativo = models.CharField(
        "sistema operativo", max_length=80, blank=True, default=""
    )
    navegador = models.CharField(
        "navegador", max_length=80, blank=True, default=""
    )
    app_version = models.CharField(
        "versión del cliente", max_length=40, blank=True, default=""
    )
    iniciada_en = models.DateTimeField("iniciada en", default=timezone.now)
    ultima_actividad = models.DateTimeField(
        "última actividad", default=timezone.now
    )
    expira_en = models.DateTimeField("expira en", null=True, blank=True)
    cerrada_en = models.DateTimeField("cerrada en", null=True, blank=True)
    motivo_cierre = models.CharField(
        "motivo de cierre",
        max_length=20,
        choices=MotivoCierre.choices,
        blank=True,
        default="",
    )
    activa = models.BooleanField("activa", default=True)
    metadata = models.JSONField("metadatos", default=dict, blank=True)

    class Meta:
        db_table = "sesiones_usuario"
        verbose_name = "sesión de usuario"
        verbose_name_plural = "sesiones de usuario"
        ordering = ["-iniciada_en", "-id"]
        indexes = [
            models.Index(
                fields=["usuario", "iniciada_en"],
                name="idx_sesion_usuario_fecha",
            ),
            models.Index(
                fields=["usuario", "activa"],
                name="idx_sesion_usuario_activa",
            ),
            models.Index(fields=["iniciada_en"], name="idx_sesion_iniciada"),
            models.Index(fields=["ip"], name="idx_sesion_ip"),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=["session_key"],
                condition=Q(activa=True) & ~Q(session_key=""),
                name="uq_sesion_session_key",
            ),
            models.UniqueConstraint(
                fields=["jwt_jti"],
                condition=~Q(jwt_jti=""),
                name="uq_sesion_jwt_jti",
            ),
        ]

    def __str__(self) -> str:
        usuario = self.usuario_username or "usuario eliminado"
        return f"{usuario} · {self.get_origen_display()} · {self.iniciada_en:%Y-%m-%d %H:%M}"

    @property
    def esta_vigente(self) -> bool:
        return bool(
            self.activa
            and (self.expira_en is None or self.expira_en > timezone.now())
        )

    @property
    def estado(self) -> str:
        if self.activa and self.esta_vigente:
            return "ACTIVA"
        if self.motivo_cierre == self.MotivoCierre.EXPIRADA:
            return "EXPIRADA"
        if self.activa and self.expira_en and self.expira_en <= timezone.now():
            return "EXPIRADA"
        return "CERRADA"

    @property
    def duracion_segundos(self) -> int | None:
        if not self.cerrada_en:
            return None
        return max(0, int((self.cerrada_en - self.iniciada_en).total_seconds()))

    def marcar_actividad(self, fecha=None) -> None:
        self.ultima_actividad = fecha or timezone.now()

    def cerrar(self, motivo: str = MotivoCierre.LOGOUT, fecha=None) -> None:
        if not self.activa:
            return
        ahora = fecha or timezone.now()
        self.activa = False
        self.cerrada_en = ahora
        self.motivo_cierre = motivo
        self.save(
            update_fields=[
                "activa",
                "cerrada_en",
                "motivo_cierre",
                "ultima_actividad",
            ]
        )

    def save(self, *args, **kwargs):
        if self.usuario_id:
            usuario = self.usuario
            if usuario is not None:
                if not self.usuario_username:
                    self.usuario_username = str(usuario.username)[:150]
                if not self.usuario_nombre:
                    nombre = getattr(usuario, "nombre_completo", "") or ""
                    self.usuario_nombre = str(nombre)[:255]
        super().save(*args, **kwargs)


class EventoActividad(models.Model):
    """Acción concreta realizada por un usuario dentro de una sesión."""

    class Modulo(models.TextChoices):
        AUTH = "AUTH", "Autenticación"
        PERFIL = "PERFIL", "Perfil"
        EQUIPO = "EQUIPO", "Equipo"
        ASIGNACION = "ASIGNACION", "Asignación"
        DEVOLUCION = "DEVOLUCION", "Devolución"
        MANTENIMIENTO = "MANTENIMIENTO", "Mantenimiento"
        SOLICITUD = "SOLICITUD", "Solicitud"
        USUARIO = "USUARIO", "Usuario"
        FACULTAD = "FACULTAD", "Facultad"
        AUDITORIA = "AUDITORIA", "Auditoría"
        SISTEMA = "SISTEMA", "Sistema"

    class Accion(models.TextChoices):
        LOGIN = "LOGIN", "Inicio de sesión"
        LOGIN_FALLIDO = "LOGIN_FALLIDO", "Inicio de sesión fallido"
        LOGIN_BLOQUEADO = "LOGIN_BLOQUEADO", "Inicio de sesión bloqueado"
        LOGOUT = "LOGOUT", "Cierre de sesión"
        CAMBIO_PASSWORD = "CAMBIO_PASSWORD", "Cambio de contraseña"
        CREAR = "CREAR", "Creación"
        ACTUALIZAR = "ACTUALIZAR", "Actualización"
        ASIGNAR = "ASIGNAR", "Asignación"
        DEVOLVER = "DEVOLVER", "Devolución"
        REGISTRAR = "REGISTRAR", "Registro"
        CONSULTAR = "CONSULTAR", "Consulta"
        EXPORTAR = "EXPORTAR", "Exportación"
        SESION_EXPIRADA = "SESION_EXPIRADA", "Sesión expirada"

    class Resultado(models.TextChoices):
        EXITO = "EXITO", "Éxito"
        FALLO = "FALLO", "Fallo"
        BLOQUEADO = "BLOQUEADO", "Bloqueado"

    usuario = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="eventos_auditoria",
        verbose_name="usuario",
    )
    usuario_username = models.CharField(
        "username histórico", max_length=150, blank=True, default=""
    )
    usuario_nombre = models.CharField(
        "nombre histórico", max_length=255, blank=True, default=""
    )
    sesion = models.ForeignKey(
        SesionUsuario,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="eventos",
        verbose_name="sesión",
    )
    fecha = models.DateTimeField("fecha", default=timezone.now, db_index=True)
    modulo = models.CharField("módulo", max_length=20, choices=Modulo.choices)
    accion = models.CharField("acción", max_length=40, choices=Accion.choices)
    accion_label = models.CharField(
        "acción legible", max_length=120, blank=True, default=""
    )
    referencia = models.CharField(
        "referencia", max_length=160, blank=True, default=""
    )
    detalle = models.TextField("detalle", blank=True, default="")
    objeto_tipo = models.CharField(
        "tipo de objeto", max_length=80, blank=True, default=""
    )
    objeto_id = models.CharField(
        "ID del objeto", max_length=64, blank=True, default=""
    )
    resultado = models.CharField(
        "resultado",
        max_length=20,
        choices=Resultado.choices,
        default=Resultado.EXITO,
    )
    ip = models.GenericIPAddressField("IP", null=True, blank=True)
    dispositivo = models.CharField(
        "dispositivo", max_length=120, blank=True, default=""
    )
    metadata = models.JSONField("metadatos", default=dict, blank=True)
    duracion_ms = models.PositiveIntegerField(
        "duración (ms)", null=True, blank=True
    )

    class Meta:
        db_table = "eventos_actividad"
        verbose_name = "evento de actividad"
        verbose_name_plural = "eventos de actividad"
        ordering = ["-fecha", "-id"]
        indexes = [
            models.Index(
                fields=["usuario", "fecha"], name="idx_evento_usuario_fecha"
            ),
            models.Index(
                fields=["sesion", "fecha"], name="idx_evento_sesion_fecha"
            ),
            models.Index(
                fields=["modulo", "fecha"], name="idx_evento_modulo_fecha"
            ),
            models.Index(
                fields=["accion", "fecha"], name="idx_evento_accion_fecha"
            ),
            models.Index(
                fields=["resultado", "fecha"], name="idx_evento_resultado_fecha"
            ),
        ]

    def __str__(self) -> str:
        usuario = self.usuario_username or "usuario eliminado"
        return f"{usuario} · {self.get_modulo_display()} · {self.accion_label or self.accion}"

    def save(self, *args, **kwargs):
        if self.usuario_id:
            usuario = self.usuario
            if usuario is not None:
                if not self.usuario_username:
                    self.usuario_username = str(usuario.username)[:150]
                if not self.usuario_nombre:
                    nombre = getattr(usuario, "nombre_completo", "") or ""
                    self.usuario_nombre = str(nombre)[:255]
        if not self.accion_label and self.accion:
            self.accion_label = dict(self.Accion.choices).get(
                self.accion, self.accion
            )[:120]
        super().save(*args, **kwargs)

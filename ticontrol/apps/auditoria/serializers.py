"""Contrato JSON de la auditoría de usuarios, sesiones y actividad."""

from django.utils import timezone
from rest_framework import serializers

from .models import EventoActividad, SesionUsuario


def _iso(valor):
    if not valor:
        return None
    if timezone.is_aware(valor):
        valor = timezone.localtime(valor)
    return valor.isoformat()


class SesionUsuarioSerializer(serializers.ModelSerializer):
    iniciadaEn = serializers.DateTimeField(source="iniciada_en", read_only=True)
    ultimaActividad = serializers.DateTimeField(
        source="ultima_actividad", read_only=True
    )
    cerradaEn = serializers.DateTimeField(
        source="cerrada_en", read_only=True, allow_null=True
    )
    duracionSegundos = serializers.SerializerMethodField()
    origenLabel = serializers.CharField(source="get_origen_display", read_only=True)
    sistemaOperativo = serializers.CharField(
        source="sistema_operativo", read_only=True
    )
    appVersion = serializers.CharField(source="app_version", read_only=True)
    estado = serializers.SerializerMethodField()
    motivoCierre = serializers.CharField(source="motivo_cierre", read_only=True)
    motivoCierreLabel = serializers.SerializerMethodField()

    class Meta:
        model = SesionUsuario
        fields = [
            "id",
            "iniciadaEn",
            "ultimaActividad",
            "cerradaEn",
            "duracionSegundos",
            "ip",
            "origen",
            "origenLabel",
            "dispositivo",
            "navegador",
            "sistemaOperativo",
            "appVersion",
            "estado",
            "motivoCierre",
            "motivoCierreLabel",
        ]

    def get_duracionSegundos(self, obj) -> int | None:
        return obj.duracion_segundos

    def get_estado(self, obj) -> str:
        return obj.estado

    def get_motivoCierreLabel(self, obj) -> str:
        if not obj.motivo_cierre:
            return ""
        return obj.get_motivo_cierre_display()


class EventoActividadSerializer(serializers.ModelSerializer):
    fecha = serializers.DateTimeField(read_only=True)
    moduloLabel = serializers.CharField(source="get_modulo_display", read_only=True)
    accionLabel = serializers.CharField(source="accion_label", read_only=True)
    resultadoLabel = serializers.CharField(
        source="get_resultado_display", read_only=True
    )
    sesionId = serializers.IntegerField(source="sesion_id", read_only=True)
    duracionMs = serializers.IntegerField(
        source="duracion_ms", read_only=True, allow_null=True
    )

    class Meta:
        model = EventoActividad
        fields = [
            "id",
            "fecha",
            "modulo",
            "moduloLabel",
            "accion",
            "accionLabel",
            "referencia",
            "detalle",
            "resultado",
            "resultadoLabel",
            "ip",
            "dispositivo",
            "sesionId",
            "duracionMs",
        ]


class UsuarioAuditoriaListSerializer(serializers.Serializer):
    username = serializers.CharField(read_only=True)
    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    email = serializers.EmailField(read_only=True)
    rol = serializers.CharField(read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    facultad = serializers.SerializerMethodField()
    activo = serializers.BooleanField(source="is_active", read_only=True)
    ultimoAcceso = serializers.SerializerMethodField()
    ultimaActividad = serializers.SerializerMethodField()
    ultimaIp = serializers.SerializerMethodField()
    ultimoDispositivo = serializers.SerializerMethodField()
    sesionesActivas = serializers.SerializerMethodField()
    acciones = serializers.SerializerMethodField()
    ultimaAccion = serializers.SerializerMethodField()

    def get_facultad(self, obj) -> str | None:
        return obj.facultad.nombre if obj.facultad_id else None

    def get_ultimoAcceso(self, obj) -> str | None:
        return _iso(getattr(obj, "ultimo_acceso", None) or obj.last_login)

    def get_ultimaActividad(self, obj) -> str | None:
        return _iso(
            getattr(obj, "ultima_actividad", None)
            or getattr(obj, "ultimo_acceso", None)
            or obj.last_login
        )

    def get_ultimaIp(self, obj) -> str | None:
        valor = getattr(obj, "ultima_ip", None)
        return str(valor) if valor else None

    def get_ultimoDispositivo(self, obj) -> str:
        return getattr(obj, "ultimo_dispositivo", None) or "Desconocido"

    def get_sesionesActivas(self, obj) -> int:
        return int(getattr(obj, "sesiones_activas", 0) or 0)

    def get_acciones(self, obj) -> int:
        return int(getattr(obj, "acciones", 0) or 0)

    def get_ultimaAccion(self, obj) -> str:
        return getattr(obj, "ultima_accion", None) or "Sin actividad registrada"


class UsuarioAuditoriaDetalleSerializer(serializers.Serializer):
    id = serializers.IntegerField(read_only=True)
    username = serializers.CharField(read_only=True)
    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    email = serializers.EmailField(read_only=True)
    rol = serializers.CharField(read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    facultad = serializers.SerializerMethodField()
    activo = serializers.BooleanField(source="is_active", read_only=True)
    fechaRegistro = serializers.DateTimeField(source="date_joined", read_only=True)
    ultimoAcceso = serializers.SerializerMethodField()

    def get_facultad(self, obj) -> str | None:
        return obj.facultad.nombre if obj.facultad_id else None

    def get_ultimoAcceso(self, obj) -> str | None:
        return _iso(obj.last_login)

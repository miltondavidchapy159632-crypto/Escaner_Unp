from django.contrib import admin

from .models import EventoActividad, SesionUsuario


@admin.register(SesionUsuario)
class SesionUsuarioAdmin(admin.ModelAdmin):
    list_display = (
        "usuario_username",
        "origen",
        "ip",
        "dispositivo",
        "iniciada_en",
        "cerrada_en",
        "activa",
    )
    list_filter = ("origen", "activa", "motivo_cierre", "iniciada_en")
    search_fields = (
        "usuario_username",
        "usuario_nombre",
        "ip",
        "dispositivo",
        "navegador",
    )
    readonly_fields = ("iniciada_en", "ultima_actividad")
    date_hierarchy = "iniciada_en"


@admin.register(EventoActividad)
class EventoActividadAdmin(admin.ModelAdmin):
    list_display = (
        "fecha",
        "usuario_username",
        "modulo",
        "accion_label",
        "referencia",
        "resultado",
        "ip",
    )
    list_filter = ("modulo", "accion", "resultado", "fecha")
    search_fields = (
        "usuario_username",
        "usuario_nombre",
        "referencia",
        "detalle",
        "ip",
    )
    readonly_fields = ("fecha",)
    date_hierarchy = "fecha"

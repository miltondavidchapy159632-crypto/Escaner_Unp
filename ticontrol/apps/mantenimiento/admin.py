from django.contrib import admin

from .models import Mantenimiento, SolicitudMantenimiento


@admin.register(Mantenimiento)
class MantenimientoAdmin(admin.ModelAdmin):
    list_display = (
        "equipo",
        "fecha",
        "tipo",
        "tecnico",
        "resultado",
        "estado_anterior",
        "estado_nuevo",
    )
    list_filter = ("tipo", "resultado", "fecha")
    search_fields = (
        "equipo__codigo_identificacion",
        "descripcion",
        "tecnico__username",
        "tecnico__first_name",
        "tecnico__last_name",
    )
    autocomplete_fields = ("equipo", "tecnico", "registrado_por")
    list_select_related = ("equipo", "tecnico", "registrado_por")
    date_hierarchy = "fecha"
    readonly_fields = ("creado_en", "actualizado_en")


@admin.register(SolicitudMantenimiento)
class SolicitudMantenimientoAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "equipo",
        "solicitante",
        "prioridad",
        "estado",
        "tecnico_asignado",
        "creado_en",
    )
    list_filter = ("estado", "prioridad", "creado_en")
    search_fields = (
        "equipo__codigo_identificacion",
        "solicitante__username",
        "descripcion",
    )
    autocomplete_fields = ("equipo", "solicitante", "tecnico_asignado", "mantenimiento")
    readonly_fields = ("creado_en", "actualizado_en")

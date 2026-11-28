from django.contrib import admin

from .models import Asignacion


class EstadoAsignacionFilter(admin.SimpleListFilter):
    title = "estado"
    parameter_name = "estado"

    def lookups(self, request, model_admin):
        return (("activa", "Activa"), ("devuelta", "Devuelta"))

    def queryset(self, request, queryset):
        if self.value() == "activa":
            return queryset.filter(fecha_devolucion__isnull=True)
        if self.value() == "devuelta":
            return queryset.filter(fecha_devolucion__isnull=False)
        return queryset


@admin.register(Asignacion)
class AsignacionAdmin(admin.ModelAdmin):
    list_display = (
        "equipo",
        "responsable",
        "responsable_nombre",
        "fecha_entrega",
        "fecha_devolucion_prevista",
        "fecha_devolucion",
        "esta_activa",
        "registrado_por",
    )
    list_filter = (EstadoAsignacionFilter, "fecha_entrega")
    search_fields = (
        "equipo__codigo_identificacion",
        "responsable__first_name",
        "responsable__last_name",
        "responsable__username",
        "responsable_nombre",
    )
    autocomplete_fields = ("equipo", "responsable", "registrado_por", "devuelto_por")
    list_select_related = ("equipo", "responsable", "registrado_por", "devuelto_por")
    date_hierarchy = "fecha_entrega"
    readonly_fields = ("creado_en", "actualizado_en")

    @admin.display(boolean=True, description="activa")
    def esta_activa(self, obj):
        return obj.activa

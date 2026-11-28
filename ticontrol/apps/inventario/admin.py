from django.contrib import admin

from .models import Equipo, Facultad


@admin.register(Facultad)
class FacultadAdmin(admin.ModelAdmin):
    list_display = ("codigo", "nombre", "activo", "creado_en")
    list_filter = ("activo",)
    search_fields = ("codigo", "nombre")
    readonly_fields = ("codigo", "creado_en", "actualizado_en")


@admin.register(Equipo)
class EquipoAdmin(admin.ModelAdmin):
    list_display = (
        "codigo_identificacion",
        "tipo",
        "marca",
        "modelo",
        "estado",
        "facultad",
        "ubicacion",
        "disponible",
    )
    list_filter = ("facultad", "tipo", "estado")
    search_fields = (
        "codigo_identificacion",
        "marca",
        "modelo",
        "numero_serie",
        "ubicacion",
    )
    readonly_fields = ("creado_en", "actualizado_en")
    date_hierarchy = "fecha_adquisicion"

    @admin.display(boolean=True, description="disponible")
    def disponible(self, obj):
        return obj.disponible

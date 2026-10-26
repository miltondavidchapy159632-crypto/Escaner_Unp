from django.contrib import admin

from .models import Area, Empleado, Equipo


@admin.register(Area)
class AreaAdmin(admin.ModelAdmin):
    list_display = ("nombre", "activo", "creado_en")
    list_filter = ("activo",)
    search_fields = ("nombre",)
    readonly_fields = ("creado_en", "actualizado_en")


@admin.register(Empleado)
class EmpleadoAdmin(admin.ModelAdmin):
    list_display = ("nombres", "apellidos", "documento", "cargo", "area", "activo")
    list_filter = ("area", "activo", "cargo")
    search_fields = ("nombres", "apellidos", "documento", "email")
    autocomplete_fields = ("area",)
    readonly_fields = ("creado_en", "actualizado_en")


@admin.register(Equipo)
class EquipoAdmin(admin.ModelAdmin):
    list_display = (
        "codigo_identificacion",
        "tipo",
        "marca",
        "modelo",
        "estado",
        "ubicacion",
        "disponible",
    )
    list_filter = ("tipo", "estado")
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

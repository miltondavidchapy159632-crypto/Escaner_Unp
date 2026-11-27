from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin

from .models import Usuario


@admin.register(Usuario)
class UsuarioAdmin(BaseUserAdmin):
    list_display = ("username", "first_name", "last_name", "rol", "empleado", "is_active", "is_staff")
    list_filter = ("rol", "is_active", "is_staff", "is_superuser")
    search_fields = ("username", "first_name", "last_name", "email")
    ordering = ("username",)
    readonly_fields = ("creado_en", "actualizado_en")

    fieldsets = BaseUserAdmin.fieldsets + (
        ("Rol y auditoría", {"fields": ("rol", "empleado", "creado_en", "actualizado_en")}),
    )
    add_fieldsets = BaseUserAdmin.add_fieldsets + (
        ("Rol", {"fields": ("rol", "empleado")}),
    )

    def save_model(self, request, obj, form, change):
        if obj.is_superuser:
            obj.rol = Usuario.Rol.ADMIN
        super().save_model(request, obj, form, change)

from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from django.contrib.auth.forms import UserChangeForm, UserCreationForm
from django.core.exceptions import ValidationError

from apps.inventario.models import Facultad

from .models import Usuario


def _validar_facultades(rol, facultades):
    if rol == Usuario.Rol.TECNICO and not facultades:
        raise ValidationError(
            {"facultades": "Un técnico debe tener al menos una facultad."}
        )
    if rol != Usuario.Rol.TECNICO and facultades:
        raise ValidationError(
            {"facultades": "Solamente un técnico puede tener facultades asignadas."}
        )


def _validar_facultad_cuenta(rol, facultad):
    if rol == Usuario.Rol.SOLICITANTE and facultad is None:
        raise ValidationError(
            {"facultad": "Un solicitante debe tener una facultad asignada."}
        )
    if rol != Usuario.Rol.SOLICITANTE and facultad is not None:
        raise ValidationError(
            {"facultad": "Solamente un solicitante puede tener facultad asignada."}
        )


class UsuarioAdminForm(UserChangeForm):
    class Meta:
        model = Usuario
        fields = "__all__"

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        facultades = Facultad.objects.filter(activo=True)
        if self.instance.pk:
            facultades = facultades | self.instance.facultades.all()
        self.fields["facultades"].queryset = facultades.distinct()
        facultad = Facultad.objects.filter(activo=True)
        if self.instance.pk and self.instance.facultad_id:
            facultad = facultad | Facultad.objects.filter(
                pk=self.instance.facultad_id
            )
        self.fields["facultad"].queryset = facultad.distinct()

    def clean(self):
        cleaned_data = super().clean()
        rol = cleaned_data.get("rol", self.instance.rol)
        facultades = cleaned_data.get("facultades", self.instance.facultades.all())
        facultad = cleaned_data.get(
            "facultad", getattr(self.instance, "facultad", None)
        )
        if self.instance.pk and rol != Usuario.Rol.SOLICITANTE:
            cleaned_data["facultad"] = None
            facultad = None
        _validar_facultades(rol, facultades)
        _validar_facultad_cuenta(rol, facultad)
        return cleaned_data


class UsuarioAdminCreationForm(UserCreationForm):
    class Meta:
        model = Usuario
        fields = (
            "username",
            "first_name",
            "last_name",
            "email",
            "rol",
            "facultad",
            "facultades",
        )

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields["facultad"].queryset = Facultad.objects.filter(activo=True)
        self.fields["facultades"].queryset = Facultad.objects.filter(activo=True)

    def clean(self):
        cleaned_data = super().clean()
        _validar_facultades(
            cleaned_data.get("rol", Usuario.Rol.TECNICO),
            cleaned_data.get("facultades"),
        )
        _validar_facultad_cuenta(
            cleaned_data.get("rol", Usuario.Rol.TECNICO),
            cleaned_data.get("facultad"),
        )
        return cleaned_data


@admin.register(Usuario)
class UsuarioAdmin(BaseUserAdmin):
    form = UsuarioAdminForm
    add_form = UsuarioAdminCreationForm
    list_display = ("username", "first_name", "last_name", "rol", "is_active", "is_staff")
    list_filter = ("rol", "is_active", "is_staff", "is_superuser")
    search_fields = ("username", "first_name", "last_name", "email")
    ordering = ("username",)
    readonly_fields = ("creado_en", "actualizado_en")
    filter_horizontal = ("facultades",)

    fieldsets = BaseUserAdmin.fieldsets + (
        (
            "Rol y auditoría",
            {
                "fields": (
                    "rol",
                    "facultad",
                    "facultades",
                    "creado_en",
                    "actualizado_en",
                )
            },
        ),
    )
    add_fieldsets = (
        (
            None,
            {
                "classes": ("wide",),
                "fields": ("username", "password1", "password2"),
            },
        ),
        ("Rol y facultad", {"fields": ("rol", "facultad", "facultades")}),
    )

    def save_model(self, request, obj, form, change):
        if obj.is_superuser:
            obj.rol = Usuario.Rol.ADMIN
        super().save_model(request, obj, form, change)

    def save_related(self, request, form, formsets, change):
        super().save_related(request, form, formsets, change)
        if form.instance.rol != Usuario.Rol.TECNICO:
            form.instance.facultades.clear()
        if form.instance.rol != Usuario.Rol.SOLICITANTE and form.instance.facultad_id:
            form.instance.facultad = None
            form.instance.save(update_fields=["facultad", "actualizado_en"])

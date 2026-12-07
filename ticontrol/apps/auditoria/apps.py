from django.apps import AppConfig


class AuditoriaConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.auditoria"
    verbose_name = "Auditoría de actividad"

    def ready(self):
        # Registra la extensión OpenAPI del esquema JWT auditado.
        from . import schema  # noqa: F401

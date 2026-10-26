from django.apps import AppConfig


class ApiConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.api"
    verbose_name = "API del sistema"

    def ready(self):
        # Registra la extensión que documenta la autenticación por sesión.
        from . import schema  # noqa: F401

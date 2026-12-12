"""Comprobaciones de seguridad para un despliegue de producción."""
from django.conf import settings
from django.core.management.base import BaseCommand, CommandError

from apps.usuarios.models import Usuario

from .seed_demo import USUARIOS

DEMO_PASSWORDS = tuple(sorted({spec["password"] for spec in USUARIOS}))


class Command(BaseCommand):
    help = (
        "Comprueba que producción no use DEBUG ni contraseñas de demostración. "
        "Ejecutar después de migrar y antes de iniciar Gunicorn."
    )

    def handle(self, *args, **options):
        if settings.DEBUG:
            raise CommandError(
                "DJANGO_DEBUG debe ser False antes de publicar el sistema."
            )
        if len(settings.SECRET_KEY) < 50 or settings.SECRET_KEY.startswith(
            "dev-insecure"
        ):
            raise CommandError("DJANGO_SECRET_KEY debe ser aleatorio y largo.")
        if not settings.ALLOWED_HOSTS or "*" in settings.ALLOWED_HOSTS:
            raise CommandError(
                "DJANGO_ALLOWED_HOSTS debe contener dominios explícitos."
            )
        if not settings.SECURE_SSL_REDIRECT or not settings.SECURE_COOKIES:
            raise CommandError(
                "Producción requiere redirección HTTPS y cookies Secure."
            )
        if settings.SECURE_HSTS_SECONDS < 31_536_000:
            raise CommandError("Producción requiere HSTS de al menos un año.")

        demo_users = []
        for user in Usuario.objects.only("username", "password"):
            if any(user.check_password(password) for password in DEMO_PASSWORDS):
                demo_users.append(user.username)

        if demo_users:
            raise CommandError(
                "Hay usuarios con contraseñas de demostración en producción: "
                f"{', '.join(sorted(demo_users))}. Cámbialas antes de iniciar."
            )

        if not Usuario.objects.filter(is_active=True, is_superuser=True).exists():
            self.stdout.write(
                self.style.WARNING(
                    "Aún falta un superusuario activo. En una base vacía, "
                    "usa `bootstrap_admin` para crearlo antes de iniciar."
                )
            )

        self.stdout.write(
            self.style.SUCCESS(
                "Producción segura: DEBUG=False y sin contraseñas demo."
            )
        )

"""Comprobaciones de seguridad para un despliegue de producción."""
from django.conf import settings
from django.core.management.base import BaseCommand, CommandError

from apps.usuarios.models import Usuario

DEMO_PASSWORDS = ("admin123", "tec123")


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
                    "No hay superusuario activo. Créalo con `createsuperuser` "
                    "desde Render Shell antes de usar el admin."
                )
            )

        self.stdout.write(
            self.style.SUCCESS(
                "Producción segura: DEBUG=False y sin contraseñas demo."
            )
        )

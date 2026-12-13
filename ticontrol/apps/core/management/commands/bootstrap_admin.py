"""Inicialización de la primera cuenta en un despliegue nuevo."""

import os

from django.conf import settings
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.core.management.base import BaseCommand, CommandError
from django.db import connection, transaction

from apps.usuarios.models import Usuario

from .check_production import DEMO_PASSWORDS


class Command(BaseCommand):
    help = "Crea el primer administrador de una base vacía con las variables de Render."

    @transaction.atomic
    def handle(self, *args, **options):
        if settings.DEBUG:
            raise CommandError("Este comando requiere DJANGO_DEBUG=False.")

        if connection.vendor == "postgresql":
            # Dos arranques simultáneos deben evaluar la base vacía uno a la vez.
            with connection.cursor() as cursor:
                cursor.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")

        if Usuario.objects.exists():
            return

        username = os.getenv("DJANGO_SUPERUSER_USERNAME", "").strip()
        email = os.getenv("DJANGO_SUPERUSER_EMAIL", "").strip()
        password = os.getenv("DJANGO_SUPERUSER_PASSWORD", "")
        if not (username and email and password):
            raise CommandError(
                "Define DJANGO_SUPERUSER_USERNAME, DJANGO_SUPERUSER_EMAIL y "
                "DJANGO_SUPERUSER_PASSWORD para inicializar una base vacía."
            )
        if password in DEMO_PASSWORDS:
            raise CommandError("Usa una contraseña distinta de las de demostración.")

        usuario = Usuario(username=username, email=email, rol=Usuario.Rol.ADMIN)
        try:
            usuario.full_clean(exclude=["password"])
            validate_password(password, usuario)
        except ValidationError as exc:
            raise CommandError(" ".join(exc.messages)) from exc

        Usuario.objects.create_superuser(
            username=usuario.username,
            email=usuario.email,
            password=password,
            rol=usuario.rol,
        )
        self.stdout.write(self.style.SUCCESS("Administrador inicial creado."))

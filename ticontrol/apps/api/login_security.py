"""Resolución de cuentas y bloqueo persistente de accesos fallidos."""

import hashlib
import math
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from apps.usuarios.models import IntentoLogin, Usuario

MAX_INTENTOS_FALLIDOS = 3
MINUTOS_BLOQUEO = 5


def _digest(valor: str) -> str:
    return hashlib.sha256(valor.encode("utf-8")).hexdigest()


def resolver_usuario(identificador: str) -> Usuario | None:
    if "@" in identificador:
        cuentas = Usuario.objects.filter(email__iexact=identificador)
    else:
        cuentas = Usuario.objects.filter(username__iexact=identificador)
    try:
        return cuentas.get()
    except (Usuario.DoesNotExist, Usuario.MultipleObjectsReturned):
        return None


def clave_cuenta(usuario: Usuario | None, identificador: str) -> str:
    valor = (
        f"usuario:{usuario.pk}"
        if usuario
        else f"acceso:{identificador.casefold()}"
    )
    return _digest(valor)


def clave_ip(request) -> str:
    ip = str(request.META.get("REMOTE_ADDR") or "desconocida").strip()
    if settings.RENDER_EXTERNAL_HOSTNAME:
        # Render conserva la IP del cliente en X-Forwarded-For.
        reenviadas = request.META.get("HTTP_X_FORWARDED_FOR", "")
        if reenviadas:
            ip = reenviadas.split(",", 1)[0].strip()
    return _digest(f"ip:{ip or 'desconocida'}")


def bloqueo_activo(tipo: str, clave: str) -> IntentoLogin | None:
    return IntentoLogin.objects.filter(
        tipo=tipo,
        clave=clave,
        bloqueado_hasta__gt=timezone.now(),
    ).first()


def registrar_fallo(tipo: str, clave: str) -> IntentoLogin:
    ahora = timezone.now()
    with transaction.atomic():
        intento, _ = IntentoLogin.objects.select_for_update().get_or_create(
            tipo=tipo,
            clave=clave,
        )
        if intento.bloqueado_hasta and intento.bloqueado_hasta > ahora:
            return intento
        if intento.bloqueado_hasta:
            intento.intentos = 0
            intento.bloqueado_hasta = None
        intento.intentos += 1
        if intento.intentos >= MAX_INTENTOS_FALLIDOS:
            intento.bloqueado_hasta = ahora + timedelta(minutes=MINUTOS_BLOQUEO)
        intento.save(update_fields=["intentos", "bloqueado_hasta", "actualizado_en"])
    return intento


def registrar_fallo_login(
    identificador: str,
    request,
    usuario: Usuario | None,
) -> None:
    registrar_fallo(
        IntentoLogin.Tipo.CUENTA,
        clave_cuenta(usuario, identificador),
    )
    registrar_fallo(IntentoLogin.Tipo.IP, clave_ip(request))


def limpiar_intentos_login(usuario: Usuario, request) -> None:
    IntentoLogin.objects.filter(
        tipo=IntentoLogin.Tipo.CUENTA,
        clave=clave_cuenta(usuario, ""),
    ).delete()
    IntentoLogin.objects.filter(
        tipo=IntentoLogin.Tipo.IP,
        clave=clave_ip(request),
    ).delete()


def datos_bloqueo(intento: IntentoLogin) -> tuple[int, str]:
    segundos = max(
        1,
        math.ceil((intento.bloqueado_hasta - timezone.now()).total_seconds()),
    )
    minutos = math.ceil(segundos / 60)
    duracion = "1 minuto" if minutos == 1 else f"{minutos} minutos"
    return (
        segundos,
        f"Demasiados intentos fallidos. Intente de nuevo en {duracion}.",
    )

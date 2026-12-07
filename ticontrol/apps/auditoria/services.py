"""Servicios best-effort para registrar sesiones y actividad.

Ninguna función de este módulo debe romper la operación de negocio: los
errores se registran en el log y se devuelve ``None`` cuando no fue posible
escribir la bitácora.
"""

from __future__ import annotations

import logging
import re
from datetime import datetime

from django.utils import timezone

from .device import datos_cliente
from .models import EventoActividad, SesionUsuario

logger = logging.getLogger(__name__)

_CONTROL = re.compile(r"[\x00-\x1f\x7f]+")
_CLAVES_SENSIBLES = {
    "password",
    "passwordactual",
    "passwordnueva",
    "passwordconfirmacion",
    "token",
    "access",
    "refresh",
    "authorization",
    "cookie",
    "csrftoken",
    "secret",
}
_INTERVALO_ACTIVIDAD = 60


def limpiar_texto(valor: object, maximo: int = 500) -> str:
    texto = str(valor or "").replace("\r", " ").replace("\n", " ")
    texto = _CONTROL.sub(" ", texto)
    return " ".join(texto.split())[:maximo]


def _metadata_segura(metadata: object) -> dict:
    if not isinstance(metadata, dict):
        return {}
    resultado: dict = {}
    for clave, valor in list(metadata.items())[:20]:
        nombre = limpiar_texto(clave, 40)
        if not nombre or nombre.casefold() in _CLAVES_SENSIBLES:
            continue
        if isinstance(valor, bool) or valor is None:
            resultado[nombre] = valor
        elif isinstance(valor, (int, float)):
            resultado[nombre] = valor
        elif isinstance(valor, str):
            resultado[nombre] = limpiar_texto(valor, 200)
        elif isinstance(valor, (list, tuple)):
            resultado[nombre] = [
                limpiar_texto(item, 120)
                for item in list(valor)[:20]
                if isinstance(item, (str, int, float, bool))
            ]
    return resultado


def _usuario_valido(usuario):
    if usuario is None:
        return None
    if not getattr(usuario, "is_authenticated", True):
        return None
    if not getattr(usuario, "pk", None):
        return None
    return usuario


def _cliente(request) -> dict:
    if request is None:
        return {
            "ip": None,
            "user_agent": "",
            "origen": SesionUsuario.Origen.DESCONOCIDO,
            "dispositivo": "Desconocido",
            "sistema_operativo": "Desconocido",
            "navegador": "Desconocido",
            "app_version": "",
        }
    datos = getattr(request, "audit_client", None)
    if isinstance(datos, dict):
        return datos
    try:
        return datos_cliente(request)
    except Exception:
        logger.exception("No fue posible detectar los datos del cliente.")
        return {
            "ip": None,
            "user_agent": "",
            "origen": SesionUsuario.Origen.DESCONOCIDO,
            "dispositivo": "Desconocido",
            "sistema_operativo": "Desconocido",
            "navegador": "Desconocido",
            "app_version": "",
        }


def sesion_actual(request) -> SesionUsuario | None:
    if request is None:
        return None
    sesion = getattr(request, "audit_session", None)
    if sesion is not None:
        return sesion
    session = getattr(request, "session", None)
    clave = getattr(session, "session_key", None)
    if not clave:
        return None
    try:
        sesion = (
            SesionUsuario.objects.filter(session_key=clave, activa=True)
            .order_by("-iniciada_en", "-id")
            .first()
        )
    except Exception:
        logger.exception("No fue posible localizar la sesión web actual.")
        return None
    if sesion is not None:
        request.audit_session = sesion
    return sesion


def crear_sesion(
    request,
    usuario,
    *,
    origen: str | None = None,
    session_key: str = "",
    jwt_jti: str = "",
    expira_en: datetime | None = None,
    metadata: dict | None = None,
) -> SesionUsuario | None:
    usuario = _usuario_valido(usuario)
    if usuario is None:
        return None
    datos = _cliente(request)
    try:
        sesion = SesionUsuario.objects.create(
            usuario=usuario,
            origen=origen or datos.get("origen") or SesionUsuario.Origen.DESCONOCIDO,
            session_key=limpiar_texto(session_key, 64),
            jwt_jti=limpiar_texto(jwt_jti, 64),
            ip=datos.get("ip"),
            user_agent=limpiar_texto(datos.get("user_agent"), 512),
            dispositivo=limpiar_texto(datos.get("dispositivo"), 120),
            sistema_operativo=limpiar_texto(
                datos.get("sistema_operativo"), 80
            ),
            navegador=limpiar_texto(datos.get("navegador"), 80),
            app_version=limpiar_texto(datos.get("app_version"), 40),
            expira_en=expira_en,
            metadata=_metadata_segura(metadata),
        )
        return sesion
    except Exception:
        logger.exception("No fue posible crear la sesión de auditoría.")
        return None


def actualizar_actividad(
    sesion: SesionUsuario | None,
    *,
    fecha: datetime | None = None,
    intervalo: int = _INTERVALO_ACTIVIDAD,
) -> None:
    if sesion is None or not sesion.activa:
        return
    ahora = fecha or timezone.now()
    if sesion.expira_en and sesion.expira_en <= ahora:
        return
    anterior = sesion.ultima_actividad
    if anterior and (ahora - anterior).total_seconds() < intervalo:
        return
    try:
        SesionUsuario.objects.filter(pk=sesion.pk, activa=True).update(
            ultima_actividad=ahora
        )
        sesion.ultima_actividad = ahora
    except Exception:
        logger.exception("No fue posible actualizar la actividad de la sesión.")


def cerrar_sesion(
    sesion: SesionUsuario | None,
    *,
    motivo: str = SesionUsuario.MotivoCierre.LOGOUT,
    fecha: datetime | None = None,
) -> None:
    if sesion is None or not sesion.activa:
        return
    ahora = fecha or timezone.now()
    try:
        SesionUsuario.objects.filter(pk=sesion.pk, activa=True).update(
            activa=False,
            cerrada_en=ahora,
            motivo_cierre=motivo,
            ultima_actividad=ahora,
        )
        sesion.activa = False
        sesion.cerrada_en = ahora
        sesion.motivo_cierre = motivo
        sesion.ultima_actividad = ahora
    except Exception:
        logger.exception("No fue posible cerrar la sesión de auditoría.")


def cerrar_sesiones_usuario(
    usuario,
    *,
    excepto: SesionUsuario | None = None,
    motivo: str = SesionUsuario.MotivoCierre.REVOCADA,
) -> int:
    """Cierra todas las sesiones activas de un usuario excepto la indicada."""
    if usuario is None or not getattr(usuario, "pk", None):
        return 0
    sesiones = SesionUsuario.objects.filter(usuario=usuario, activa=True)
    if excepto is not None and excepto.pk:
        sesiones = sesiones.exclude(pk=excepto.pk)
    ahora = timezone.now()
    try:
        return sesiones.update(
            activa=False,
            cerrada_en=ahora,
            motivo_cierre=motivo,
            ultima_actividad=ahora,
        )
    except Exception:
        logger.exception("No fue posible cerrar las sesiones del usuario.")
        return 0


def registrar_evento(
    request,
    *,
    modulo: str,
    accion: str,
    referencia: str = "",
    detalle: str = "",
    resultado: str = EventoActividad.Resultado.EXITO,
    usuario=None,
    sesion: SesionUsuario | None = None,
    objeto=None,
    objeto_tipo: str = "",
    objeto_id: str = "",
    accion_label: str = "",
    metadata: dict | None = None,
    fecha: datetime | None = None,
    duracion_ms: int | None = None,
) -> EventoActividad | None:
    """Registra una acción sin interrumpir el flujo principal."""
    try:
        if sesion is None:
            sesion = sesion_actual(request)
        usuario = _usuario_valido(usuario)
        if usuario is None and request is not None:
            usuario = _usuario_valido(getattr(request, "user", None))
        if usuario is None and sesion is not None:
            usuario = _usuario_valido(sesion.usuario)

        datos = _cliente(request)
        ip = datos.get("ip")
        dispositivo = datos.get("dispositivo")
        if sesion is not None:
            ip = ip or sesion.ip
            if not dispositivo or dispositivo == "Desconocido":
                dispositivo = sesion.dispositivo

        if objeto is not None:
            if not objeto_tipo:
                objeto_tipo = getattr(
                    getattr(objeto, "_meta", None), "model_name", ""
                )
            if not objeto_id:
                objeto_id = str(getattr(objeto, "pk", "") or "")

        evento = EventoActividad.objects.create(
            usuario=usuario,
            sesion=sesion,
            fecha=fecha or timezone.now(),
            modulo=str(modulo or "").upper()[:20],
            accion=str(accion or "").upper()[:40],
            accion_label=limpiar_texto(accion_label, 120),
            referencia=limpiar_texto(referencia, 160),
            detalle=limpiar_texto(detalle, 500),
            objeto_tipo=limpiar_texto(objeto_tipo, 80),
            objeto_id=limpiar_texto(objeto_id, 64),
            resultado=str(resultado or EventoActividad.Resultado.EXITO).upper()[:20],
            ip=ip,
            dispositivo=limpiar_texto(dispositivo, 120),
            metadata=_metadata_segura(metadata),
            duracion_ms=duracion_ms,
        )
        if sesion is not None:
            actualizar_actividad(sesion, fecha=evento.fecha)
        return evento
    except Exception:
        logger.exception("No fue posible registrar el evento de auditoría.")
        return None


def registrar_login(
    request,
    usuario,
    *,
    origen: str | None = None,
    session_key: str = "",
    jwt_jti: str = "",
    expira_en: datetime | None = None,
    detalle: str = "Inició sesión en el sistema.",
) -> SesionUsuario | None:
    sesion = crear_sesion(
        request,
        usuario,
        origen=origen,
        session_key=session_key,
        jwt_jti=jwt_jti,
        expira_en=expira_en,
    )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.AUTH,
        accion=EventoActividad.Accion.LOGIN,
        usuario=usuario,
        sesion=sesion,
        referencia=getattr(usuario, "username", ""),
        detalle=detalle,
    )
    return sesion


def registrar_logout(
    request,
    usuario=None,
    *,
    sesion: SesionUsuario | None = None,
    motivo: str = SesionUsuario.MotivoCierre.LOGOUT,
    detalle: str = "Cerró sesión en el sistema.",
) -> None:
    if sesion is None:
        sesion = sesion_actual(request)
    if usuario is None and sesion is not None:
        usuario = sesion.usuario
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.AUTH,
        accion=EventoActividad.Accion.LOGOUT,
        usuario=usuario,
        sesion=sesion,
        referencia=getattr(usuario, "username", "") if usuario else "",
        detalle=detalle,
    )
    cerrar_sesion(sesion, motivo=motivo)

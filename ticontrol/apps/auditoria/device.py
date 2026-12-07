"""Detección best-effort de IP, navegador, sistema y dispositivo.

No se agregan dependencias externas: el parser cubre los navegadores y sistemas
más habituales y siempre tiene un fallback seguro. Las cabeceras propias de
Flutter tienen prioridad para identificar el dispositivo y la plataforma.
"""

from __future__ import annotations

import ipaddress
import re

from django.conf import settings

_UA_MAX = 512
_TEXTO_MAX = 120
_CONTROL = re.compile(r"[\x00-\x1f\x7f]+")


def _limpiar(valor: object, maximo: int = _TEXTO_MAX) -> str:
    texto = str(valor or "").replace("\r", " ").replace("\n", " ")
    texto = _CONTROL.sub(" ", texto)
    return " ".join(texto.split())[:maximo]


def _header(request, nombre: str, default: str = "") -> str:
    if request is None:
        return default
    headers = getattr(request, "headers", None)
    if headers is not None:
        try:
            valor = headers.get(nombre)
        except Exception:
            valor = None
        if valor:
            return str(valor)
    clave = "HTTP_" + nombre.upper().replace("-", "_")
    return str(getattr(request, "META", {}).get(clave, default) or default)


def _ip_valida(valor: str) -> str | None:
    texto = str(valor or "").strip()
    if not texto:
        return None
    # Algunos proxies incluyen el puerto o una zona IPv6.
    if texto.startswith("["):
        texto = texto[1:].split("]", 1)[0]
    elif texto.count(":") == 1 and "." in texto:
        texto = texto.rsplit(":", 1)[0]
    texto = texto.split("%", 1)[0]
    try:
        return str(ipaddress.ip_address(texto))
    except ValueError:
        return None


def ip_cliente(request) -> str | None:
    """Devuelve la IP de confianza o ``None`` si no se puede determinar."""
    if request is None:
        return None
    remota = _ip_valida(getattr(request, "META", {}).get("REMOTE_ADDR", ""))
    confiar_reenvio = bool(
        getattr(settings, "TRUST_X_FORWARDED_FOR", False)
        or getattr(settings, "RENDER_EXTERNAL_HOSTNAME", "")
    )
    if confiar_reenvio:
        reenviadas = _header(request, "X-Forwarded-For")
        if reenviadas:
            candidata = _ip_valida(reenviadas.split(",", 1)[0])
            if candidata:
                return candidata
    return remota


def user_agent(request) -> str:
    return _header(request, "User-Agent")[:_UA_MAX]


def origen_cliente(request) -> str:
    cliente = _header(request, "X-Client").strip().lower()
    plataforma = _header(request, "X-Client-Platform").strip().lower()
    ua = user_agent(request).lower()

    es_flutter = cliente in {"flutter", "ticontrol-flutter", "app"} or "dart/" in ua
    if es_flutter:
        if plataforma == "android":
            return "FLUTTER_ANDROID"
        if plataforma in {"windows", "win32"}:
            return "FLUTTER_WINDOWS"
        if plataforma == "web":
            return "FLUTTER_WEB"
        return "API"
    if cliente == "web" or ua:
        return "WEB"
    return "DESCONOCIDO"


def _version(ua: str, patron: str) -> str:
    coincidencia = re.search(patron, ua, flags=re.IGNORECASE)
    if not coincidencia:
        return ""
    return coincidencia.group(1).split(".", 1)[0]


def navegador(request) -> str:
    if origen_cliente(request).startswith("FLUTTER_"):
        return "App Flutter"
    ua = user_agent(request)
    if not ua:
        return "Desconocido"
    if re.search(r"Edg(?:e|A|iOS)?/", ua, re.IGNORECASE):
        version = _version(ua, r"Edg(?:e|A|iOS)?/([\d.]+)")
        return f"Edge {version}".strip()
    if re.search(r"OPR/|Opera/", ua, re.IGNORECASE):
        version = _version(ua, r"(?:OPR|Opera)/([\d.]+)")
        return f"Opera {version}".strip()
    if re.search(r"Firefox/", ua, re.IGNORECASE):
        version = _version(ua, r"Firefox/([\d.]+)")
        return f"Firefox {version}".strip()
    if re.search(r"Chrome/|CriOS/", ua, re.IGNORECASE):
        version = _version(ua, r"(?:Chrome|CriOS)/([\d.]+)")
        return f"Chrome {version}".strip()
    if re.search(r"Safari/", ua, re.IGNORECASE) and "Version/" in ua:
        version = _version(ua, r"Version/([\d.]+)")
        return f"Safari {version}".strip()
    return "Desconocido"


def sistema_operativo(request) -> str:
    propio = _header(request, "X-Device-Os")
    if propio:
        return _limpiar(propio, 80)
    ua = user_agent(request)
    if not ua:
        return "Desconocido"
    if re.search(r"Android", ua, re.IGNORECASE):
        version = _version(ua, r"Android\s+([\d.]+)")
        return f"Android {version}".strip()
    if re.search(r"iPhone|iPad|iPod", ua, re.IGNORECASE):
        version = _version(ua, r"(?:CPU (?:iPhone )?OS|iPhone OS)\s+([\d_]+)")
        return f"iOS {version.replace('_', '.')}".strip()
    if re.search(r"Windows NT", ua, re.IGNORECASE):
        if "Windows NT 10.0" in ua:
            return "Windows 10/11"
        if "Windows NT 6.3" in ua:
            return "Windows 8.1"
        if "Windows NT 6.2" in ua:
            return "Windows 8"
        if "Windows NT 6.1" in ua:
            return "Windows 7"
        return "Windows"
    if re.search(r"Mac OS X|Macintosh", ua, re.IGNORECASE):
        version = _version(ua, r"Mac OS X\s+([\d_]+)")
        return f"macOS {version.replace('_', '.')}".strip()
    if re.search(r"CrOS", ua, re.IGNORECASE):
        return "ChromeOS"
    if re.search(r"Linux", ua, re.IGNORECASE):
        return "Linux"
    return "Desconocido"


def dispositivo_legible(request) -> str:
    propio = _header(request, "X-Device-Name")
    if propio:
        return _limpiar(propio, 120)
    navegador_detectado = navegador(request)
    if navegador_detectado == "Desconocido":
        return "Desconocido"
    return navegador_detectado


def resumen_dispositivo(datos: dict) -> str:
    dispositivo = _limpiar(datos.get("dispositivo"), 120)
    sistema = _limpiar(datos.get("sistema_operativo"), 80)
    if dispositivo and dispositivo != "Desconocido" and sistema and sistema != "Desconocido":
        return f"{dispositivo} · {sistema}"[:120]
    if dispositivo and dispositivo != "Desconocido":
        return dispositivo[:120]
    if sistema and sistema != "Desconocido":
        return sistema[:120]
    return "Desconocido"


def datos_cliente(request) -> dict:
    """Resume los datos de auditoría del cliente en una sola llamada."""
    datos = {
        "ip": ip_cliente(request),
        "user_agent": user_agent(request),
        "origen": origen_cliente(request),
        "dispositivo": dispositivo_legible(request),
        "sistema_operativo": sistema_operativo(request),
        "navegador": navegador(request),
        "app_version": _limpiar(_header(request, "X-Client-Version"), 40),
    }
    datos["dispositivo"] = resumen_dispositivo(datos)
    return datos

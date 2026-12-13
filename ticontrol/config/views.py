from django.conf import settings
from django.contrib.auth.decorators import login_required
from django.db import connection
from django.http import JsonResponse
from django.shortcuts import redirect, render
from django.utils.http import url_has_allowed_host_and_scheme
from django.views.decorators.csrf import ensure_csrf_cookie


@ensure_csrf_cookie
def login_page(request):
    """Pantalla de acceso; si ya hay sesión, entra directamente al panel."""
    if request.user.is_authenticated:
        next_url = request.GET.get("next") or ""
        if next_url and url_has_allowed_host_and_scheme(
            next_url,
            allowed_hosts={request.get_host()},
            require_https=request.is_secure(),
        ):
            return redirect(next_url)
        return redirect("panel-page")
    return render(request, "index.html", {"android_apk_url": settings.ANDROID_APK_URL})


@login_required
@ensure_csrf_cookie
def panel_page(request):
    """Pantalla única del sistema; las secciones visibles dependen del rol."""
    return render(request, "panel.html")


def _redirigir_panel(seccion):
    @login_required
    def pagina(request):
        return redirect(f"/panel.html?seccion={seccion}")

    return pagina


equipos_page = _redirigir_panel("equipos")
asignaciones_page = _redirigir_panel("asignaciones")
mantenimiento_page = _redirigir_panel("mantenimiento")
escaner_page = _redirigir_panel("escaner")


def health(request):
    """Verificación simple para Docker/Render."""
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
    except Exception:
        return JsonResponse(
            {"status": "error", "database": "unavailable"},
            status=503,
        )
    return JsonResponse({"status": "ok", "database": "ok"})

from django.contrib.auth.decorators import login_required
from django.db import connection
from django.http import JsonResponse
from django.shortcuts import redirect, render
from django.utils.http import url_has_allowed_host_and_scheme
from django.views.decorators.csrf import ensure_csrf_cookie


@ensure_csrf_cookie
def login_page(request):
    """Pantalla de acceso; si ya hay sesión, entra directamente al sistema."""
    if request.user.is_authenticated:
        next_url = request.GET.get("next") or ""
        if next_url and url_has_allowed_host_and_scheme(
            next_url,
            allowed_hosts={request.get_host()},
            require_https=request.is_secure(),
        ):
            return redirect(next_url)
        return redirect("equipos-page")
    return render(request, "index.html")


@login_required
@ensure_csrf_cookie
def equipos_page(request):
    return render(request, "equipos.html")


@login_required
@ensure_csrf_cookie
def asignaciones_page(request):
    return render(request, "asignaciones.html")


@login_required
@ensure_csrf_cookie
def mantenimiento_page(request):
    return render(request, "mantenimiento.html")


@login_required
@ensure_csrf_cookie
def escaner_page(request):
    return render(request, "escaner.html")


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

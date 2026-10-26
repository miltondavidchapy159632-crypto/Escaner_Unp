from django.db import connection
from django.http import JsonResponse
from django.shortcuts import redirect


def home(request):
    """La portada del backend lleva al admin en esta fase."""
    return redirect("admin:index")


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

def ti_user(request):
    """Expone el usuario autenticado a las plantillas del frontend."""
    user = getattr(request, "user", None)
    if user is None or not user.is_authenticated:
        return {"ti_user": None}

    return {
        "ti_user": {
            "username": user.username,
            "nombre": user.nombre_completo,
            "rol": "administrador" if user.es_admin else "tecnico",
            "rolCodigo": user.rol,
        }
    }

def ti_user(request):
    """Expone el usuario autenticado a las plantillas del frontend."""
    user = getattr(request, "user", None)
    if user is None or not user.is_authenticated:
        return {"ti_user": None}

    return {
        "ti_user": {
            "username": user.username,
            "nombre": user.nombre_completo,
            "email": user.email,
            "rol": (
                "administrador"
                if user.es_admin
                else "solicitante"
                if user.es_solicitante
                else "tecnico"
            ),
            "rolCodigo": user.rol,
            "facultadNombre": (
                user.facultad.nombre if user.facultad_id else ""
            ),
            "facultades": (
                [
                    {"id": facultad.pk, "nombre": facultad.nombre}
                    for facultad in user.facultades.all()
                ]
                if user.es_tecnico
                else []
            ),
        }
    }

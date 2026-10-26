from rest_framework.permissions import BasePermission, SAFE_METHODS


class EsAdministrador(BasePermission):
    """Permite escritura únicamente al rol administrativo."""

    message = "Solo un usuario administrador puede realizar esta acción."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.es_admin
        )


class AdminParaEscritura(BasePermission):
    """Lectura para cualquier usuario autenticado; escritura solo para admin."""

    message = "Solo un usuario administrador puede realizar esta acción."

    def has_permission(self, request, view):
        if request.method in SAFE_METHODS:
            return bool(request.user and request.user.is_authenticated)
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.es_admin
        )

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
    """Lectura para admin o técnico; escritura solo para admin."""

    message = "Solo un usuario administrador puede realizar esta acción."

    def has_permission(self, request, view):
        if request.method in SAFE_METHODS:
            return bool(
                request.user
                and request.user.is_authenticated
                and (request.user.es_admin or request.user.es_tecnico)
            )
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.es_admin
        )


class EsAdminOTecnico(BasePermission):
    """Permite acceso únicamente a administradores o técnicos."""

    message = "Solo personal de TI (administrador o técnico) puede acceder a este recurso."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and (request.user.es_admin or request.user.es_tecnico)
        )

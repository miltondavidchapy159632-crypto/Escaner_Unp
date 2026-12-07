"""Esquema OpenAPI para la autenticación JWT auditada."""

from drf_spectacular.extensions import OpenApiAuthenticationExtension


class AuditoriaJWTAuthenticationScheme(OpenApiAuthenticationExtension):
    target_class = "apps.auditoria.authentication.AuditoriaJWTAuthentication"
    name = "jwtAuth"

    def get_security_definition(self, auto_schema):
        return {
            "type": "http",
            "scheme": "bearer",
            "bearerFormat": "JWT",
            "description": (
                "Token JWT emitido por /api/auth/token/. Incluye el claim sid "
                "para correlacionar la sesión auditada."
            ),
        }

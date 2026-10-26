from drf_spectacular.extensions import OpenApiAuthenticationExtension


class SessionAuthenticationExtension(OpenApiAuthenticationExtension):
    """Describe la cookie de sesión de Django en el esquema OpenAPI."""

    target_class = "apps.api.authentication.SessionAuthentication401"
    name = "SessionAuth"

    def get_security_definition(self, auto_schema):
        return {
            "type": "apiKey",
            "in": "cookie",
            "name": "sessionid",
            "description": "Cookie de sesión creada por POST /api/auth/login/.",
        }

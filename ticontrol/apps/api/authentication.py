from rest_framework.authentication import SessionAuthentication


class SessionAuthentication401(SessionAuthentication):
    """Sesión de Django y respuestas 401 cuando falta autenticación.

    SessionAuthentication no define una cabecera WWW-Authenticate y DRF
    convierte entonces los fallos de autenticación en 403. Para el frontend es
    más claro distinguir "no autenticado" (401, redirigir al login) de
    "autenticado sin permiso" (403, mostrar el error).
    """

    def authenticate_header(self, request):
        return "Session"

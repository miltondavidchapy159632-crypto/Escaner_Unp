"""Autenticación JWT que correlaciona cada petición con su sesión auditada."""

import logging

from django.utils import timezone
from rest_framework_simplejwt.authentication import JWTAuthentication

from .models import SesionUsuario
from .services import actualizar_actividad

logger = logging.getLogger(__name__)


class AuditoriaJWTAuthentication(JWTAuthentication):
    """Carga el claim ``sid`` y actualiza la última actividad con moderación."""

    def authenticate(self, request):
        resultado = super().authenticate(request)
        if resultado is None:
            return None

        usuario, token = resultado
        sid = token.payload.get("sid")
        if not sid:
            return resultado

        try:
            sesion = SesionUsuario.objects.filter(pk=sid, usuario=usuario).first()
        except Exception:
            logger.exception("No fue posible cargar la sesión JWT auditada.")
            return resultado

        if sesion is None:
            return resultado
        if sesion.activa and (
            sesion.expira_en is None or sesion.expira_en > timezone.now()
        ):
            request.audit_session = sesion
            actualizar_actividad(sesion)
        return resultado
